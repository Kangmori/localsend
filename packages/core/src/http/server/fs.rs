//! Server side of the remote file browser ("fs") endpoints.
//!
//! The endpoints are an optional extension: they are only served when the
//! application turned the file browser on
//! ([`crate::http::server::ServerHandle::set_file_browser`]).
//!
//! `core` deliberately does no file system work here. It
//! - authenticates the peer (an mTLS client certificate is mandatory, because
//!   only the SHA-256 fingerprint of its certificate cannot be spoofed),
//! - validates the *shape* of the requested paths, so no absolute path, `..`
//!   component, drive letter, reserved device name or NUL ever reaches the
//!   application,
//! - rate limits peers and bounds the number of concurrent requests,
//! - forwards each request to the application, which resolves it against the
//!   roots the local user shares (through `std::fs` on Windows or the Storage
//!   Access Framework on Android) and answers [`FsResponse`],
//! - streams content to the peer, including `Range` support, so the
//!   application never has to deal with HTTP.
//!
//! The application is the only authority on *which* roots exist and which peer
//! may see them, which is why the authorization check happens there and not
//! here.

use crate::http::dto_fs::{
    FS_API_VERSION, FS_LIST_MAX_LIMIT, FsContentSource, FsDownloadRequest, FsDownloadTicket,
    FsEntry, FsEntryKind, FsError, FsListRequest, FsOpRequest, FsRequestPayload, FsResponse,
    FsStatRequest, FsStatResponse, FsUploadRequest, FsUploadTarget, FsUploadTicket,
};
use crate::http::server::common::error::AppError;
use crate::http::server::common::query::parse_query;
use crate::http::server::common::response::{empty_body, BoxedBody, JsonResponse};
use crate::http::server::common::save::{FileTimestamps, FileUploadTarget, SaveResult};
use crate::http::server::v2::ServerEventV2;
use crate::http::server::{AppState, PeerIp, RequestClientInfo};
use crate::util::filename;
use bytes::Bytes;
use http_body_util::{BodyExt, StreamBody};
use hyper::body::{Frame, Incoming};
use hyper::{header, Request, Response, StatusCode};
use lru::LruCache;
use serde::de::DeserializeOwned;
use std::collections::HashMap;
use std::num::NonZeroUsize;
use std::path::PathBuf;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Arc;
use std::time::{Duration, Instant};
use tokio::io::{AsyncReadExt, AsyncSeekExt};
use tokio::sync::{mpsc, oneshot, Mutex, Semaphore};
use tokio_stream::wrappers::ReceiverStream;
use tokio_stream::StreamExt;
use uuid::Uuid;

/// Largest JSON body accepted by an fs endpoint. The requests only carry
/// paths and a handful of flags.
const MAX_JSON_BODY: usize = 64 * 1024;

/// How long the application may take to answer a forwarded request before the
/// peer gets a `504`.
const APP_RESPONSE_TIMEOUT: Duration = Duration::from_secs(30);

/// Requests a single peer may issue per [`RATE_LIMIT_WINDOW`].
const RATE_LIMIT_REQUESTS: u32 = 120;
const RATE_LIMIT_WINDOW: Duration = Duration::from_secs(10);

/// Upper bound of forwarded requests in flight at the same time, across all
/// peers.
const MAX_INFLIGHT_REQUESTS: usize = 16;

/// Upper bound of open download/upload tickets.
const MAX_TICKETS: usize = 256;

/// Longest `/`-separated relative path accepted from a peer.
const MAX_REL_PATH_LEN: usize = 4096;

/// Longest single path component accepted from a peer.
const MAX_COMPONENT_LEN: usize = 255;

/// Chunk size used when streaming a file to the peer.
const READ_BUFFER_SIZE: usize = 256 * 1024;

/// Chunks that may be queued while streaming, i.e. the read-ahead of one
/// download.
const STREAM_CHANNEL_CAPACITY: usize = 4;

/// Reason reported to a peer that presents no client certificate.
const NO_CERT: &str = "The file browser requires an encrypted connection with a client certificate";

/// Configuration of the remote file browser, decided by the application.
#[derive(Clone, Debug)]
pub struct FileBrowserConfig {
    /// Whether mutating requests (`op`, `upload`) are served at all. Read-only
    /// sharing is the safe default for a feature that hands out file access.
    pub writable: bool,

    /// Largest file a peer may upload. `None` means no limit beyond the
    /// platform's.
    pub max_upload_size: Option<u64>,

    /// How long a download or upload token stays valid.
    pub ticket_ttl: Duration,
}

impl Default for FileBrowserConfig {
    fn default() -> Self {
        Self {
            writable: false,
            max_upload_size: None,
            ticket_ttl: Duration::from_secs(60),
        }
    }
}

/// Why a ticket was issued, so a download token cannot be used to upload.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum FsTicketKind {
    Download,
    Upload,
}

/// A single-use, short-lived authorization to transfer one file.
///
/// The token is bound to the peer (fingerprint and IP) that asked for it, so
/// another device on the network cannot use a token it observed.
struct FsTicket {
    kind: FsTicketKind,
    token: String,
    ip: PeerIp,
    fingerprint: String,
    root: String,
    path: String,
    /// The metadata of the file, as the application reported it.
    entry: FsEntry,
    /// The validated upload request, for [`FsTicketKind::Upload`].
    upload: Option<FsUploadRequest>,
    expires: Instant,
}

/// Requests seen in the current rate-limit window of one peer.
struct RequestWindow {
    started: Instant,
    count: u32,
}

