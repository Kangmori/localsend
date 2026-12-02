# LocalSend 远程文件浏览 API（`/api/localsend/v3/fs/*`）

> 本文件描述的是**本仓库分支新增的私有扩展**，不属于 LocalSend 官方协议 v2.2。
> 实现：`packages/core/src/http/dto_fs.rs`（DTO）、`packages/core/src/http/server/fs.rs`（服务端）、
> `packages/core/src/http/client/fs.rs`（客户端）。

## 0. 通用约定

| 项目 | 值 |
| --- | --- |
| 基础路径 | `/api/localsend/v3/fs` |
| 传输 | 与 LocalSend 一致：HTTPS + 双向证书（mTLS），HTTP/1.1 |
| 身份 | 客户端证书 DER 的 SHA-256 指纹（大写 hex），服务端在握手期验证 |
| 编码 | JSON，字段 `camelCase`；下载/上传的 body 是二进制 |
| 路径表示 | `root`（共享根 id）+ `path`（相对路径，`/` 分隔，空串表示根本身） |
| 时间 | RFC 3339，例：`2026-11-30T14:02:11.123Z` |
| 能力版本 | `FsInfoResponse.apiVersion`（当前 `1`） |

**强制要求**：所有 fs 端点都要求客户端证书。没有证书（例如开着「网页分享」时连进来的浏览器）
一律 `403`，错误消息：`The file browser requires an encrypted connection with a client certificate`。

**未开启**：应用没有开启文件浏览时，所有 fs 路由返回 `404`（与不存在等同，避免暴露特性）。

---

## 1. `GET /api/localsend/v3/fs/info`

能力探测 + 共享根列表。**客户端应先用它判断对端是否支持**。

响应 `200`：

```json
{
  "apiVersion": 1,
  "writable": false,
  "roots": [
    { "id": "r-7f3a91", "label": "下载", "kind": "local", "readOnly": true },
    { "id": "r-2b8c04", "label": "照片", "kind": "androidSaf", "readOnly": false }
  ],
  "maxUploadSize": 2147483648,
  "features": ["info", "list", "stat", "download"]
}
```

| 字段 | 说明 |
| --- | --- |
| `apiVersion` | fs API 版本，服务端覆盖写入，客户端据此选择可用的端点 |
| `writable` | 是否允许任何写操作（应用设置 **且** 服务端配置都为真） |
| `roots[].id` | 稳定标识，**不是路径**；对端只能用它在 roots 里引用目录 |
| `roots[].kind` | `local`（本机文件系统）/ `androidSaf`（SAF 目录树）/ `virtual` |
| `roots[].readOnly` | 该根是否只读 |
| `maxUploadSize` | 单文件上传上限（字节），`null` 表示未限制 |
| `features` | 服务端实际支持的端点，`writable=false` 时不含 `upload`/`op` |

错误：`403`（无证书）、`404`（未开启）、`429`（限流）。

---

## 2. `POST /api/localsend/v3/fs/list`

请求：

```json
{
  "root": "r-7f3a91",
  "path": "DCIM/Camera",
  "offset": 0,
  "limit": 500,
  "sort": "name",
  "directoriesFirst": true,
  "includeHidden": false
}
```

| 字段 | 默认 | 说明 |
| --- | --- | --- |
| `root` | 必填 | 共享根 id |
| `path` | `""` | 相对路径；`""` 表示根 |
| `offset` | `0` | 分页偏移 |
| `limit` | `500` | 每页条数，服务端限制 ≤ `2000` |
| `sort` | `name` | `name` / `modified` / `size` / `kind` |
| `directoriesFirst` | `true` | 目录是否排在前面 |
| `includeHidden` | `false` | 是否包含隐藏项（`.` 前缀 / `FILE_ATTRIBUTE_HIDDEN` / SAF 无此概念时按名字） |

响应 `200`：

```json
{
  "entries": [
    { "name": "Camera", "path": "DCIM/Camera", "kind": "directory", "size": 0, "readOnly": false },
    {
      "name": "IMG_20261130.jpg",
      "path": "DCIM/Camera/IMG_20261130.jpg",
      "kind": "file",
      "size": 3145728,
      "modified": "2026-11-30T14:02:11.123Z",
      "mime": "image/jpeg",
      "etag": "\"3f2b1c-3:2026-11-30T14:02:11Z\"",
      "readOnly": false
    }
  ],
  "nextOffset": 500,
  "total": 1284
}
```

