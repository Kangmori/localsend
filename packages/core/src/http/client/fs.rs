//! Client side of the remote file browser ("fs") API.
//!
//! A client browses the shared roots of a device the user trusts, like a small
//! network drive: it lists directories, reads and writes files, and issues the
//! few mutating operations the API offers.
//!
//! The client always pins the peer certificate ([`LsFsClient::try_new`] takes
//! the expected fingerprint), because the peer only authorizes requests that
//! are proven by a client certificate, and the client must know it talks to
//! the intended device.

use super::{ClientError, ResponseExt};
use crate::http::client::url::{ApiVersion, TargetUrl};
use crate::http::dto_fs::{
    FsDownloadRequest, FsDownloadTicket, FsInfoResponse, FsListRequest, FsListResponse,
    FsOpRequest, FsStatRequest, FsStatResponse, FsUploadRequest, FsUploadTicket,
};
use crate::model::discovery::ProtocolType;
use crate::model::transfer::FileContent;
use futures_util::StreamExt;
use reqwest::{Response, StatusCode};
use tokio::io::AsyncWriteExt;
use tokio_util::sync::CancellationToken;

/// HTTP client for the remote file browser API (`/api/localsend/v3/fs/*`).
pub struct LsFsClient {
    client: reqwest::Client,
}

impl LsFsClient {
    /// Creates a client for the file browser API.
    ///
    /// `expected_fingerprint` pins the peer to the certificate with that
    /// SHA-256 fingerprint (uppercase hex). Pass the fingerprint of the device
    /// the user picked; the peer only answers requests whose client
    /// certificate it recognizes, so an unpinned client is pointless here.
    pub fn try_new(
        private_key: &str,
        cert: &str,
        expected_fingerprint: Option<String>,
        timeout: Option<std::time::Duration>,
    ) -> Result<Self, ClientError> {
        Ok(Self {
            client: super::create_reqwest_client(
                private_key,
                cert,
                expected_fingerprint,
                timeout,
            )?,
        })
    }

    /// `GET /api/localsend/v3/fs/info`
    ///
    /// Fails with a `404` when the peer does not serve the file browser, so
    /// this doubles as the capability probe.
    pub async fn info(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
    ) -> Result<FsInfoResponse, ClientError> {
        let url = fs_url(protocol, ip, port, "/fs/info", &[]);
        let res = self.client.get(&url).send().await?;

        if res.status() != StatusCode::OK {
            return res.into_error().await;
        }

        Ok(res.json::<FsInfoResponse>().await?)
    }

    /// `POST /api/localsend/v3/fs/list`
    pub async fn list(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        request: FsListRequest,
    ) -> Result<FsListResponse, ClientError> {
        let url = fs_url(protocol, ip, port, "/fs/list", &[]);
        let res = self
            .client
            .post(&url)
            .header("Content-Type", "application/json")
            .body(serde_json::to_string(&request)?)
            .send()
            .await?;

        if res.status() != StatusCode::OK {
            return res.into_error().await;
        }

        Ok(res.json::<FsListResponse>().await?)
    }

    /// `POST /api/localsend/v3/fs/stat`
    pub async fn stat(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        request: FsStatRequest,
    ) -> Result<FsStatResponse, ClientError> {
        let url = fs_url(protocol, ip, port, "/fs/stat", &[]);
        let res = self
            .client
            .post(&url)
            .header("Content-Type", "application/json")
            .body(serde_json::to_string(&request)?)
            .send()
            .await?;

        if res.status() != StatusCode::OK {
            return res.into_error().await;
        }

        Ok(res.json::<FsStatResponse>().await?)
    }

    /// `POST /api/localsend/v3/fs/prepare-download`
    ///
    /// The returned ticket authorizes a single [`LsFsClient::download`].
    pub async fn prepare_download(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        request: FsDownloadRequest,
    ) -> Result<FsDownloadTicket, ClientError> {
        let url = fs_url(protocol, ip, port, "/fs/prepare-download", &[]);
        let res = self
            .client
            .post(&url)
            .header("Content-Type", "application/json")
            .body(serde_json::to_string(&request)?)
            .send()
            .await?;

        if res.status() != StatusCode::OK {
            return res.into_error().await;
        }

        Ok(res.json::<FsDownloadTicket>().await?)
    }

    /// `GET /api/localsend/v3/fs/download`
    ///
    /// Returns the response as-is, so the caller can stream it, resume it or
    /// inspect `206 Partial Content` / `304 Not Modified`.
    pub async fn download(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        ticket: &FsDownloadTicket,
        range: Option<&str>,
    ) -> Result<Response, ClientError> {
        let url = fs_url(
            protocol,
            ip,
            port,
            "/fs/download",
            &[
                ("sessionId", ticket.session_id.as_str()),
                ("fileId", ticket.file_id.as_str()),
                ("token", ticket.token.as_str()),
            ],
        );

        let mut request = self.client.get(&url);
        if let Some(range) = range {
            request = request.header("Range", range);
        }
        let res = request.send().await?;

        match res.status() {
            StatusCode::OK | StatusCode::PARTIAL_CONTENT | StatusCode::NOT_MODIFIED => Ok(res),
            _ => res.into_error().await,
        }
    }

