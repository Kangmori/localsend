use crate::api::cancel::RsCancellationToken;
use crate::frb_generated::StreamSink;
use flutter_rust_bridge::frb;
pub use localsend::http::dto_fs::{
    FsContentSource, FsDownloadRequest, FsDownloadTicket, FsEntry, FsEntryKind, FsError,
    FsInfoResponse, FsListRequest, FsListResponse, FsOpRequest, FsRequestPayload, FsResponse,
    FsRoot, FsRootKind, FsSort, FsStatRequest, FsStatResponse, FsUploadRequest, FsUploadTarget,
    FsUploadTicket,
};
use localsend::model::discovery::ProtocolType;
use localsend::model::transfer::FileContent;
use localsend::util::error::ErrorChain;
use tokio::io::AsyncWriteExt;

/// Configuration of the remote file browser endpoints of the local server.
pub struct FileBrowserParams {
    /// Whether the endpoints are served at all.
    pub enabled: bool,

    /// Whether peers may create, move, copy and delete entries, and upload
    /// files. Read-only sharing is the safe default.
    pub writable: bool,

    /// Largest file a peer may upload.
    pub max_upload_size: Option<u64>,

    /// How long download and upload tokens stay valid, in seconds.
    pub ticket_ttl_seconds: Option<u32>,
}

impl FileBrowserParams {
    /// The core configuration, or `None` when the endpoints are disabled.
    ///
    /// Internal: the generated Dart type only carries the settings.
    #[frb(ignore)]
    pub(crate) fn to_core(&self) -> Option<localsend::http::server::FileBrowserConfig> {
        match self.enabled {
            false => None,
            true => Some(localsend::http::server::FileBrowserConfig {
                writable: self.writable,
                max_upload_size: self.max_upload_size,
                ticket_ttl: std::time::Duration::from_secs(
                    self.ticket_ttl_seconds.unwrap_or(60).max(1) as u64,
                ),
            }),
        }
    }
}

/// Client for the file browser of another device.
///
/// Every request is pinned to the peer certificate given at creation: the
/// peer only answers requests whose client certificate it recognizes, and the
/// client must be sure it talks to the intended device.
pub struct RsFsClient {
    inner: localsend::http::client::LsFsClient,
}

/// Creates a client for the file browser of the device with
/// `expected_fingerprint`.
#[frb(sync)]
pub fn create_fs_client(
    private_key: String,
    cert: String,
    expected_fingerprint: Option<String>,
    timeout_ms: Option<u32>,
) -> Result<RsFsClient, RsFsClientError> {
    let inner = localsend::http::client::LsFsClient::try_new(
        &private_key,
        &cert,
        expected_fingerprint,
        timeout_ms.map(|ms| std::time::Duration::from_millis(ms as u64)),
    )
    .map_err(RsFsClientError::from)?;

    Ok(RsFsClient { inner })
}

impl RsFsClient {
    /// Asks the peer what it shares. Fails with a `404` when the peer does not
    /// serve the file browser at all, so this doubles as the capability probe.
    pub async fn info(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
    ) -> Result<FsInfoResponse, RsFsClientError> {
        self.inner
            .info(protocol, ip, port)
            .await
            .map_err(RsFsClientError::from)
    }

    /// Lists one directory of a shared root.
    pub async fn list(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        request: FsListRequest,
    ) -> Result<FsListResponse, RsFsClientError> {
        self.inner
            .list(protocol, ip, port, request)
            .await
            .map_err(RsFsClientError::from)
    }

    /// Reads the metadata of one entry.
    pub async fn stat(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        request: FsStatRequest,
    ) -> Result<FsStatResponse, RsFsClientError> {
        self.inner
            .stat(protocol, ip, port, request)
            .await
            .map_err(RsFsClientError::from)
    }

    /// Asks for a token that authorizes one download.
    pub async fn prepare_download(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        request: FsDownloadRequest,
    ) -> Result<FsDownloadTicket, RsFsClientError> {
        self.inner
            .prepare_download(protocol, ip, port, request)
            .await
            .map_err(RsFsClientError::from)
    }