/// Runtime state of the file browser endpoints.
pub(crate) struct FsState {
    /// Channel on which requests are forwarded to the application.
    event_tx: mpsc::Sender<ServerEventV2>,

    config: FileBrowserConfig,

    /// Open tickets, keyed by `(session_id, file_id)`.
    tickets: Mutex<HashMap<(String, String), FsTicket>>,

    /// Request counters per peer fingerprint.
    requests: Mutex<LruCache<String, RequestWindow>>,

    /// Bounds the number of requests forwarded to the application at once.
    inflight: Arc<Semaphore>,

    /// Source of the request IDs used in logs.
    next_request: AtomicU64,
}

impl FsState {
    /// Creates the runtime state and wraps it for [`AppState`].
    pub(crate) fn new(
        event_tx: mpsc::Sender<ServerEventV2>,
        config: FileBrowserConfig,
    ) -> Arc<Self> {
        Arc::new(Self {
            event_tx,
            config,
            tickets: Mutex::new(HashMap::new()),
            requests: Mutex::new(LruCache::new(NonZeroUsize::new(1000).unwrap())),
            inflight: Arc::new(Semaphore::new(MAX_INFLIGHT_REQUESTS)),
            next_request: AtomicU64::new(1),
        })
    }

    /// The endpoints this server serves, so a client can hide what is missing.
    fn features(&self) -> Vec<String> {
        let mut features = vec![
            "info".to_string(),
            "list".to_string(),
            "stat".to_string(),
            "download".to_string(),
        ];
        if self.config.writable {
            features.push("upload".to_string());
            features.push("op".to_string());
        }
        features
    }

    /// Counts a request of `fingerprint` and fails when the peer is over its
    /// budget.
    async fn charge(&self, fingerprint: &str) -> Result<(), AppError> {
        let mut requests = self.requests.lock().await;
        let now = Instant::now();
        let count = match requests.get_mut(fingerprint) {
            Some(window) if now.duration_since(window.started) < RATE_LIMIT_WINDOW => {
                window.count = window.count.saturating_add(1);
                window.count
            }
            _ => {
                requests.put(
                    fingerprint.to_string(),
                    RequestWindow {
                        started: now,
                        count: 1,
                    },
                );
                1
            }
        };

        if count > RATE_LIMIT_REQUESTS {
            tracing::warn!("Refusing file browser request of {fingerprint}: rate limit reached");
            return Err(AppError::Message(
                StatusCode::TOO_MANY_REQUESTS,
                "Too many file browser requests".to_string(),
            ));
        }

        Ok(())
    }

    /// Stores `ticket` and returns the session ID, file ID and token the peer
    /// gets.
    async fn issue_ticket(&self, mut ticket: FsTicket) -> (String, String, String) {
        let session_id = Uuid::new_v4().to_string();
        let file_id = Uuid::new_v4().to_string();
        let token = Uuid::new_v4().to_string();
        ticket.token = token.clone();

        let mut tickets = self.tickets.lock().await;
        // Bounded: dropping stale entries keeps a peer from filling the map
        // with tickets it never redeems.
        if tickets.len() >= MAX_TICKETS {
            let now = Instant::now();
            tickets.retain(|_, ticket| ticket.expires > now);
            if tickets.len() >= MAX_TICKETS {
                tickets.clear();
            }
        }
        tickets.insert((session_id.clone(), file_id.clone()), ticket);

        (session_id, file_id, token)
    }

    /// Consumes a ticket, checking that it belongs to this peer, has the
    /// expected kind, carries the expected token and has not expired.
    async fn take_ticket(
        &self,
        kind: FsTicketKind,
        session_id: &str,
        file_id: &str,
        token: &str,
        client_info: &RequestClientInfo,
    ) -> Result<FsTicket, AppError> {
        let fingerprint = peer_identity(client_info)?;

        let ticket = {
            let mut tickets = self.tickets.lock().await;
            tickets.remove(&(session_id.to_string(), file_id.to_string()))
        };

        let Some(ticket) = ticket else {
            return Err(invalid_ticket());
        };

        let valid = ticket.kind == kind
            && ticket.ip == client_info.ip
            && ticket.fingerprint.eq_ignore_ascii_case(&fingerprint)
            && ticket.expires > Instant::now()
            && constant_time_eq(ticket.token.as_bytes(), token.as_bytes());

        match valid {
            true => Ok(ticket),
            false => Err(invalid_ticket()),
        }
    }
}

/// Compares two byte strings without an early exit.
fn constant_time_eq(a: &[u8], b: &[u8]) -> bool {
    if a.len() != b.len() {
        return false;
    }
    let mut diff = 0u8;
    for (x, y) in a.iter().zip(b.iter()) {
        diff |= x ^ y;
    }
    diff == 0
}

fn require_fs(state: &AppState) -> Result<Arc<FsState>, AppError> {
    let fs = state
        .fs
        .read()
        .unwrap_or_else(|err| err.into_inner())
        .clone();

    fs.ok_or(AppError::Status(StatusCode::NOT_FOUND))
}

/// The peer's verified identity: the SHA-256 fingerprint of its client
/// certificate.
///
/// A client certificate is mandatory: without TLS the fingerprint is only
/// claimed, so any device could pretend to be a favorite one.
fn peer_identity(client_info: &RequestClientInfo) -> Result<String, AppError> {
    match client_info.cert {
        Some(_) => client_info.sender_fingerprint("").ok_or_else(|| {
            AppError::Message(StatusCode::FORBIDDEN, NO_CERT.to_string())
        }),
        None => Err(AppError::Message(
            StatusCode::FORBIDDEN,
            NO_CERT.to_string(),
        )),
    }
}

