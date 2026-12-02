//! End-to-end tests of the remote file browser endpoints (`/api/localsend/v3/fs/*`).
//!
//! The server is started for real and queried with the real client, so these
//! tests cover the whole path: mTLS identity, path validation, the application
//! event round trip, token handling and streaming (including `Range`).

use localsend::crypto::cert::{generate_self_signed, SelfSignedCert};
use localsend::http::client::ClientError;
use localsend::http::client::LsFsClient;
use localsend::http::dto_fs::{
    FsContentSource, FsDownloadRequest, FsEntry, FsEntryKind, FsInfoResponse, FsListRequest,
    FsListResponse, FsOpRequest, FsRequestPayload, FsResponse, FsRoot, FsRootKind, FsStatRequest,
    FsStatResponse, FsUploadRequest, FsUploadTarget,
};
use localsend::model::transfer::FileContent;
use localsend::http::server::v2::{PrepareUploadDecisionV2, ServerEventV2};
use localsend::http::server::web::{WebConfig, WebDownloadConfig, WebMode};
use localsend::http::server::{start_with_port, FileBrowserConfig, ServerConfigV2, ServerHandle, TlsConfig};
use localsend::http::state::ClientInfo;
use localsend::model::discovery::{DeviceType, ProtocolType};
use std::collections::HashMap;
use std::path::PathBuf;
use tokio::sync::mpsc;

const FILE_CONTENT: &[u8] = b"hello world";

struct TestServer {
    port: u16,
    stop_tx: tokio::sync::oneshot::Sender<()>,
    handle: ServerHandle,
    dir: PathBuf,
}

impl TestServer {
    async fn shutdown(self) {
        let _ = self.stop_tx.send(());
        self.handle.wait_stopped().await;
        let _ = std::fs::remove_dir_all(&self.dir);
    }
}