    /// Downloads a file into a local target and emits [RsFsDownloadEvent]s on
    /// `sink`.
    ///
    /// Failures are emitted as [RsFsDownloadEvent::Failed] instead of being
    /// returned: flutter_rust_bridge discards the returned `Result` of
    /// functions taking a [StreamSink].
    ///
    /// `range` uses the HTTP syntax (`bytes=0-1023`), so a caller can resume a
    /// download or fetch the head of a media file for a preview.
    #[allow(clippy::too_many_arguments)]
    pub async fn download(
        &self,
        sink: StreamSink<RsFsDownloadEvent>,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        ticket: FsDownloadTicket,
        range: Option<String>,
        path: Option<String>,
        file_descriptor: Option<i32>,
        cancel_token: &RsCancellationToken,
    ) {
        let result = async {
            let mut response = tokio::select! {
                biased;
                _ = cancel_token.inner.cancelled() => return Err(RsFsClientError::Cancelled),
                response = self.inner.download(protocol, ip, port, &ticket, range.as_deref()) => {
                    response.map_err(RsFsClientError::from)?
                }
            };

            let total = response.content_length().unwrap_or(ticket.entry.size);
            let mut file = open_target(path, file_descriptor).await?;
            let mut written = 0u64;

            loop {
                let chunk = tokio::select! {
                    biased;
                    _ = cancel_token.inner.cancelled() => return Err(RsFsClientError::Cancelled),
                    chunk = response.chunk() => chunk,
                };
                let Some(chunk) = chunk.map_err(|e| {
                    RsFsClientError::from(localsend::http::client::ClientError::Reqwest(e))
                })?
                else {
                    break;
                };

                file.write_all(&chunk)
                    .await
                    .map_err(|e| RsFsClientError::Io(e.to_string()))?;
                written += chunk.len() as u64;
                let progress = match total {
                    0 => 1.0,
                    total => (written as f64 / total as f64).min(1.0),
                };
                let _ = sink.add(RsFsDownloadEvent::Progress { progress });
            }

            file.flush()
                .await
                .map_err(|e| RsFsClientError::Io(e.to_string()))?;

            Ok(())
        }
        .await;

        if let Err(error) = result {
            let _ = sink.add(RsFsDownloadEvent::Failed { error });
        }
    }

    /// Asks for a token that authorizes one upload.
    pub async fn prepare_upload(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        request: FsUploadRequest,
    ) -> Result<FsUploadTicket, RsFsClientError> {
        self.inner
            .prepare_upload(protocol, ip, port, request)
            .await
            .map_err(RsFsClientError::from)
    }

    /// Uploads a file into a shared root and emits [RsFsUploadEvent]s on
    /// `sink`.
    #[allow(clippy::too_many_arguments)]
    pub async fn upload(
        &self,
        sink: StreamSink<RsFsUploadEvent>,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        ticket: FsUploadTicket,
        binary: Option<crate::api::stream::Dart2RustStreamReceiver>,
        path: Option<String>,
        file_descriptor: Option<i32>,
        content_length: u64,
        cancel_token: &RsCancellationToken,
    ) {
        let result = async {
            let content = resolve_content(binary, path, file_descriptor)?;
            let last_emit = std::cell::Cell::new(None::<std::time::Instant>);
            let progress_sink = sink.clone();
            let progress = move |sent: u64| {
                let now = std::time::Instant::now();
                let is_final = sent >= content_length;
                if !is_final {
                    if let Some(last) = last_emit.get() {
                        if now.duration_since(last) < std::time::Duration::from_millis(20) {
                            return;
                        }
                    }
                }
                last_emit.set(Some(now));
                let progress = match content_length {
                    0 => 1.0,
                    total => (sent as f64 / total as f64).min(1.0),
                };
                let _ = progress_sink.add(RsFsUploadEvent::Progress { progress });
            };

            self.inner
                .upload(
                    protocol,
                    ip,
                    port,
                    &ticket,
                    content,
                    progress,
                    cancel_token.inner.clone(),
                )
                .await
                .map_err(RsFsClientError::from)?;

            Ok(())
        }
        .await;

        if let Err(error) = result {
            let _ = sink.add(RsFsUploadEvent::Failed { error });
        }
    }

    /// Creates a directory, removes, moves or copies an entry.
    pub async fn op(
        &self,
        protocol: ProtocolType,
        ip: &str,
        port: u16,
        request: FsOpRequest,
    ) -> Result<(), RsFsClientError> {
        self.inner
            .op(protocol, ip, port, request)
            .await
            .map_err(RsFsClientError::from)
    }
}