/// Forwards `payload` to the application and awaits its answer.
async fn ask(
    fs: &Arc<FsState>,
    client_info: &RequestClientInfo,
    payload: FsRequestPayload,
) -> Result<FsResponse, AppError> {
    let fingerprint = peer_identity(client_info)?;
    fs.charge(&fingerprint).await?;

    let _permit = fs
        .inflight
        .acquire()
        .await
        .map_err(|_| AppError::Status(StatusCode::INTERNAL_SERVER_ERROR))?;

    let request_id = format!("fs-{}", fs.next_request.fetch_add(1, Ordering::Relaxed));
    let (response_tx, response_rx) = oneshot::channel();

    tracing::debug!("Forwarding {request_id}: {}", payload.describe());

    fs.event_tx
        .send(ServerEventV2::FsRequest {
            request_id: request_id.clone(),
            ip: client_info.ip,
            sender_fingerprint: Some(fingerprint),
            request: payload,
            response_tx,
        })
        .await
        .map_err(|_| AppError::Status(StatusCode::INTERNAL_SERVER_ERROR))?;

    match tokio::time::timeout(APP_RESPONSE_TIMEOUT, response_rx).await {
        Ok(Ok(response)) => Ok(response),
        Ok(Err(_)) => {
            tracing::warn!("{request_id}: the application dropped the response channel");
            Err(AppError::Status(StatusCode::INTERNAL_SERVER_ERROR))
        }
        Err(_) => {
            tracing::warn!("{request_id}: the application did not answer in time");
            Err(AppError::Message(
                StatusCode::GATEWAY_TIMEOUT,
                "The device did not answer".to_string(),
            ))
        }
    }
}

/// Turns an application answer that is not the expected one into an error
/// response.
fn unexpected(response: FsResponse, expected: &str) -> AppError {
    match response {
        FsResponse::Error { error: FsError { status, message } } => AppError::Message(
            StatusCode::from_u16(status).unwrap_or(StatusCode::INTERNAL_SERVER_ERROR),
            message,
        ),
        FsResponse::Denied => AppError::Message(
            StatusCode::FORBIDDEN,
            "The device does not share files with this device".to_string(),
        ),
        other => {
            tracing::warn!("Unexpected file browser answer, expected {expected}: {other:?}");
            AppError::Status(StatusCode::INTERNAL_SERVER_ERROR)
        }
    }
}

/// Reads a (small) JSON request body.
async fn json_body<T: DeserializeOwned>(body: Incoming) -> Result<T, AppError> {
    let mut body = body;
    let mut buffer = Vec::new();
    while let Some(frame) = body.frame().await {
        let frame = frame?;
        let Ok(data) = frame.into_data() else {
            continue;
        };
        if buffer.len() + data.len() > MAX_JSON_BODY {
            return Err(AppError::Message(
                StatusCode::PAYLOAD_TOO_LARGE,
                "Request body too large".to_string(),
            ));
        }
        buffer.extend_from_slice(&data);
    }

    serde_json::from_slice(&buffer).map_err(|err| {
        tracing::warn!("Failed to parse file browser JSON body: {err:#}");
        AppError::BadRequest("Invalid JSON body".to_string())
    })
}

// --- path validation -------------------------------------------------------

/// Names Windows refuses in any directory, or that address a device instead
/// of a file.
const RESERVED_NAMES: [&str; 22] = [
    "con", "prn", "aux", "nul", "com1", "com2", "com3", "com4", "com5", "com6", "com7", "com8",
    "com9", "lpt1", "lpt2", "lpt3", "lpt4", "lpt5", "lpt6", "lpt7", "lpt8", "lpt9",
];

/// Characters that have a meaning in some file system and are therefore never
/// part of a path a peer may address.
const FORBIDDEN_CHARS: [char; 7] = ['<', '>', ':', '"', '|', '?', '*'];

fn has_forbidden_char(value: &str) -> bool {
    value
        .chars()
        .any(|c| FORBIDDEN_CHARS.contains(&c) || c.is_control())
}

/// Validates a root ID chosen by the application.
fn validate_root(root: &str) -> Result<(), AppError> {
    let valid = !root.is_empty()
        && root.len() <= 128
        && !root.starts_with('.')
        && !root.contains('/')
        && !root.contains('\\')
        && !root.chars().any(|c| c.is_control());

    match valid {
        true => Ok(()),
        false => Err(AppError::BadRequest("Invalid root".to_string())),
    }
}