- `nextOffset` 为 `null` 表示已到末尾；`total` 未知时可省略。
- `kind`：`file` / `directory` / `symlink` / `other`。

错误：`400`（路径非法）、`403`（不共享该根 / 不授权该设备）、`404`、`429`。

---

## 3. `POST /api/localsend/v3/fs/stat`

请求：`{ "root": "r-7f3a91", "path": "DCIM/Camera/IMG_20261130.jpg" }`

响应 `200`：`{ "entry": { ...同 list 的条目... } }`

错误：`400`、`403`、`404`（文件不存在时应用侧返回 `404`）。

---

## 4. `POST /api/localsend/v3/fs/prepare-download`

取下载令牌（**一次性**），同时拿到准确的 `size`/`mime`/`etag`。

请求：`{ "root": "r-7f3a91", "path": "DCIM/Camera/IMG_20261130.jpg" }`

响应 `200`：

```json
{
  "sessionId": "0b1f...",
  "fileId": "9a2c...",
  "token": "6f0d...",
  "entry": { "name": "IMG_20261130.jpg", "path": "DCIM/Camera/IMG_20261130.jpg", "kind": "file", "size": 3145728, "mime": "image/jpeg", "etag": "\"3f2b1c-3:...\"", "readOnly": false },
  "mime": "image/jpeg",
  "expiresIn": 60
}
```

- 令牌绑定请求方的 `ip` + 证书指纹，只能用于**一次** `GET /fs/download`，`expiresIn` 秒后失效。
- 目录不能下载 → `400 Not a file`。

---

## 5. `GET /api/localsend/v3/fs/download?sessionId=&fileId=&token=`

流式下载。支持：

| 请求头 | 行为 |
| --- | --- |
| `Range: bytes=0-1023` | `206 Partial Content` + `Content-Range` |
| `Range: bytes=1024-` | 从偏移到末尾 |
| `Range: bytes=-4096` | 末尾 4096 字节 |
| 多段 Range / 非法头 | 忽略，返回整个文件 `200` |
| 无法满足（起点 ≥ size） | `416` + `Content-Range: bytes */<size>` |
| `If-None-Match: <etag>` | 未变更时 `304`，无 body |

响应头：`Content-Type`（应用的 mime，缺省 `application/octet-stream`）、`Content-Length`、
`Accept-Ranges: bytes`、`Content-Disposition: attachment; filename="..."`（已做头注入清洗）、`ETag`（若有）。

错误：`400`（缺参）、`403`（令牌无效/过期/不属于本设备）、`416`。

---

## 6. `POST /api/localsend/v3/fs/prepare-upload`

上传前校验（**不传 body**）。需要服务端 `writable=true` 且该根可写。

请求：

```json
{
  "root": "r-2b8c04",
  "path": "Documents/Project",
  "fileName": "report.pdf",
  "size": 1048576,
  "overwrite": false,
  "sha256": "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08"
}
```