/// Opens the local file a download is written to.
async fn open_target(
    path: Option<String>,
    file_descriptor: Option<i32>,
) -> Result<tokio::fs::File, RsFsClientError> {
    match (path, file_descriptor) {
        (Some(path), None) => tokio::fs::File::create(&path)
            .await
            .map_err(|e| RsFsClientError::Io(format!("Failed to create {path}: {e}"))),
        (None, Some(file_descriptor)) => {
            #[cfg(target_os = "android")]
            {
                use std::os::fd::FromRawFd;

                // SAFETY: the descriptor is owned by this download; wrapping it
                // in a File transfers that ownership, so it is closed once the
                // transfer ends.
                let std_file = unsafe { std::fs::File::from_raw_fd(file_descriptor) };
                Ok(tokio::fs::File::from_std(std_file))
            }
            #[cfg(not(target_os = "android"))]
            {
                let _ = file_descriptor;
                Err(RsFsClientError::Other(
                    "File descriptors are only supported on Android".to_string(),
                ))
            }
        }
        _ => Err(RsFsClientError::Other(
            "Exactly one download target must be provided".to_string(),
        )),
    }
}

fn resolve_content(
    binary: Option<crate::api::stream::Dart2RustStreamReceiver>,
    path: Option<String>,
    file_descriptor: Option<i32>,
) -> Result<FileContent, RsFsClientError> {
    match (binary, path, file_descriptor) {
        (Some(binary), None, None) => Ok(FileContent::Stream(binary.receiver)),
        (None, Some(path), None) => Ok(FileContent::Path(path.into())),
        (None, None, Some(file_descriptor)) => {
            #[cfg(target_os = "android")]
            {
                Ok(FileContent::Fd(file_descriptor))
            }
            #[cfg(not(target_os = "android"))]
            {
                let _ = file_descriptor;
                Err(RsFsClientError::Other(
                    "File descriptors are only supported on Android".to_string(),
                ))
            }
        }
        _ => Err(RsFsClientError::Other(
            "Exactly one upload content source must be provided".to_string(),
        )),
    }
}

/// An event emitted while [RsFsClient::download] runs.
#[derive(Clone)]
pub enum RsFsDownloadEvent {
    /// The progress as a fraction (0.0 to 1.0). Throttled.
    Progress { progress: f64 },

    /// The download failed. Always the last event of the stream.
    Failed { error: RsFsClientError },
}

/// An event emitted while [RsFsClient::upload] runs.
#[derive(Clone)]
pub enum RsFsUploadEvent {
    /// The progress as a fraction (0.0 to 1.0). Throttled.
    Progress { progress: f64 },

    /// The upload failed. Always the last event of the stream.
    Failed { error: RsFsClientError },
}

#[derive(Clone)]
pub enum RsFsClientError {
    StatusCode {
        status: u16,
        message: Option<String>,
    },

    /// The request got no response: the connection could not be established
    /// (refused, timed out, failed TLS handshake) or broke before the peer
    /// answered.
    Unreachable(String),

    Reqwest(String),
    Json(String),
    Io(String),
    Cancelled,
    Other(String),
}

impl From<localsend::http::client::ClientError> for RsFsClientError {
    fn from(e: localsend::http::client::ClientError) -> Self {
        use localsend::http::client::ClientError;

        // reqwest errors include the request URL, which carries the token.
        let e = match e {
            ClientError::Reqwest(e) => ClientError::Reqwest(e.without_url()),
            e => e,
        };
        if e.is_unreachable() {
            return RsFsClientError::Unreachable(ErrorChain(&e).to_string());
        }
        match e {
            ClientError::StatusCode(e) => RsFsClientError::StatusCode {
                status: e.status,
                message: e.message,
            },
            ClientError::Reqwest(e) => RsFsClientError::Reqwest(ErrorChain(&e).to_string()),
            ClientError::Json(e) => RsFsClientError::Json(e.to_string()),
            ClientError::Io(e) => RsFsClientError::Io(e.to_string()),
            ClientError::Cancelled => RsFsClientError::Cancelled,
            ClientError::Other(e) => RsFsClientError::Other(e.to_string()),
        }
    }
}

// --- mirrors --------------------------------------------------------------
//
// The DTOs live in the `localsend` core crate, so flutter_rust_bridge needs an
// explicit mirror to generate the Dart counterpart.

#[frb(mirror(FsRootKind))]
pub enum _FsRootKind {
    Local,
    AndroidSaf,
    Virtual,
}