/// Validates and normalizes a `/`-separated path relative to a shared root.
///
/// Accepts an empty path (the root itself). Every other path must be relative:
/// no leading separator, no drive letter, no `..` or `.` component, no empty
/// component, no control character, no character that separates paths or
/// addresses streams on some platform, no reserved Windows device name and no
/// component with a trailing dot or space (which Windows silently strips, so
/// `a.` and `a` would address the same file).
///
/// Returns the normalized path, with backslashes replaced by slashes.
pub(crate) fn validate_rel_path(path: &str) -> Result<String, AppError> {
    let invalid = || AppError::BadRequest("Invalid path".to_string());

    if path.len() > MAX_REL_PATH_LEN {
        return Err(invalid());
    }

    // Some peers hand out Windows paths; treat both separators the same so the
    // normalization is predictable.
    let path = path.replace('\\', "/");
    if path.is_empty() {
        return Ok(String::new());
    }
    if path.starts_with('/') {
        return Err(invalid());
    }

    let mut normalized: Vec<&str> = Vec::new();
    for component in path.split('/') {
        if component.is_empty() || component == "." || component == ".." {
            return Err(invalid());
        }
        if component.len() > MAX_COMPONENT_LEN {
            return Err(invalid());
        }
        if has_forbidden_char(component) {
            return Err(invalid());
        }
        if component.ends_with('.') || component.ends_with(' ') {
            return Err(invalid());
        }
        // `CON`, `NUL.txt`, `COM1` ... address devices, not files.
        let stem = component.split('.').next().unwrap_or(component);
        if RESERVED_NAMES
            .iter()
            .any(|reserved| stem.eq_ignore_ascii_case(reserved))
        {
            return Err(invalid());
        }
        normalized.push(component);
    }

    Ok(normalized.join("/"))
}

/// Validates the file name of an upload request: a single component, no
/// separators, normalized to NFC like the protocol does for file names.
fn validate_file_name(name: &str) -> Result<String, AppError> {
    let name = filename::normalize(name);
    let invalid = || AppError::BadRequest("Invalid file name".to_string());

    if name.is_empty() || name.len() > MAX_COMPONENT_LEN {
        return Err(invalid());
    }
    if name == "." || name == ".." || name.contains('/') || name.contains('\\') {
        return Err(invalid());
    }
    if has_forbidden_char(&name) {
        return Err(invalid());
    }
    if name.ends_with('.') || name.ends_with(' ') {
        return Err(invalid());
    }
    let stem = name.split('.').next().unwrap_or(&name);
    if RESERVED_NAMES
        .iter()
        .any(|reserved| stem.eq_ignore_ascii_case(reserved))
    {
        return Err(invalid());
    }

    Ok(name)
}

// --- HTTP range -----------------------------------------------------------

/// A single range of a file, both bounds inclusive.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(crate) struct ByteRange {
    pub start: u64,
    pub end: u64,
}

impl ByteRange {
    pub(crate) fn len(&self) -> u64 {
        self.end - self.start + 1
    }
}

/// Parses a single `Range` header.
///
/// Returns `Ok(None)` when the header is absent, malformed or asks for multiple
/// ranges: the whole file is served then, which every client accepts.
/// Returns `Err(())` when the range cannot be satisfied (`416`).
pub(crate) fn parse_range(header: Option<&str>, size: u64) -> Result<Option<ByteRange>, ()> {
    let Some(header) = header else {
        return Ok(None);
    };
    let Some(spec) = header.trim().strip_prefix("bytes=") else {
        return Ok(None);
    };
    if spec.contains(',') {
        return Ok(None);
    }

    let Some((start, end)) = spec.split_once('-') else {
        return Ok(None);
    };
    let (start, end) = (start.trim(), end.trim());

    let range = match (start.is_empty(), end.is_empty()) {
        // `bytes=-500`: the last 500 bytes.
        (true, false) => {
            let suffix: u64 = end.parse().map_err(|_| ())?;
            if suffix == 0 || size == 0 {
                return Err(());
            }
            ByteRange {
                start: size.saturating_sub(suffix),
                end: size - 1,
            }
        }
        // `bytes=500-`: from 500 to the end.
        (false, true) => {
            let start: u64 = start.parse().map_err(|_| ())?;
            if start >= size {
                return Err(());
            }
            ByteRange {
                start,
                end: size - 1,
            }
        }
        // `bytes=0-499`: an explicit range, clamped to the file.
        (false, false) => {
            let start: u64 = start.parse().map_err(|_| ())?;
            let end: u64 = end.parse().map_err(|_| ())?;
            if start > end || start >= size {
                return Err(());
            }
            ByteRange {
                start,
                end: end.min(size - 1),
            }
        }
        (true, true) => return Ok(None),
    };

    Ok(Some(range))
}

// --- handlers -------------------------------------------------------------

/// `GET /api/localsend/v3/fs/info`
pub(crate) async fn info(
    state: AppState,
    client_info: RequestClientInfo,
) -> Result<Response<BoxedBody>, AppError> {
    let fs = require_fs(&state)?;
    let response = ask(&fs, &client_info, FsRequestPayload::Info).await?;

    match response {
        FsResponse::Info { mut info } => {
            info.api_version = FS_API_VERSION;
            info.features = fs.features();
            info.writable = info.writable && fs.config.writable;
            info.max_upload_size = info.max_upload_size.or(fs.config.max_upload_size);
            Ok(JsonResponse {
                status: StatusCode::OK,
                body: info,
            }
            .into_response())
        }
        other => Err(unexpected(other, "info")),
    }
}

/// `POST /api/localsend/v3/fs/list`
pub(crate) async fn list(
    req: Request<Incoming>,
    state: AppState,
    client_info: RequestClientInfo,
) -> Result<Response<BoxedBody>, AppError> {
    let fs = require_fs(&state)?;
    let mut request: FsListRequest = json_body(req.into_body()).await?;

    validate_root(&request.root)?;
    request.path = validate_rel_path(&request.path)?;
    request.limit = request.effective_limit().min(FS_LIST_MAX_LIMIT);

    let response = ask(&fs, &client_info, FsRequestPayload::List { request }).await?;

    match response {
        FsResponse::List { list } => Ok(JsonResponse {
            status: StatusCode::OK,
            body: list,
        }
        .into_response()),
        other => Err(unexpected(other, "list")),
    }
}