| 字段 | 说明 |
| --- | --- |
| `fileName` | 单段文件名（不能含 `/`、`\`），服务端会做 NFC 归一化与保留名校验 |
| `size` | 必须与 body 实际字节数一致，否则传输失败 |
| `overwrite` | 目标存在且为 `false` 时应返回 `409`（由应用决定） |
| `sha256` | 可选，服务端边收边算并在结束时比对，不一致 → `422` |

响应 `200`：`{ "sessionId": "...", "fileId": "...", "token": "...", "entry": {...}, "expiresIn": 60 }`

错误：`400`、`403`（只读）、`409`（同名冲突）、`413`（超过 `maxUploadSize`）。

---

## 7. `POST /api/localsend/v3/fs/upload?sessionId=&fileId=&token=`

Body 为原始字节流（`Content-Length` 必须等于 `prepare-upload` 的 `size`）。
服务端写盘 + 校验长度 + 可选校验和，成功返回 `200`（空 body）。

错误：`400`、`403`（令牌无效）、`422`（校验和不匹配）、`500`（写盘失败）。

---

## 8. `POST /api/localsend/v3/fs/op`

以 `op` 字段区分操作（serde 内部标签）：

```json
{ "op": "mkdir",  "root": "r-2b8c04", "path": "Documents/新目录" }
{ "op": "remove", "root": "r-2b8c04", "path": "Documents/旧.txt", "recursive": false }
{ "op": "move",   "root": "r-2b8c04", "from": "a.txt", "to": "b.txt", "overwrite": false }
{ "op": "copy",   "root": "r-2b8c04", "from": "a.txt", "to": "backup/a.txt", "overwrite": true }
```

| op | 语义 | 约束 |
| --- | --- | --- |
| `mkdir` | 建一层目录 | 父目录必须存在 |
| `remove` | 删文件；`recursive=true` 才能删目录 | **根目录本身不可删** |
| `move` | 同一 root 内改名/移动 | `from`/`to` 都不能是根本身 |
| `copy` | 同一 root 内复制 | `from` 不能是根本身 |

成功：`204 No Content`。错误：`400`、`403`（只读 / 越权）、`404`、`409`（目标已存在）。

---

## 9. 错误响应格式

与服务端其余端点一致（`ErrorResponse`）：

```json
{ "message": "Invalid path" }
```

| 状态码 | 触发条件 |
| --- | --- |
| `400` | JSON 非法、`root` 非法、路径非法（绝对路径/`..`/盘符/保留名/控制字符）、下载目标是目录 |
| `403` | 无客户端证书、应用拒绝该设备、令牌无效或过期、只读设备收到写请求 |
| `404` | 文件浏览未开启、条目不存在 |
| `409` | 同名冲突（应用决定） |
| `413` | JSON body > 64 KiB，或上传超过 `maxUploadSize` |
| `416` | Range 无法满足 |
| `422` | SHA-256 不匹配 |
| `429` | 超过每指纹 120 req / 10 s |
| `500` | 应用未提供合法的内容源/写入目标 |
| `504` | 应用 30 s 内未应答（对端卡住/用户未确认） |

---

## 10. 客户端示例（curl，仅本机调试）

```bash
# 前提：双向证书；LocalSend 的证书在应用数据目录里，调试时可用自签证书对
curl -s --cert client.pem --key client.key --cacert server.pem \
     https://192.168.1.20:53317/api/localsend/v3/fs/info | jq

curl -s --cert client.pem --key client.key --cacert server.pem \
     -H 'Content-Type: application/json' \
     -d '{"root":"r-7f3a91","path":"","limit":200}' \
     https://192.168.1.20:53317/api/localsend/v3/fs/list | jq

# 下载（先取令牌，再用令牌拉一次）
TICKET=$(curl -s --cert client.pem --key client.key --cacert server.pem \
     -H 'Content-Type: application/json' \
     -d '{"root":"r-7f3a91","path":"DCIM/Camera/IMG_20261130.jpg"}' \
     https://192.168.1.20:53317/api/localsend/v3/fs/prepare-download)
SID=$(echo "$TICKET" | jq -r .sessionId); FID=$(echo "$TICKET" | jq -r .fileId); TOK=$(echo "$TICKET" | jq -r .token)
curl -s --cert client.pem --key client.key --cacert server.pem \
     -H 'Range: bytes=0-65535' -o head.bin \
     "https://192.168.1.20:53317/api/localsend/v3/fs/download?sessionId=$SID&fileId=$FID&token=$TOK"
```

---

## 11. 与服务端事件（应用侧）的对应关系

| 端点 | `FsRequestPayload` | 应用应答 | 说明 |
| --- | --- | --- | --- |
| `fs/info` | `Info` | `FsResponse::Info { info }` | 应用只需填 `roots`（以及可选的 `writable`/`maxUploadSize`） |
| `fs/list` | `List { request }` | `FsResponse::List { list }` | 应用做实际枚举与分页 |
| `fs/stat` | `Stat { request }` | `FsResponse::Stat { stat }` | 同样用于 `prepare-download` 的元数据 |
| `fs/download` | `Read { request }` | `FsResponse::Download { source }` | `source.path`（桌面）或 `source.file_descriptor`（Android） |
| `fs/prepare-upload` | `UploadPlan { request }` | `FsResponse::Done` 或错误 | 只校验，不打开文件 |
| `fs/upload` | `UploadWrite { request }` | `FsResponse::UploadTarget { target }` | 服务器据此写盘 |
| `fs/op` | `Op { request }` | `FsResponse::Done` | 应用执行并返回 |

除 `Info` 外，任何端点都可以用 `FsResponse::Denied`（→ `403`）或
`FsResponse::Error { error: FsError { status, message } }`（→ 指定状态码）拒绝。
