//! DTOs of the remote file browser ("fs") API.
//!
//! The fs API is an optional, purely local-network extension of the protocol:
//! it lets a device that the user trusts (a favorite / verified device) list
//! and read the directories that the local user explicitly shares, like a
//! small network drive.
//!
//! Every fs request is authorized by the application, not by the core crate:
//! the core knows the peer's identity (the SHA-256 fingerprint of its client
//! certificate, verified during the mTLS handshake) and forwards the request
//! to the application, which decides whether that identity may access the
//! shared roots and which platform API resolves the path (`std::fs` on
//! Windows/macOS/Linux, the Storage Access Framework on Android).
//!
//! Therefore the requests in this module never carry absolute OS paths: they
//! carry a [`FsRoot::id`] chosen by the application plus a `/`-separated path
//! relative to that root.

use serde::{Deserialize, Serialize};

/// Version of the fs API implemented by this crate.
///
/// Peers compare it before using the endpoints, so the API can evolve: a
/// client only uses the endpoints it knows for the version the server
/// announces.
pub const FS_API_VERSION: u32 = 1;

/// Default and maximal number of entries returned by a single `list` request.
pub const FS_LIST_DEFAULT_LIMIT: u32 = 500;
pub const FS_LIST_MAX_LIMIT: u32 = 2000;

/// How a shared root is backed on the device that shares it.
#[derive(Clone, Copy, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum FsRootKind {
    /// A directory of the local file system (`std::fs`).
    #[default]
    Local,

    /// A directory tree picked through the Android Storage Access Framework.
    /// Paths below it are resolved by the application through `DocumentFile`.
    AndroidSaf,

    /// A virtual root the application synthesizes (e.g. "recent files").
    Virtual,
}

/// A directory the local user shares with trusted devices.
#[derive(Clone, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsRoot {
    /// Stable identifier the peer uses in every request. Never a raw OS path,
    /// so the peer cannot address anything outside the shared roots.
    pub id: String,

    /// Human readable label shown to the peer (e.g. "Downloads").
    pub label: String,

    /// Backend of the root, so the peer can render it appropriately.
    #[serde(default)]
    pub kind: FsRootKind,

    /// Whether the root is writable for the peer. Read-only roots reject
    /// every mutating request, even when the peer is otherwise allowed to
    /// write.
    #[serde(default)]
    pub read_only: bool,
}

/// The kind of a directory entry.
#[derive(Clone, Copy, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum FsEntryKind {
    #[default]
    File,
    Directory,
    Symlink,
    Other,
}

/// A single directory entry, or the metadata of a single file.
#[derive(Clone, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsEntry {
    /// The entry name, without any directory component.
    pub name: String,

    /// The `/`-separated path relative to the root. Empty for the root itself.
    #[serde(default)]
    pub path: String,

    #[serde(default)]
    pub kind: FsEntryKind,

    /// Size in bytes. `0` for directories.
    #[serde(default)]
    pub size: u64,

    /// Last modification time as RFC 3339 (e.g. `2026-08-01T10:20:30.456Z`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub modified: Option<String>,

    /// MIME type when the application could determine one.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub mime: Option<String>,

    /// Opaque validator the peer can send back to skip a repeated download
    /// (used as the HTTP `ETag` of a download).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub etag: Option<String>,

    /// Whether the entry can be modified by the peer.
    #[serde(default)]
    pub read_only: bool,
}

/// What the server offers: the shared roots and the limits it enforces.
#[derive(Clone, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsInfoResponse {
    /// Version of the fs API, see [`FS_API_VERSION`].
    pub api_version: u32,

    /// Whether the peer may mutate anything at all (create, move, delete).
    pub writable: bool,

    /// The roots the local user shares with this peer.
    #[serde(default)]
    pub roots: Vec<FsRoot>,

    /// Largest file the peer may upload, when the device enforces a limit.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub max_upload_size: Option<u64>,

    /// Endpoints the server understands, e.g. `["list", "stat", "download",
    /// "upload", "op"]`, so a client can hide what is not served.
    #[serde(default)]
    pub features: Vec<String>,
}

/// Sort order requested for a directory listing.
#[derive(Clone, Copy, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum FsSort {
    #[default]
    Name,
    Modified,
    Size,
    Kind,
}