#[frb(mirror(FsRoot))]
pub struct _FsRoot {
    pub id: String,
    pub label: String,
    pub kind: FsRootKind,
    pub read_only: bool,
}

#[frb(mirror(FsEntryKind))]
pub enum _FsEntryKind {
    File,
    Directory,
    Symlink,
    Other,
}

#[frb(mirror(FsEntry))]
pub struct _FsEntry {
    pub name: String,
    pub path: String,
    pub kind: FsEntryKind,
    pub size: u64,
    pub modified: Option<String>,
    pub mime: Option<String>,
    pub etag: Option<String>,
    pub read_only: bool,
}

#[frb(mirror(FsInfoResponse))]
pub struct _FsInfoResponse {
    pub api_version: u32,
    pub writable: bool,
    pub roots: Vec<FsRoot>,
    pub max_upload_size: Option<u64>,
    pub features: Vec<String>,
}

#[frb(mirror(FsSort))]
pub enum _FsSort {
    Name,
    Modified,
    Size,
    Kind,
}

#[frb(mirror(FsListRequest))]
pub struct _FsListRequest {
    pub root: String,
    pub path: String,
    pub offset: u32,
    pub limit: u32,
    pub sort: FsSort,
    pub directories_first: bool,
    pub include_hidden: bool,
}

#[frb(mirror(FsListResponse))]
pub struct _FsListResponse {
    pub entries: Vec<FsEntry>,
    pub next_offset: Option<u32>,
    pub total: Option<u32>,
}

#[frb(mirror(FsStatRequest))]
pub struct _FsStatRequest {
    pub root: String,
    pub path: String,
}

#[frb(mirror(FsStatResponse))]
pub struct _FsStatResponse {
    pub entry: FsEntry,
}

#[frb(mirror(FsDownloadRequest))]
pub struct _FsDownloadRequest {
    pub root: String,
    pub path: String,
}

#[frb(mirror(FsDownloadTicket))]
pub struct _FsDownloadTicket {
    pub session_id: String,
    pub file_id: String,
    pub token: String,
    pub entry: FsEntry,
    pub mime: String,
    pub expires_in: u32,
}

#[frb(mirror(FsUploadRequest))]
pub struct _FsUploadRequest {
    pub root: String,
    pub path: String,
    pub file_name: String,
    pub size: u64,
    pub overwrite: bool,
    pub sha256: Option<String>,
}

#[frb(mirror(FsUploadTicket))]
pub struct _FsUploadTicket {
    pub session_id: String,
    pub file_id: String,
    pub token: String,
    pub entry: Option<FsEntry>,
    pub expires_in: u32,
}

#[frb(mirror(FsOpRequest))]
pub enum _FsOpRequest {
    Mkdir {
        root: String,
        path: String,
    },
    Remove {
        root: String,
        path: String,
        recursive: bool,
    },
    Move {
        root: String,
        from: String,
        to: String,
        overwrite: bool,
    },
    Copy {
        root: String,
        from: String,
        to: String,
        overwrite: bool,
    },
}

#[frb(mirror(FsRequestPayload))]
pub enum _FsRequestPayload {
    Info,
    List {
        request: FsListRequest,
    },
    Stat {
        request: FsStatRequest,
    },
    Read {
        request: FsDownloadRequest,
    },
    UploadPlan {
        request: FsUploadRequest,
    },
    UploadWrite {
        request: FsUploadRequest,
    },
    Op {
        request: FsOpRequest,
    },
}

#[frb(mirror(FsResponse))]
pub enum _FsResponse {
    Info {
        info: FsInfoResponse,
    },
    List {
        list: FsListResponse,
    },
    Stat {
        stat: FsStatResponse,
    },
    Download {
        source: FsContentSource,
    },
    UploadTarget {
        target: FsUploadTarget,
    },
    Done,
    Error {
        error: FsError,
    },
    Denied,
}

#[frb(mirror(FsError))]
pub struct _FsError {
    pub status: u16,
    pub message: String,
}

#[frb(mirror(FsContentSource))]
pub struct _FsContentSource {
    pub path: Option<String>,
    pub file_descriptor: Option<i32>,
    pub size: u64,
    pub entry: FsEntry,
    pub mime: Option<String>,
    pub etag: Option<String>,
}

#[frb(mirror(FsUploadTarget))]
pub struct _FsUploadTarget {
    pub path: Option<String>,
    pub file_descriptor: Option<i32>,
    pub entry: FsEntry,
}