    /// Downloads a file into `writer`, streaming the body.
    ///
    /// `progress` is called with the cumulative number of bytes written.
    pub async fn download_to_writer<W: tokio::io::AsyncWrite + Unpin>(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        ticket: &FsDownloadTicket,
        range: Option<&str>,
        writer: &mut W,
        progress: impl Fn(u64),
    ) -> Result<u64, ClientError> {
        let response = self.download(protocol, ip, port, ticket, range).await?;
        let mut stream = response.bytes_stream();
        let mut total = 0u64;

        while let Some(chunk) = stream.next().await {
            let chunk = chunk?;
            writer.write_all(&chunk).await?;
            total += chunk.len() as u64;
            progress(total);
        }

        writer.flush().await?;
        Ok(total)
    }

    /// `POST /api/localsend/v3/fs/prepare-upload`
    ///
    /// The returned ticket authorizes a single [`LsFsClient::upload`].
    pub async fn prepare_upload(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        request: FsUploadRequest,
    ) -> Result<FsUploadTicket, ClientError> {
        let url = fs_url(protocol, ip, port, "/fs/prepare-upload", &[]);
        let res = self
            .client
            .post(&url)
            .header("Content-Type", "application/json")
            .body(serde_json::to_string(&request)?)
            .send()
            .await?;

        if res.status() != StatusCode::OK {
            return res.into_error().await;
        }

        Ok(res.json::<FsUploadTicket>().await?)
    }

    /// `POST /api/localsend/v3/fs/upload`
    pub async fn upload(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        ticket: &FsUploadTicket,
        content: FileContent,
        progress: impl Fn(u64) + Send + 'static,
        cancel: CancellationToken,
    ) -> Result<(), ClientError> {
        let url = fs_url(
            protocol,
            ip,
            port,
            "/fs/upload",
            &[
                ("sessionId", ticket.session_id.as_str()),
                ("fileId", ticket.file_id.as_str()),
                ("token", ticket.token.as_str()),
            ],
        );
        let body = super::upload_body(content, progress);

        let response = async {
            let res = self.client.post(&url).body(body).send().await?;

            if res.status() != StatusCode::OK {
                return res.into_error().await;
            }

            Ok(())
        };

        tokio::select! {
            biased;
            _ = cancel.cancelled() => Err(ClientError::Cancelled),
            result = response => result,
        }
    }

    /// `POST /api/localsend/v3/fs/op`
    ///
    /// The mutating operations: create a directory, remove, move, copy.
    pub async fn op(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        request: FsOpRequest,
    ) -> Result<(), ClientError> {
        let url = fs_url(protocol, ip, port, "/fs/op", &[]);
        let res = self
            .client
            .post(&url)
            .header("Content-Type", "application/json")
            .body(serde_json::to_string(&request)?)
            .send()
            .await?;

        match res.status() {
            StatusCode::OK | StatusCode::NO_CONTENT => Ok(()),
            _ => res.into_error().await,
        }
    }
}

/// Builds the URL of an fs endpoint.
fn fs_url(
    protocol: ProtocolType,
    ip: &str,
    port: u16,
    path: &'static str,
    params: &[(&'static str, &str)],
) -> String {
    TargetUrl {
        version: ApiVersion::V3,
        protocol: protocol.as_str(),
        host: ip.to_string(),
        port,
        path,
        params,
    }
    .to_string()
}

/// Builds a streaming request body from a file's content, so callers do not
/// have to construct the [`FileContent`] stream themselves.
pub fn upload_body(content: FileContent, progress: impl Fn(u64) + Send + 'static) -> reqwest::Body {
    super::upload_body(content, progress)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::http::dto_fs::{FsEntry, FsListRequest, FsSort};

    #[test]
    fn builds_v3_fs_urls() {
        let url = fs_url(ProtocolType::Https, "192.168.1.2", 53317, "/fs/list", &[]);
        assert_eq!(url, "https://192.168.1.2:53317/api/localsend/v3/fs/list");

        let url = fs_url(
            ProtocolType::Https,
            "fe80::1%3",
            53317,
            "/fs/download",
            &[("sessionId", "s"), ("fileId", "f"), ("token", "t")],
        );
        assert!(
            url.starts_with("https://fe80--1s3.scoped.localsend.internal:53317/api/localsend/v3/fs/download?"),
            "{url}"
        );
        assert!(url.contains("token=t"), "{url}");
    }

    #[test]
    fn list_request_serializes_camel_case() {
        let request = FsListRequest {
            root: "downloads".to_string(),
            path: "Photos".to_string(),
            offset: 0,
            limit: 100,
            sort: FsSort::Name,
            directories_first: true,
            include_hidden: false,
        };
        let json = serde_json::to_string(&request).unwrap();
        assert!(json.contains("\"root\":\"downloads\""), "{json}");
        assert!(json.contains("\"directoriesFirst\":true"), "{json}");
    }

    #[test]
    fn entry_decodes_camel_case() {
        let entry: FsEntry = serde_json::from_str(
            r#"{"name":"a.txt","path":"x/a.txt","kind":"file","size":3,"readOnly":true}"#,
        )
        .unwrap();
        assert_eq!(entry.name, "a.txt");
        assert!(entry.read_only);
    }
}