/// `POST /api/localsend/v3/fs/list`
#[derive(Clone, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsListRequest {
    /// The shared root to list.
    pub root: String,

    /// The `/`-separated path of the directory to list, relative to the root.
    /// Empty lists the root itself.
    #[serde(default)]
    pub path: String,

    /// Entries to skip, for paging through huge directories.
    #[serde(default)]
    pub offset: u32,

    /// Maximum number of entries to return, capped to [`FS_LIST_MAX_LIMIT`].
    #[serde(default)]
    pub limit: u32,

    #[serde(default)]
    pub sort: FsSort,

    /// Whether directories come first.
    #[serde(default = "default_true")]
    pub directories_first: bool,

    /// Whether to include entries the peer may not read (hidden files,
    /// entries outside the shared subtree). `false` filters them out.
    #[serde(default)]
    pub include_hidden: bool,
}

fn default_true() -> bool {
    true
}

impl FsListRequest {
    /// The effective limit, clamped to what a single response may contain.
    pub fn effective_limit(&self) -> u32 {
        match self.limit {
            0 => FS_LIST_DEFAULT_LIMIT,
            limit => limit.min(FS_LIST_MAX_LIMIT),
        }
    }
}

/// Response of `POST /api/localsend/v3/fs/list`.
#[derive(Clone, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsListResponse {
    #[serde(default)]
    pub entries: Vec<FsEntry>,

    /// Offset to pass to the next request, `None` when the listing is complete.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub next_offset: Option<u32>,

    /// Total number of entries in the directory, when known without a full scan.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub total: Option<u32>,
}

/// `POST /api/localsend/v3/fs/stat`
#[derive(Clone, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsStatRequest {
    pub root: String,

    #[serde(default)]
    pub path: String,
}

/// Response of `POST /api/localsend/v3/fs/stat`.
#[derive(Clone, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsStatResponse {
    pub entry: FsEntry,
}

/// `POST /api/localsend/v3/fs/prepare-download`
#[derive(Clone, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsDownloadRequest {
    pub root: String,
    pub path: String,
}

/// Response of `POST /api/localsend/v3/fs/prepare-download`.
///
/// The returned token authorizes exactly one `GET /api/localsend/v3/fs/download`
/// request of the same peer, and expires quickly.
#[derive(Clone, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsDownloadTicket {
    pub session_id: String,
    pub file_id: String,
    pub token: String,

    /// Metadata of the file that will be served.
    pub entry: FsEntry,

    /// `Content-Type` the download will use.
    pub mime: String,

    /// Lifetime of the token in seconds.
    pub expires_in: u32,
}

/// `POST /api/localsend/v3/fs/prepare-upload`
#[derive(Clone, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsUploadRequest {
    pub root: String,

    /// `/`-separated target directory relative to the root. Empty uploads
    /// into the root itself.
    #[serde(default)]
    pub path: String,

    /// File name the content is stored under.
    pub file_name: String,

    /// Exact number of bytes the body will carry.
    pub size: u64,

    /// Whether an existing file may be replaced.
    #[serde(default)]
    pub overwrite: bool,

    /// Optional SHA-256 (lowercase or uppercase hex) of the content, verified
    /// after receiving.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub sha256: Option<String>,
}

/// Response of `POST /api/localsend/v3/fs/prepare-upload`.
#[derive(Clone, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsUploadTicket {
    pub session_id: String,
    pub file_id: String,
    pub token: String,

    /// The entry that will exist after the upload finished.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub entry: Option<FsEntry>,

    pub expires_in: u32,
}

/// A mutating operation on the shared file system.
///
/// `POST /api/localsend/v3/fs/op`, tagged by an `op` field.
#[derive(Clone, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(tag = "op", rename_all = "camelCase")]
pub enum FsOpRequest {
    /// Creates a single directory.
    Mkdir { root: String, path: String },

    /// Removes a file, or a directory when `recursive` is set.
    Remove {
        root: String,
        path: String,
        #[serde(default)]
        recursive: bool,
    },

    /// Renames or moves an entry inside the same root.
    Move {
        root: String,
        from: String,
        to: String,
        #[serde(default)]
        overwrite: bool,
    },

    /// Copies an entry inside the same root.
    Copy {
        root: String,
        from: String,
        to: String,
        #[serde(default)]
        overwrite: bool,
    },
}