/// `POST /api/localsend/v3/fs/stat`
pub(crate) async fn stat(
    req: Request<Incoming>,
    state: AppState,
    client_info: RequestClientInfo,
) -> Result<Response<BoxedBody>, AppError> {
    let fs = require_fs(&state)?;
    let mut request: FsStatRequest = json_body(req.into_body()).await?;

    validate_root(&request.root)?;
    request.path = validate_rel_path(&request.path)?;

    let response = ask(&fs, &client_info, FsRequestPayload::Stat { request }).await?;

    match response {
        FsResponse::Stat { stat } => Ok(JsonResponse {
            status: StatusCode::OK,
            body: stat,
        }
        .into_response()),
        other => Err(unexpected(other, "stat")),
    }
}

/// `POST /api/localsend/v3/fs/prepare-download`
pub(crate) async fn prepare_download(
    req: Request<Incoming>,
    state: AppState,
    client_info: RequestClientInfo,
) -> Result<Response<BoxedBody>, AppError> {
    let fs = require_fs(&state)?;
    let mut request: FsDownloadRequest = json_body(req.into_body()).await?;

    validate_root(&request.root)?;
    request.path = validate_rel_path(&request.path)?;
    if request.path.is_empty() {
        return Err(AppError::BadRequest(
            "The shared root itself cannot be downloaded".to_string(),
        ));
    }

    // The metadata is fetched now so the ticket announces the exact size and
    // validator; the content is only opened once the peer actually downloads,
    // so no file descriptor is held while it does not.
    let response = ask(
        &fs,
        &client_info,
        FsRequestPayload::Stat {
            request: FsStatRequest {
                root: request.root.clone(),
                path: request.path.clone(),
            },
        },
    )
    .await?;

    let entry = match response {
        FsResponse::Stat { stat: FsStatResponse { entry } } => entry,
        other => return Err(unexpected(other, "stat")),
    };

    if entry.kind != FsEntryKind::File {
        return Err(AppError::Message(
            StatusCode::BAD_REQUEST,
            "Not a file".to_string(),
        ));
    }

    let fingerprint = peer_identity(&client_info)?;
    let (session_id, file_id, token) = fs
        .issue_ticket(FsTicket {
            kind: FsTicketKind::Download,
            token: String::new(),
            ip: client_info.ip,
            fingerprint,
            root: request.root,
            path: request.path,
            entry: entry.clone(),
            upload: None,
            expires: Instant::now() + fs.config.ticket_ttl,
        })
        .await;

    let mime = entry
        .mime
        .clone()
        .unwrap_or_else(|| "application/octet-stream".to_string());

    Ok(JsonResponse {
        status: StatusCode::OK,
        body: FsDownloadTicket {
            session_id,
            file_id,
            token,
            entry,
            mime,
            expires_in: fs.config.ticket_ttl.as_secs() as u32,
        },
    }
    .into_response())
}

/// `GET /api/localsend/v3/fs/download`
pub(crate) async fn download(
    req: Request<Incoming>,
    state: AppState,
    client_info: RequestClientInfo,
) -> Result<Response<BoxedBody>, AppError> {
    let fs = require_fs(&state)?;
    let query = parse_query(req.uri().query());

    let (Some(session_id), Some(file_id), Some(token)) = (
        query.get("sessionId"),
        query.get("fileId"),
        query.get("token"),
    ) else {
        return Err(AppError::Message(
            StatusCode::BAD_REQUEST,
            "Missing parameters".to_string(),
        ));
    };

    let ticket = fs
        .take_ticket(
            FsTicketKind::Download,
            session_id,
            file_id,
            token,
            &client_info,
        )
        .await?;

    // Conditional request: the peer already has this version.
    if let (Some(etag), Some(if_none_match)) = (
        ticket.entry.etag.as_deref(),
        req.headers()
            .get(header::IF_NONE_MATCH)
            .and_then(|value| value.to_str().ok()),
    ) {
        if if_none_match.trim() == etag {
            let mut response = Response::new(empty_body());
            *response.status_mut() = StatusCode::NOT_MODIFIED;
            return Ok(response);
        }
    }

    let response = ask(
        &fs,
        &client_info,
        FsRequestPayload::Read {
            request: FsDownloadRequest {
                root: ticket.root,
                path: ticket.path,
            },
        },
    )
    .await?;

    let source = match response {
        FsResponse::Download { source } => source,
        other => return Err(unexpected(other, "read")),
    };

    let range = req
        .headers()
        .get(header::RANGE)
        .and_then(|value| value.to_str().ok());

    serve_content(range, source).await
}