/// Starts a server whose stub application shares one directory containing
/// `a.txt`, and returns it together with a client that pins its certificate.
async fn start_server(server_identity: SelfSignedCert, writable: bool) -> (TestServer, LsFsClient) {
    let dir = std::env::temp_dir().join(format!("localsend-fs-{}", uuid::Uuid::new_v4()));
    std::fs::create_dir_all(&dir).expect("failed to create temp dir");
    let file_path = dir.join("a.txt");
    std::fs::write(&file_path, FILE_CONTENT).expect("failed to write test file");

    let entry = FsEntry {
        name: "a.txt".to_string(),
        path: "a.txt".to_string(),
        kind: FsEntryKind::File,
        size: FILE_CONTENT.len() as u64,
        mime: Some("text/plain".to_string()),
        ..Default::default()
    };

    let (event_tx, mut event_rx) = mpsc::channel::<ServerEventV2>(16);
    // Web download pages are only enabled to make the client certificate
    // optional, so the anonymous-peer case can be tested.
    let (web_event_tx, _web_event_rx) = mpsc::channel(16);

    tokio::spawn({
        let file_path = file_path.clone();
        let entry = entry.clone();
        let dir_for_events = dir.clone();
        async move {
            while let Some(event) = event_rx.recv().await {
                match event {
                    ServerEventV2::FsRequest {
                        response_tx,
                        request,
                        ..
                    } => {
                        let response = match request {
                            FsRequestPayload::Info => FsResponse::Info {
                                info: FsInfoResponse {
                                    api_version: 1,
                                    writable,
                                    roots: vec![FsRoot {
                                        id: "share".to_string(),
                                        label: "Share".to_string(),
                                        kind: FsRootKind::Local,
                                        read_only: true,
                                    }],
                                    max_upload_size: None,
                                    features: vec![],
                                },
                            },
                            FsRequestPayload::List { .. } => FsResponse::List {
                                list: FsListResponse {
                                    entries: vec![entry.clone()],
                                    next_offset: None,
                                    total: Some(1),
                                },
                            },
                            FsRequestPayload::Stat { .. } => FsResponse::Stat {
                                stat: FsStatResponse {
                                    entry: entry.clone(),
                                },
                            },
                            FsRequestPayload::Read { .. } => FsResponse::Download {
                                source: FsContentSource {
                                    path: Some(file_path.to_string_lossy().to_string()),
                                    file_descriptor: None,
                                    size: FILE_CONTENT.len() as u64,
                                    entry: entry.clone(),
                                    mime: Some("text/plain".to_string()),
                                    etag: None,
                                },
                            },
                            FsRequestPayload::UploadPlan { request } if writable => {
                                if request.file_name.is_empty() {
                                    FsResponse::bad_request("invalid file name")
                                } else {
                                    FsResponse::Done
                                }
                            }
                            FsRequestPayload::UploadWrite { request } if writable => {
                                let target = dir_for_events.join(&request.file_name);
                                FsResponse::UploadTarget {
                                    target: FsUploadTarget {
                                        path: Some(target.to_string_lossy().to_string()),
                                        file_descriptor: None,
                                        entry: FsEntry {
                                            name: request.file_name.clone(),
                                            path: request.file_name.clone(),
                                            kind: FsEntryKind::File,
                                            size: request.size,
                                            ..Default::default()
                                        },
                                    },
                                }
                            }
                            FsRequestPayload::Op { request } if writable => match request {
                                FsOpRequest::Mkdir { path, .. } => {
                                    let target = dir_for_events.join(&path);
                                    match std::fs::create_dir_all(&target) {
                                        Ok(()) => FsResponse::Done,
                                        Err(err) => FsResponse::internal(err.to_string()),
                                    }
                                }
                                FsOpRequest::Remove { path, .. } => {
                                    let target = dir_for_events.join(&path);
                                    let result = if target.is_dir() {
                                        std::fs::remove_dir_all(&target)
                                    } else {
                                        std::fs::remove_file(&target)
                                    };
                                    match result {
                                        Ok(()) => FsResponse::Done,
                                        Err(err) => FsResponse::internal(err.to_string()),
                                    }
                                }
                                FsOpRequest::Move { from, to, .. } => {
                                    let result = std::fs::rename(
                                        dir_for_events.join(&from),
                                        dir_for_events.join(&to),
                                    );
                                    match result {
                                        Ok(()) => FsResponse::Done,
                                        Err(err) => FsResponse::internal(err.to_string()),
                                    }
                                }
                                FsOpRequest::Copy { from, to, .. } => {
                                    let result = std::fs::copy(
                                        dir_for_events.join(&from),
                                        dir_for_events.join(&to),
                                    );
                                    match result {
                                        Ok(_) => FsResponse::Done,
                                        Err(err) => FsResponse::internal(err.to_string()),
                                    }
                                }
                            },
                            // Writing is refused when the server is read-only.
                            _ => FsResponse::Denied,
                        };
                        let _ = response_tx.send(response);
                    }
                    ServerEventV2::PrepareUpload { decision_tx, .. } => {
                        let _ = decision_tx.send(PrepareUploadDecisionV2::Decline);
                    }
                    _ => {}
                }
            }
        }
    });

    let (stop_tx, stop_rx) = tokio::sync::oneshot::channel();
    let handle = start_with_port(
        0,
        Some(TlsConfig {
            cert: server_identity.certificate_pem.clone(),
            private_key: server_identity.private_key_pem.clone(),
        }),
        ClientInfo {
            alias: "Server".to_string(),
            version: "2.2".to_string(),
            device_model: None,
            device_type: Some(DeviceType::Desktop),
            token: server_identity.fingerprint.clone(),
        },
        None,
        Some(ServerConfigV2 {
            pin: None,
            verify_checksums: false,
            event_tx,
        }),
        WebConfig {
            mode: WebMode::Download(WebDownloadConfig {
                files: HashMap::new(),
                pin: None,
                event_tx: web_event_tx,
            }),
            ..Default::default()
        },
        stop_rx,
    )
    .await
    .expect("failed to start server");

    assert!(
        handle.set_file_browser(Some(FileBrowserConfig {
            writable,
            max_upload_size: None,
            ticket_ttl: std::time::Duration::from_secs(30),
        })),
        "the file browser could not be enabled"
    );

    let client_identity = generate_self_signed().expect("failed to generate client certificate");
    let client = LsFsClient::try_new(
        &client_identity.private_key_pem,
        &client_identity.certificate_pem,
        Some(server_identity.fingerprint),
        None,
    )
    .expect("failed to create fs client");

    (
        TestServer {
            port: handle.port(),
            stop_tx,
            handle,
            dir,
        },
        client,
    )
}

#[tokio::test]
async fn lists_and_downloads_with_range() {
    let (server, client) = start_server(generate_self_signed().unwrap(), false).await;

    let info = client
        .info(ProtocolType::Https, "127.0.0.1", server.port)
        .await
        .expect("info failed");
    assert_eq!(info.api_version, 1);
    assert_eq!(info.roots.len(), 1);
    assert_eq!(info.roots[0].id, "share");
    // The server fills in its own capabilities.
    assert!(info.features.iter().any(|feature| feature == "download"));

    let list = client
        .list(
            ProtocolType::Https,
            "127.0.0.1",
            server.port,
            FsListRequest {
                root: "share".to_string(),
                ..Default::default()
            },
        )
        .await
        .expect("list failed");
    assert_eq!(list.entries.len(), 1);
    assert_eq!(list.entries[0].name, "a.txt");

    let ticket = client
        .prepare_download(
            ProtocolType::Https,
            "127.0.0.1",
            server.port,
            FsDownloadRequest {
                root: "share".to_string(),
                path: "a.txt".to_string(),
            },
        )
        .await
        .expect("prepare-download failed");
    assert_eq!(ticket.entry.size, FILE_CONTENT.len() as u64);
    assert_eq!(ticket.mime, "text/plain");

    let response = client
        .download(
            ProtocolType::Https,
            "127.0.0.1",
            server.port,
            &ticket,
            Some("bytes=1-3"),
        )
        .await
        .expect("download failed");
    assert_eq!(
        response.status(),
        localsend::reqwest::StatusCode::PARTIAL_CONTENT
    );
    assert_eq!(
        response
            .headers()
            .get("content-range")
            .and_then(|value| value.to_str().ok()),
        Some("bytes 1-3/11")
    );
    assert_eq!(response.bytes().await.unwrap().as_ref(), b"ell");

    // The token is single use.
    let reused = client
        .download(ProtocolType::Https, "127.0.0.1", server.port, &ticket, None)
        .await;
    assert!(
        matches!(reused, Err(ClientError::StatusCode(ref error)) if error.status == 403),
        "a reused token must be rejected"
    );

    server.shutdown().await;
}