impl FsOpRequest {
    /// Whether the operation modifies the file system.
    pub fn is_write(&self) -> bool {
        true
    }

    /// The root the operation targets.
    pub fn root(&self) -> &str {
        match self {
            FsOpRequest::Mkdir { root, .. }
            | FsOpRequest::Remove { root, .. }
            | FsOpRequest::Move { root, .. }
            | FsOpRequest::Copy { root, .. } => root,
        }
    }
}

/// A request the server forwards to the application.
///
/// The application resolves it against the shared roots, performs the
/// platform specific work (SAF on Android, `std::fs` elsewhere) and answers on
/// the event's response channel.
#[derive(Clone, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(tag = "type", rename_all = "camelCase")]
pub enum FsRequestPayload {
    /// The peer asks what is shared (`GET .../fs/info`).
    Info,

    List { request: FsListRequest },

    Stat { request: FsStatRequest },

    /// The peer starts reading a file (`GET .../fs/download`): the application
    /// answers where the content is read from.
    Read { request: FsDownloadRequest },

    /// The peer announces an upload (`POST .../fs/prepare-upload`): the
    /// application only validates it and answers [`FsResponse::Done`].
    UploadPlan { request: FsUploadRequest },

    /// The body of a validated upload arrives (`POST .../fs/upload`): the
    /// application answers where it is written to.
    UploadWrite { request: FsUploadRequest },

    Op { request: FsOpRequest },
}

impl FsRequestPayload {
    /// A short description for logs and the authorization prompt.
    pub fn describe(&self) -> String {
        match self {
            FsRequestPayload::Info => "info".to_string(),
            FsRequestPayload::List { request } => {
                format!("list {}:{}", request.root, request.path)
            }
            FsRequestPayload::Stat { request } => {
                format!("stat {}:{}", request.root, request.path)
            }
            FsRequestPayload::Read { request } => {
                format!("read {}:{}", request.root, request.path)
            }
            FsRequestPayload::UploadPlan { request } => format!(
                "upload-plan {}:{}/{}",
                request.root, request.path, request.file_name
            ),
            FsRequestPayload::UploadWrite { request } => format!(
                "upload {}:{}/{}",
                request.root, request.path, request.file_name
            ),
            FsRequestPayload::Op { request } => match request {
                FsOpRequest::Mkdir { root, path } => format!("mkdir {root}:{path}"),
                FsOpRequest::Remove { root, path, .. } => format!("remove {root}:{path}"),
                FsOpRequest::Move { root, from, to, .. } => format!("move {root}:{from}->{to}"),
                FsOpRequest::Copy { root, from, to, .. } => format!("copy {root}:{from}->{to}"),
            },
        }
    }
}

/// The application's answer to a [`FsRequestPayload`].
#[derive(Clone, Debug)]
pub enum FsResponse {
    /// Answer to [`FsRequestPayload::Info`].
    Info { info: FsInfoResponse },

    /// Answer to [`FsRequestPayload::List`].
    List { list: FsListResponse },

    /// Answer to [`FsRequestPayload::Stat`].
    Stat { stat: FsStatResponse },

    /// Answer to [`FsRequestPayload::Read`]: where the content is read from.
    /// The server streams it to the peer.
    Download { source: FsContentSource },

    /// Answer to [`FsRequestPayload::UploadWrite`]: where the body is written
    /// to.
    UploadTarget { target: FsUploadTarget },

    /// The operation succeeded, nothing else to return.
    Done,

    /// The operation failed; `status` becomes the HTTP status code.
    Error { error: FsError },

    /// The application does not allow this peer (not a favorite, feature
    /// disabled, root not shared with it).
    Denied,
}

impl FsResponse {
    /// A `403` that keeps the reason for the peer.
    pub fn forbidden(message: impl Into<String>) -> Self {
        FsResponse::Error {
            error: FsError {
                status: 403,
                message: message.into(),
            },
        }
    }

    /// A `400` with the given reason.
    pub fn bad_request(message: impl Into<String>) -> Self {
        FsResponse::Error {
            error: FsError {
                status: 400,
                message: message.into(),
            },
        }
    }

    /// A `500` with the given reason.
    pub fn internal(message: impl Into<String>) -> Self {
        FsResponse::Error {
            error: FsError {
                status: 500,
                message: message.into(),
            },
        }
    }
}