/// Builds the streaming response for `source`, honoring a `Range` header.
async fn serve_content(
    range_header: Option<&str>,
    source: FsContentSource,
) -> Result<Response<BoxedBody>, AppError> {
    let size = source.size;
    let entry = source.entry.clone();
    let mime = source
        .mime
        .clone()
        .unwrap_or_else(|| "application/octet-stream".to_string());
    let etag = source.etag.clone().or_else(|| entry.etag.clone());

    let range = match parse_range(range_header, size) {
        Ok(range) => range,
        Err(()) => {
            let mut response = Response::new(empty_body());
            *response.status_mut() = StatusCode::RANGE_NOT_SATISFIABLE;
            response.headers_mut().insert(
                header::CONTENT_RANGE,
                header::HeaderValue::from_str(&format!("bytes */{size}"))
                    .map_err(|_| AppError::Status(StatusCode::INTERNAL_SERVER_ERROR))?,
            );
            return Ok(response);
        }
    };

    let (start, length) = match range {
        Some(range) => (range.start, range.len()),
        None => (0, size),
    };

    let body = file_body(source, start, length)?;

    let mut response = Response::new(body);
    *response.status_mut() = match range {
        Some(_) => StatusCode::PARTIAL_CONTENT,
        None => StatusCode::OK,
    };

    let headers = response.headers_mut();
    headers.insert(
        header::CONTENT_TYPE,
        header::HeaderValue::from_str(&mime)
            .unwrap_or_else(|_| header::HeaderValue::from_static("application/octet-stream")),
    );
    headers.insert(
        header::ACCEPT_RANGES,
        header::HeaderValue::from_static("bytes"),
    );
    headers.insert(header::CONTENT_LENGTH, header::HeaderValue::from(length));

    if let Some(etag) = etag {
        if let Ok(value) = header::HeaderValue::from_str(&etag) {
            headers.insert(header::ETAG, value);
        }
    }

    if let Some(range) = range {
        headers.insert(
            header::CONTENT_RANGE,
            header::HeaderValue::from_str(&format!(
                "bytes {start}-{}/{size}",
                start + range.len() - 1
            ))
            .map_err(|_| AppError::Status(StatusCode::INTERNAL_SERVER_ERROR))?,
        );
    }

    // The entry name is user data and may contain characters a header value
    // cannot hold, so it is sanitized instead of failing the download.
    let file_name = sanitize_header_file_name(&entry.name);
    if let Ok(value) =
        header::HeaderValue::from_str(&format!("attachment; filename=\"{file_name}\""))
    {
        headers.insert(header::CONTENT_DISPOSITION, value);
    }

    Ok(response)
}

/// Keeps only characters that are safe inside a quoted header parameter.
fn sanitize_header_file_name(name: &str) -> String {
    name.chars()
        .map(|c| match c {
            '"' | '\\' | '\r' | '\n' | '/' => '_',
            c if c.is_control() => '_',
            c => c,
        })
        .collect()
}

/// `POST /api/localsend/v3/fs/prepare-upload`
pub(crate) async fn prepare_upload(
    req: Request<Incoming>,
    state: AppState,
    client_info: RequestClientInfo,
) -> Result<Response<BoxedBody>, AppError> {
    let fs = require_fs(&state)?;
    require_writable(&fs)?;

    let mut request: FsUploadRequest = json_body(req.into_body()).await?;
    validate_root(&request.root)?;
    request.path = validate_rel_path(&request.path)?;
    request.file_name = validate_file_name(&request.file_name)?;
    validate_upload_size(&fs, request.size)?;

    let response = ask(
        &fs,
        &client_info,
        FsRequestPayload::UploadPlan { request: request.clone() },
    )
    .await?;

    match response {
        FsResponse::Done | FsResponse::UploadTarget { .. } => {}
        other => return Err(unexpected(other, "upload-plan")),
    }

    let fingerprint = peer_identity(&client_info)?;
    let entry = FsEntry {
        name: request.file_name.clone(),
        path: join_rel_path(&request.path, &request.file_name),
        kind: FsEntryKind::File,
        size: request.size,
        ..Default::default()
    };

    let (session_id, file_id, token) = fs
        .issue_ticket(FsTicket {
            kind: FsTicketKind::Upload,
            token: String::new(),
            ip: client_info.ip,
            fingerprint,
            root: request.root.clone(),
            path: request.path.clone(),
            entry: entry.clone(),
            upload: Some(request),
            expires: Instant::now() + fs.config.ticket_ttl,
        })
        .await;

    Ok(JsonResponse {
        status: StatusCode::OK,
        body: FsUploadTicket {
            session_id,
            file_id,
            token,
            entry: Some(entry),
            expires_in: fs.config.ticket_ttl.as_secs() as u32,
        },
    }
    .into_response())
}

/// `POST /api/localsend/v3/fs/upload`
pub(crate) async fn upload(
    req: Request<Incoming>,
    state: AppState,
    client_info: RequestClientInfo,
) -> Result<Response<BoxedBody>, AppError> {
    let fs = require_fs(&state)?;
    require_writable(&fs)?;

    let query = parse_query(req.uri().query());
    let (Some(session_id), Some(file_id), Some(token)) = (
        query.get("sessionId"),
        query.get("fileId"),
        query.get("token"),
    ) else {
        return Err(AppError::Message(
            StatusCode::BAD_REQUEST,
            "Missing parameters".to_string(),
        ));
    };

    let ticket = fs
        .take_ticket(FsTicketKind::Upload, session_id, file_id, token, &client_info)
        .await?;
    let Some(upload_request) = ticket.upload else {
        return Err(AppError::Status(StatusCode::INTERNAL_SERVER_ERROR));
    };

    let response = ask(
        &fs,
        &client_info,
        FsRequestPayload::UploadWrite { request: upload_request.clone() },
    )
    .await?;

    let target = match response {
        FsResponse::UploadTarget { target } => target,
        other => return Err(unexpected(other, "upload")),
    };

    let (result_tx, _result_rx) = oneshot::channel();
    let target = resolve_upload_target(target, result_tx)?;

    let result = crate::http::server::common::save::save_req_to_target(
        req,
        target,
        upload_request.size,
        upload_request.sha256.as_deref(),
        FileTimestamps::default(),
    )
    .await;

    match result {
        SaveResult::Success => {
            let mut response = Response::new(empty_body());
            *response.status_mut() = StatusCode::OK;
            Ok(response)
        }
        SaveResult::HashMismatch => Err(AppError::Message(
            StatusCode::UNPROCESSABLE_ENTITY,
            "Checksum mismatch".to_string(),
        )),
        SaveResult::Failed => Err(AppError::Status(StatusCode::INTERNAL_SERVER_ERROR)),
    }
}