#[tokio::test]
async fn rejects_path_traversal_and_anonymous_peers() {
    let (server, client) = start_server(generate_self_signed().unwrap(), false).await;

    // `..` never reaches the application.
    let traversal = client
        .stat(
            ProtocolType::Https,
            "127.0.0.1",
            server.port,
            FsStatRequest {
                root: "share".to_string(),
                path: "../secret".to_string(),
            },
        )
        .await;
    assert!(
        matches!(traversal, Err(ClientError::StatusCode(ref error)) if error.status == 400),
        "a traversing path must be rejected with 400"
    );

    // A peer without a client certificate is not served, even though the
    // connection itself is accepted (the web pages are served).
    let anonymous = localsend::reqwest::Client::builder()
        .danger_accept_invalid_certs(true)
        .no_proxy()
        .build()
        .expect("failed to create anonymous client");
    let url = format!("https://127.0.0.1:{}/api/localsend/v3/fs/info", server.port);
    let response = anonymous
        .get(&url)
        .send()
        .await
        .expect("the anonymous request must reach the server");
    assert_eq!(
        response.status(),
        localsend::reqwest::StatusCode::FORBIDDEN,
        "an anonymous peer must not use the file browser"
    );

    server.shutdown().await;
}

#[tokio::test]
async fn uploads_and_mutates_when_writable() {
    let (server, client) = start_server(generate_self_signed().unwrap(), true).await;

    let source = std::env::temp_dir().join(format!("localsend-upload-{}", uuid::Uuid::new_v4()));
    std::fs::write(&source, b"uploaded!").expect("failed to write the upload source");

    let ticket = client
        .prepare_upload(
            ProtocolType::Https,
            "127.0.0.1",
            server.port,
            FsUploadRequest {
                root: "share".to_string(),
                path: String::new(),
                file_name: "b.txt".to_string(),
                size: 9,
                overwrite: true,
                sha256: None,
            },
        )
        .await
        .expect("prepare-upload failed");

    client
        .upload(
            ProtocolType::Https,
            "127.0.0.1",
            server.port,
            &ticket,
            FileContent::Path(source.clone()),
            |_| {},
            tokio_util::sync::CancellationToken::new(),
        )
        .await
        .expect("upload failed");
    assert_eq!(std::fs::read(server.dir.join("b.txt")).unwrap(), b"uploaded!");

    client
        .op(
            ProtocolType::Https,
            "127.0.0.1",
            server.port,
            FsOpRequest::Mkdir {
                root: "share".to_string(),
                path: "newdir".to_string(),
            },
        )
        .await
        .expect("mkdir failed");
    assert!(server.dir.join("newdir").is_dir());

    client
        .op(
            ProtocolType::Https,
            "127.0.0.1",
            server.port,
            FsOpRequest::Move {
                root: "share".to_string(),
                from: "b.txt".to_string(),
                to: "c.txt".to_string(),
                overwrite: false,
            },
        )
        .await
        .expect("move failed");
    assert!(server.dir.join("c.txt").is_file());

    client
        .op(
            ProtocolType::Https,
            "127.0.0.1",
            server.port,
            FsOpRequest::Remove {
                root: "share".to_string(),
                path: "c.txt".to_string(),
                recursive: false,
            },
        )
        .await
        .expect("remove failed");
    assert!(!server.dir.join("c.txt").exists());

    let _ = std::fs::remove_file(&source);
    server.shutdown().await;
}

#[tokio::test]
async fn rejects_writes_on_a_read_only_server() {
    let (server, client) = start_server(generate_self_signed().unwrap(), false).await;

    let result = client
        .prepare_upload(
            ProtocolType::Https,
            "127.0.0.1",
            server.port,
            FsUploadRequest {
                root: "share".to_string(),
                path: String::new(),
                file_name: "b.txt".to_string(),
                size: 1,
                overwrite: true,
                sha256: None,
            },
        )
        .await;
    assert!(
        matches!(result, Err(ClientError::StatusCode(ref error)) if error.status == 403),
        "a read-only server must refuse uploads"
    );

    server.shutdown().await;
}