/// An error the application reports back to the peer.
#[derive(Clone, Debug, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsError {
    /// HTTP status code that is sent to the peer.
    pub status: u16,

    /// Human readable reason, sent to the peer in the error body.
    pub message: String,
}

/// Where the content of a file that is being downloaded lives.
#[derive(Clone, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsContentSource {
    /// Absolute path of a regular file. Used on every platform except Android.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub path: Option<String>,

    /// Raw file descriptor of an already opened file (Android only, where a
    /// document may have no usable path). Ownership passes to the server,
    /// which closes it after streaming.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub file_descriptor: Option<i32>,

    /// The exact number of bytes the source will yield.
    pub size: u64,

    #[serde(default)]
    pub entry: FsEntry,

    /// `Content-Type` to advertise.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub mime: Option<String>,

    /// Validator for conditional requests.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub etag: Option<String>,
}

/// Where the body of an upload is written to.
#[derive(Clone, Debug, Default, Deserialize, Eq, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FsUploadTarget {
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub path: Option<String>,

    /// Android only, mirroring [`FsContentSource::file_descriptor`].
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub file_descriptor: Option<i32>,

    /// Metadata of the file that is being written, echoed to the peer.
    #[serde(default)]
    pub entry: FsEntry,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn list_limit_is_clamped() {
        let mut request = FsListRequest::default();
        assert_eq!(request.effective_limit(), FS_LIST_DEFAULT_LIMIT);

        request.limit = 5;
        assert_eq!(request.effective_limit(), 5);

        request.limit = FS_LIST_MAX_LIMIT + 1;
        assert_eq!(request.effective_limit(), FS_LIST_MAX_LIMIT);
    }

    #[test]
    fn list_request_defaults() {
        let request: FsListRequest =
            serde_json::from_str(r#"{"root":"downloads"}"#).unwrap();
        assert_eq!(request.path, "");
        assert_eq!(request.offset, 0);
        assert_eq!(request.sort, FsSort::Name);
        assert!(request.directories_first);
        assert!(!request.include_hidden);
    }

    #[test]
    fn op_request_is_tagged() {
        let request: FsOpRequest =
            serde_json::from_str(r#"{"op":"mkdir","root":"r","path":"a/b"}"#).unwrap();
        assert_eq!(
            request,
            FsOpRequest::Mkdir {
                root: "r".to_string(),
                path: "a/b".to_string(),
            }
        );
        assert_eq!(request.root(), "r");
        assert!(request.is_write());
    }

    #[test]
    fn op_request_defaults_to_not_recursive() {
        let request: FsOpRequest =
            serde_json::from_str(r#"{"op":"remove","root":"r","path":"a"}"#).unwrap();
        assert_eq!(
            request,
            FsOpRequest::Remove {
                root: "r".to_string(),
                path: "a".to_string(),
                recursive: false,
            }
        );
    }

    #[test]
    fn entry_serializes_camel_case() {
        let entry = FsEntry {
            name: "photo.jpg".to_string(),
            path: "Pictures/photo.jpg".to_string(),
            kind: FsEntryKind::File,
            size: 42,
            modified: None,
            mime: Some("image/jpeg".to_string()),
            etag: None,
            read_only: false,
        };
        let json = serde_json::to_string(&entry).unwrap();
        assert!(json.contains("\"name\":\"photo.jpg\""), "{json}");
        assert!(json.contains("\"kind\":\"file\""), "{json}");
        assert!(!json.contains("etag"), "{json}");
    }

    #[test]
    fn payload_is_tagged() {
        let payload: FsRequestPayload =
            serde_json::from_str(r#"{"type":"info"}"#).unwrap();
        assert_eq!(payload, FsRequestPayload::Info);
        assert_eq!(payload.describe(), "info");
    }

    #[test]
    fn download_source_round_trips() {
        let source = FsContentSource {
            path: Some("/tmp/a.txt".to_string()),
            file_descriptor: None,
            size: 3,
            entry: FsEntry::default(),
            mime: Some("text/plain".to_string()),
            etag: Some("abc".to_string()),
        };
        let json = serde_json::to_string(&source).unwrap();
        let decoded: FsContentSource = serde_json::from_str(&json).unwrap();
        assert_eq!(decoded, source);
    }
}