/// `POST /api/localsend/v3/fs/op`
pub(crate) async fn op(
    req: Request<Incoming>,
    state: AppState,
    client_info: RequestClientInfo,
) -> Result<Response<BoxedBody>, AppError> {
    let fs = require_fs(&state)?;
    require_writable(&fs)?;

    let request: FsOpRequest = json_body(req.into_body()).await?;
    validate_root(request.root())?;

    let request = match request {
        FsOpRequest::Mkdir { root, path } => FsOpRequest::Mkdir {
            root,
            path: validate_rel_path(&path)?,
        },
        FsOpRequest::Remove {
            root,
            path,
            recursive,
        } => {
            let path = validate_rel_path(&path)?;
            if path.is_empty() {
                return Err(AppError::BadRequest(
                    "The shared root itself cannot be removed".to_string(),
                ));
            }
            FsOpRequest::Remove {
                root,
                path,
                recursive,
            }
        }
        FsOpRequest::Move {
            root,
            from,
            to,
            overwrite,
        } => {
            let from = validate_rel_path(&from)?;
            let to = validate_rel_path(&to)?;
            if from.is_empty() || to.is_empty() {
                return Err(AppError::BadRequest(
                    "The shared root itself cannot be moved".to_string(),
                ));
            }
            FsOpRequest::Move {
                root,
                from,
                to,
                overwrite,
            }
        }
        FsOpRequest::Copy {
            root,
            from,
            to,
            overwrite,
        } => {
            let from = validate_rel_path(&from)?;
            let to = validate_rel_path(&to)?;
            if from.is_empty() {
                return Err(AppError::BadRequest(
                    "The shared root itself cannot be copied".to_string(),
                ));
            }
            FsOpRequest::Copy {
                root,
                from,
                to,
                overwrite,
            }
        }
    };

    let response = ask(&fs, &client_info, FsRequestPayload::Op { request }).await?;

    match response {
        FsResponse::Done => {
            let mut response = Response::new(empty_body());
            *response.status_mut() = StatusCode::NO_CONTENT;
            Ok(response)
        }
        other => Err(unexpected(other, "op")),
    }
}

fn require_writable(fs: &Arc<FsState>) -> Result<(), AppError> {
    match fs.config.writable {
        true => Ok(()),
        false => Err(AppError::Message(
            StatusCode::FORBIDDEN,
            "This device only shares files for reading".to_string(),
        )),
    }
}

fn validate_upload_size(fs: &Arc<FsState>, size: u64) -> Result<(), AppError> {
    match fs.config.max_upload_size {
        Some(max) if size > max => Err(AppError::Message(
            StatusCode::PAYLOAD_TOO_LARGE,
            format!("File too large (max {max} bytes)"),
        )),
        _ => Ok(()),
    }
}

fn invalid_ticket() -> AppError {
    AppError::Message(
        StatusCode::FORBIDDEN,
        "Invalid or expired token".to_string(),
    )
}

/// Joins a validated directory path and a validated file name.
fn join_rel_path(directory: &str, file_name: &str) -> String {
    match directory.is_empty() {
        true => file_name.to_string(),
        false => format!("{directory}/{file_name}"),
    }
}

fn resolve_upload_target(
    target: FsUploadTarget,
    result_tx: oneshot::Sender<Result<(), String>>,
) -> Result<FileUploadTarget, AppError> {
    match (target.path, target.file_descriptor) {
        (Some(path), None) => Ok(FileUploadTarget::Path {
            path: PathBuf::from(path),
            result_tx,
            progress_tx: None,
        }),
        #[cfg(target_os = "android")]
        (None, Some(fd)) => Ok(FileUploadTarget::Fd {
            fd,
            result_tx,
            progress_tx: None,
        }),
        _ => {
            let _ = result_tx;
            Err(AppError::Message(
                StatusCode::INTERNAL_SERVER_ERROR,
                "The device did not provide exactly one upload target".to_string(),
            ))
        }
    }
}

/// Streams `length` bytes of `source`, starting at `offset`.
fn file_body(source: FsContentSource, offset: u64, length: u64) -> Result<BoxedBody, AppError> {
    let file = match (source.path.clone(), source.file_descriptor) {
        (Some(path), None) => FileSource::Path(PathBuf::from(path)),
        (None, Some(fd)) => FileSource::Fd(fd),
        _ => {
            tracing::warn!("The application provided an invalid download source");
            return Err(AppError::Status(StatusCode::INTERNAL_SERVER_ERROR));
        }
    };

    let (tx, rx) = mpsc::channel::<Result<Bytes, std::io::Error>>(STREAM_CHANNEL_CAPACITY);
    tokio::spawn(async move {
        stream_file(file, offset, length, tx).await;
    });

    let stream = ReceiverStream::new(rx).map(|chunk| chunk.map(Frame::data));
    Ok(StreamBody::new(stream).boxed())
}

enum FileSource {
    Path(PathBuf),
    #[allow(dead_code)]
    Fd(i32),
}

/// Opens `source` and forwards `length` bytes starting at `offset`.
async fn stream_file(
    source: FileSource,
    offset: u64,
    length: u64,
    tx: mpsc::Sender<Result<Bytes, std::io::Error>>,
) {
    let mut file = match open_source(source).await {
        Ok(file) => file,
        Err(err) => {
            let _ = tx.send(Err(err)).await;
            return;
        }
    };

    if offset > 0 {
        if let Err(err) = file.seek(std::io::SeekFrom::Start(offset)).await {
            let _ = tx.send(Err(err)).await;
            return;
        }
    }

    let mut remaining = length;
    let mut buffer = bytes::BytesMut::new();
    while remaining > 0 {
        buffer.clear();
        buffer.reserve((remaining as usize).min(READ_BUFFER_SIZE));
        match file.read_buf(&mut buffer).await {
            Ok(0) => break,
            Ok(_) => {
                let chunk = buffer.split().freeze();
                remaining = remaining.saturating_sub(chunk.len() as u64);
                if tx.send(Ok(chunk)).await.is_err() {
                    // The peer is gone.
                    break;
                }
            }
            Err(err) => {
                tracing::warn!("Failed to read file content: {err}");
                let _ = tx.send(Err(err)).await;
                break;
            }
        }
    }
}

async fn open_source(source: FileSource) -> Result<tokio::fs::File, std::io::Error> {
    match source {
        FileSource::Path(path) => tokio::fs::File::open(path).await,
        FileSource::Fd(fd) => {
            #[cfg(target_os = "android")]
            {
                use std::os::fd::FromRawFd;

                // SAFETY: the descriptor is owned by this download; wrapping it
                // in a File transfers that ownership, so it is closed once the
                // transfer ends.
                let std_file = unsafe { std::fs::File::from_raw_fd(fd) };
                Ok(tokio::fs::File::from_std(std_file))
            }
            #[cfg(not(target_os = "android"))]
            {
                let _ = fd;
                Err(std::io::Error::new(
                    std::io::ErrorKind::Unsupported,
                    "File descriptors are only supported on Android",
                ))
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_absolute_and_parent_paths() {
        for path in ["/etc/passwd", "..", "../../etc", "a/../../b", "./a", "a//b", "a/./b"] {
            assert!(validate_rel_path(path).is_err(), "{path} must be rejected");
        }
    }

    #[test]
    fn rejects_windows_specific_traps() {
        for path in [r"C:\Windows", "C:/Windows", "a/b:c", "aux", "CON.txt", "a.", "a ", "co*"] {
            assert!(validate_rel_path(path).is_err(), "{path} must be rejected");
        }
    }

    #[test]
    fn rejects_control_and_nul() {
        assert!(validate_rel_path("a\0b").is_err());
        assert!(validate_rel_path("a\nb").is_err());
    }

    #[test]
    fn accepts_and_normalizes_relative_paths() {
        assert_eq!(validate_rel_path("").unwrap(), "");
        assert_eq!(validate_rel_path("a/b/c").unwrap(), "a/b/c");
        assert_eq!(validate_rel_path(r"a\b\c").unwrap(), "a/b/c");
        assert_eq!(validate_rel_path("Photos/2026").unwrap(), "Photos/2026");
        // Unicode names are fine, including non-ASCII.
        assert_eq!(validate_rel_path("图片/假期.jpg").unwrap(), "图片/假期.jpg");
    }

    #[test]
    fn validates_file_names() {
        assert_eq!(validate_file_name("a.txt").unwrap(), "a.txt");
        assert!(validate_file_name("").is_err());
        assert!(validate_file_name("../a").is_err());
        assert!(validate_file_name("a/b").is_err());
        assert!(validate_file_name("nul").is_err());
    }

    #[test]
    fn parses_ranges() {
        assert_eq!(parse_range(None, 100).unwrap(), None);
        assert_eq!(
            parse_range(Some("bytes=0-9"), 100).unwrap(),
            Some(ByteRange { start: 0, end: 9 })
        );
        assert_eq!(
            parse_range(Some("bytes=90-"), 100).unwrap(),
            Some(ByteRange {
                start: 90,
                end: 99
            })
        );
        assert_eq!(
            parse_range(Some("bytes=-10"), 100).unwrap(),
            Some(ByteRange {
                start: 90,
                end: 99
            })
        );
        // Clamped to the file size.
        assert_eq!(
            parse_range(Some("bytes=50-1000"), 100).unwrap(),
            Some(ByteRange {
                start: 50,
                end: 99
            })
        );
        // Satisfiability.
        assert!(parse_range(Some("bytes=100-"), 100).is_err());
        assert!(parse_range(Some("bytes=0-"), 0).is_err());
        // Unsupported or malformed headers fall back to the whole file.
        assert_eq!(parse_range(Some("bytes=0-1,3-4"), 100).unwrap(), None);
        assert_eq!(parse_range(Some("items=0-1"), 100).unwrap(), None);
    }

    #[test]
    fn constant_time_comparison() {
        assert!(constant_time_eq(b"token", b"token"));
        assert!(!constant_time_eq(b"token", b"tokeN"));
        assert!(!constant_time_eq(b"token", b"token "));
    }

    #[test]
    fn root_ids_are_validated() {
        assert!(validate_root("downloads").is_ok());
        assert!(validate_root("").is_err());
        assert!(validate_root("a/b").is_err());
        assert!(validate_root(".hidden").is_err());
    }

    #[test]
    fn header_file_names_are_sanitized() {
        assert_eq!(sanitize_header_file_name("a\"b\\c\nd"), "a_b_c_d");
        assert_eq!(sanitize_header_file_name("图片.jpg"), "图片.jpg");
    }
}
