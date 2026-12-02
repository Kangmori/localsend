# 开发与上游同步指南（Fork: 局域网远程文件浏览）

> 面向两类读者：
> 1. **上游发布新版本后要重新跟进的开发者**（人工或 AI）；
> 2. **上下文耗尽后接手的另一个 AI 会话**（本文件可独立读懂，不依赖聊天记录）。
>
> 相关文档：[README.md](README.md)（可行性/架构总述）、[api.md](api.md)（协议）、
> [dart-integration.md](dart-integration.md)（最初的接线说明，已被实际代码取代）、
> `CHANGES.patch`（本 fork 相对 `44f48f1` 的源码补丁）。

---

## 1. 这个 fork 做了什么（功能级）

在 LocalSend 原有「点对点传文件」之外，新增一套 **可选的局域网网盘**：

| 能力 | 说明 |
| --- | --- |
| 共享目录 | 共享方在「设置 → 网络 → 文件共享」里选目录；Windows / Android（需「所有文件访问权限」）都支持 |
| 只读浏览 | 浏览方在「设备详情 → 浏览文件」里列出目录、看大小/MIME |
| 下载 | 单文件、**整个文件夹（递归）**、**多选批量** |
| 上传 | **多选文件**、**整个文件夹（递归）**、单文件 |
| 管理 | 新建文件夹（含在子目录里新建）、重命名、删除（可批量，目录递归） |
| 权限 | 只有**双方互相收藏**（证书指纹匹配）时可用；默认只读，写入需共享方显式开启 |
| 协议 | `/api/localsend/v3/fs/*` 私有扩展，8 个端点；老客户端零影响（能力探测失败即不显示入口） |
| 顺带修复 | ①「设置 → 接收 → 保存目录」选中后不生效的交互坑；②接收目录不可用时不再让传输失败 |

---

## 2. 变更文件清单

### 2.1 新增源码（照抄即可）

| 文件 | 作用 |
| --- | --- |
| `packages/core/src/http/dto_fs.rs` | fs API 的全部 DTO（`FsRoot`/`FsEntry`/`FsListRequest`/`FsDownloadTicket`/`FsUploadTicket`/`FsOpRequest`/`FsRequestPayload`/`FsResponse`/`FsContentSource`/`FsUploadTarget`）+ 单测 |
| `packages/core/src/http/server/fs.rs` | 8 个端点、`FsState`（限流/并发/票据）、`validate_rel_path`/`validate_file_name`、`parse_range`/`stream_file`（206）+ 单测 |
| `packages/core/src/http/client/fs.rs` | `LsFsClient`：info/list/stat/prepare_download/download/download_to_writer/prepare_upload/upload/op |
| `packages/core/tests/fs_server.rs` | 端到端集成测试 4 例（读含 Range、写、只读拒绝、穿越/匿名） |
| `packages/localsend_isolates/rust/src/api/fs.rs` | FRB 门面：`create_fs_client`、`RsFsClient`、`RsFsDownloadEvent`/`RsFsUploadEvent`、`FileBrowserParams`、全部 DTO 的 `#[frb(mirror)]` |
| `app/lib/model/persistence/fs_share_config.dart` | 共享配置模型（enabled/writable/roots）+ JSON 编解码 + v1 旧配置迁移 |
| `app/lib/provider/fs_share_provider.dart` | 共享配置的 Refena `NotifierProvider` |
| `app/lib/provider/network/server/controller/fs_controller.dart` | 服务端：判权 + 枚举/读取/写入/目录操作 + 越界拦截 |
| `app/lib/provider/network/remote_fs_provider.dart` | 客户端：浏览状态 + 单/多/递归下载 + 多/递归上传 + 改名/删除/新建 |
| `app/lib/pages/remote_files_page.dart` | 浏览页：目录导航、多选、上传/下载/改名/删除、返回上级 |
| `app/lib/pages/fs_share_page.dart` | 共享设置页：开关/允许写入/共享目录/Android 权限 |
| `app/test/unit/fs_share_config_test.dart` | 配置迁移单测 4 例 |

### 2.2 修改源码（逐处锚点）

> 行号会随上游漂移，**用下面的“锚点字符串”定位**，不要依赖行号。

#### Rust core

| 文件 | 改动 | 锚点（改前） |
| --- | --- | --- |
| `packages/core/src/http/mod.rs` | 加 `pub mod dto_fs;` | `pub mod dto_v2;` |
| `packages/core/src/http/client/mod.rs` | 加 `pub mod fs;` 与 `pub use fs::LsFsClient;` | `pub use v2::LsHttpClientV2;` |
| `packages/core/src/http/server/mod.rs` | ① `pub mod fs;` + `pub use fs::FileBrowserConfig;` ② `AppState` 增加 `pub(crate) fs: Arc<std::sync::RwLock<Option<Arc<fs::FsState>>>>` ③ `AppState::new` 增加同名参数 ④ `ServerHandle` 增加 `fs` 字段 + `set_file_browser()` ⑤ `start_with_port` 创建 `fs` 槽并传给 `AppState::new`/`ServerHandle` ⑥ `handle_request_inner` 加 8 条路由 | `pub use peer_ip::PeerIp;`、`v2: Option<Arc<V2State>>,`、`pub fn set_file_browser` 应紧随 `cancel_v2_session`、路由加在 `(&Method::POST, "/api/localsend/v3/register")` 之后 |
| `packages/core/src/http/server/v2.rs` | `ServerEventV2` 增加 `FsRequest { request_id, ip, sender_fingerprint, request, response_tx }` | 放在 `ListenerFailed` 之前 |
| `packages/core/tests/v2_server.rs` | 事件 `match` 补 `ServerEventV2::FsRequest { response_tx, .. } => drop(response_tx),` | `ServerEventV2::ListenerFailed { .. } => {}` |

#### FRB 层

| 文件 | 改动 |
| --- | --- |
| `packages/localsend_isolates/rust/src/api/mod.rs` | 加 `pub mod fs;` |
| `packages/localsend_isolates/rust/src/api/server.rs` | ① 导入 `crate::api::fs::FileBrowserParams` 与 `localsend::http::dto_fs::{FsRequestPayload, FsResponse}` ② `RsServerEvent` 加 `FsRequest` ③ `RsHttpServer` 加 `pending_fs: Mutex<HashMap<String, oneshot::Sender<FsResponse>>>` ④ `start_server(..., file_browser: Option<FileBrowserParams>)` 并在存好 `instance` 后调用 `handle.set_file_browser(...)` ⑤ 构造 `RsHttpServer` 时初始化 `pending_fs` ⑥ `handle_server_event` 加 `FsRequest` 分支 ⑦ 新增 `respond_fs()` 与 `set_file_browser()` 方法 |

#### Dart（isolate 层）

| 文件 | 改动 |
| --- | --- |
| `packages/localsend_isolates/lib/src/task/server/http_server.dart` | `start(...)` 加 `FileBrowserParams? fileBrowser` 并透传给 `startServer`；新增 `respondFs()`、`setFileBrowser()` |
| `packages/localsend_isolates/lib/src/isolate/child/server_isolate.dart` | ① 导入 `rust/api/fs.dart` ② `HttpServerStartTask` 加 `fileBrowser` ③ 新增 `HttpServerFsRespondTask`、`HttpServerFsRequestEvent` ④ `start` 调用透传 ⑤ 事件 `switch` 加 `RsServerEvent_FsRequest` ⑥ 任务 `switch` 加 `HttpServerFsRespondTask` |
| `packages/localsend_isolates/lib/src/isolate/parent/actions.dart` | `IsolateHttpServerStartAction` 加 `fileBrowser`；新增 `IsolateHttpServerFsRespondAction` |
| `packages/localsend_isolates/lib/isolate.dart` | `show` 列表加 `HttpServerFsRequestEvent`、`HttpServerFsRespondTask` |

#### Dart（app 层）

| 文件 | 改动 |
| --- | --- |
| `app/lib/provider/http_provider.dart` | `HttpClientCollection` 加 `RsFsClient fsClientTo(String fingerprint)`（`timeoutMs: 15000`） |
| `app/lib/provider/persistence_provider.dart` | 加键 `const _fsShare = 'ls_fs_share';` 与 `getFsShareRaw()`/`setFsShareRaw()` |
| `app/lib/provider/network/server/server_provider.dart` | ① 导入 `fs_share_provider`/`fs_controller`/`rust/api/fs.dart` ② `late final _fsController = FsController(ref);` ③ `_fileBrowserParams()`（`enabled && roots.isNotEmpty` 时返回 `FileBrowserParams(writable: share.writable, ticketTtlSeconds: 60)`）④ `IsolateHttpServerStartAction(..., fileBrowser: _fileBrowserParams())` ⑤ `_handleEvent` 加 `case HttpServerFsRequestEvent(): _fsController.onFsRequest(event);` |
| `app/lib/provider/network/server/controller/receive_controller.dart` | `onPrepareUpload` 里 `settings.destination ?? await getDefaultDestinationDirectory()` → `await _resolveDestinationDirectory(settings.destination)`；新增该方法（不存在则创建，失败回退默认目录并记日志） |
| `app/lib/pages/device_details_page.dart` | 按钮行 `Row` → `Wrap`，收藏设备时多一个「浏览文件」按钮（`RemoteFilesPage`） |
| `app/lib/pages/tabs/settings_tab.dart` | ① 导入 `fs_share_provider`/`fs_share_page`/`snackbar`/`dart:io` ② 网络区加「文件共享」入口 ③ 「保存目录」条目重构（点击总是开选择器、✕ 恢复默认、校验可写、SnackBar 确认）+ 私有函数 `_pickReceiveDestination` |
| `app/lib/util/native/channel/android_channel.dart` | 新增 `hasAllFilesAccessAndroid()`、`requestAllFilesAccessAndroid()`、`externalStorageRootAndroid()` |
| `app/android/app/src/main/AndroidManifest.xml` | 加 `<uses-permission android:name="android.permission.MANAGE_EXTERNAL_STORAGE" tools:ignore="ScopedStorage" />` |
| `app/android/app/src/main/kotlin/org/localsend/localsend_app/MainActivity.kt` | 通道加 `hasAllFilesAccess` / `requestAllFilesAccess` / `externalStorageRoot` 三个方法 + `hasAllFilesAccess()`/`requestAllFilesAccess()` 辅助函数 |

### 2.3 生成代码（不要手改，跑工具）

| 路径 | 生成方式 |
| --- | --- |
| `packages/localsend_isolates/lib/rust/**`（含 `api/fs.dart`、`api/fs.freezed.dart`、`frb_generated*.dart`） | `cd packages/localsend_isolates && flutter_rust_bridge_codegen generate`，然后 `fvm dart format lib`（150 列） |
| `packages/localsend_isolates/rust/src/frb_generated.rs` | 同一次 codegen |

---

## 3. 上游发布新版本后怎么跟

```powershell
# 在仓库根目录执行
git remote add upstream https://github.com/localsend/localsend.git   # 只需一次
git fetch upstream --tags
git switch -c sync/upstream-<版本> upstream/main

# 方式 A：打补丁（推荐，冲突点集中）
git apply --3way docs/remote-file-browser/CHANGES.patch

# 方式 B：按第 2 节清单手工重放（补丁因上游改动冲突较多时）
```

冲突热点（按历史经验排序）：

1. `packages/core/src/http/server/mod.rs` 的 `AppState`/`ServerHandle`/路由表 —— 上游经常动这里；
2. `packages/localsend_isolates/rust/src/api/server.rs` —— 上游加事件时也改同一批 `match` 分支；
3. `server_isolate.dart` 的两个 `switch` —— 上游加事件会导致**穷尽匹配编译失败**，这正好是“没漏改”的保险；
4. `settings_tab.dart` —— 上游 UI 改动频繁，只需保留「文件共享」入口与「保存目录」重构。

跟完之后必须做的四件事（顺序不能乱）：

```powershell
# 1) Rust 侧编译
cd packages/core;  cargo check --features full
cargo test --features full --test fs_server
cargo test --features full --lib http::server::fs

# 2) 重新生成桥接（改了 rust/src/api/*.rs 就必须跑）
cd ..\localsend_isolates
flutter_rust_bridge_codegen generate
fvm dart format lib
cd rust; cargo check

# 3) 静态检查
cd app
fvm flutter analyze
fvm flutter test test/unit/fs_share_config_test.dart

# 4) 打包（Windows 需 /utf-8 规避插件源码 C4819；DPAPI/NDK 见下）
$env:CL='/utf-8'
fvm flutter build windows --release
fvm flutter build apk --release --target-platform android-arm64
```
> Windows 首次构建前要生成 `app/windows/localsend_msix_helper.msix`，命令见仓库根 `README.md` 的「构建」。
```

---

## 4. 不可破坏的不变量

改这个功能时，下面几条是设计的一部分，别顺手简化：

1. **身份只认证书指纹**：服务端用 `RequestClientInfo::sender_fingerprint()`（mTLS 客户端证书的 SHA-256），
   **永不**使用请求体里自称的 `info.fingerprint`；无证书（浏览器）一律 403。
2. **对端只见 `rootId`**：协议里不出现绝对路径；`validate_rel_path` 拒绝 `..`/盘符/保留设备名/控制字符/尾随点空格。
3. **令牌一次性**：`prepare-download`/`prepare-upload` 发出的令牌绑 `ip + fingerprint`、默认 60 s、常量时间比较；
   下载/上传各用一次就失效。
4. **默认只读**：`FileBrowserConfig::default()` 的 `writable` 是 `false`；应用侧还要 `settings.writable` 为真。
5. **事件只走 `ServerEventV2`**：新增 server→app 交互必须扩这个枚举，不要另开通道（上游 AGENTS.md 的约定）。
6. **文件系统访问在应用侧**：Rust 只做协议/鉴权/流式传输；枚举与读写由 Dart（`dart:io`，Android 靠 `MANAGE_EXTERNAL_STORAGE`）完成。
7. **不跟随符号链接**：列表直接跳过 symlink/junction；读取前 `resolveSymbolicLinks()` 后校验仍在根内。

---

## 5. 已知边界 / 可继续做的

| 项 | 现状 | 建议 |
| --- | --- | --- |
| Android 上传整个文件夹 | 不支持（`file_selector` 在 Android 无法给“目录+递归内容”） | 用现有 `pickDirectory`（返回递归 `FileInfo` 列表）→ 逐个 `uri` 取 fd → `RsFsClient.upload(fileDescriptor:)` |
| 并发传输 | 串行（一个文件完成再下一个） | 可做 3 路并发，注意服务端每指纹 120 req/10 s 限流与单会话不变量 |
| 断点续传 | 协议支持 `Range`，客户端未用 | `download(range: 'bytes=N-')` + 本地追加写 |
| 缩略图/预览 | 无 | 可对图片 `download(range: bytes=0-N)` 拉头部做预览 |
| i18n | 新页面文案硬编码中文 | 迁到 `app/assets/i18n/*.json` + `fvm dart run slang` |
| 权限模型 | 只有“收藏 = 白名单” | 可加“已验证设备”独立概念或每设备只读/读写开关 |
| 服务端目录共享（Android） | 依赖 `MANAGE_EXTERNAL_STORAGE`（侧载可行，上架不可行） | 若要上架，改走 SAF（需要新增 Kotlin 目录枚举方法） |

---

## 6. 验证矩阵

| 层级 | 命令 | 期望 |
| --- | --- | --- |
| Rust 编译 | `cd packages/core && cargo check --features full` | `Finished`，0 error |
| Rust 单测（fs） | `cargo test --features full --lib http::server::fs` | 9 passed |
| Rust 端到端 | `cargo test --features full --test fs_server` | 4 passed（读/Range、写、只读拒绝、穿越与匿名） |
| FRB 编译 | `cd packages/localsend_isolates/rust && cargo check` | `Finished` |
| Dart 静态 | `cd app && fvm flutter analyze` | `No issues found!` |
| Dart 单测 | `fvm flutter test test/unit/fs_share_config_test.dart` | 4 passed |
| 手工冒烟 | 启动打包好的 EXE，用 mTLS 客户端（应用自身证书）依次请求 `fs/info` → `fs/list` → `fs/prepare-download` → `fs/download` → `fs/prepare-upload` → `fs/upload` → `fs/op` | 状态码与落盘内容一致；令牌复用返回 403；`../x` 返回 400 |

---

## 7. 排障速查

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| 浏览页右上只有刷新、目录菜单空白、文件菜单只有下载 | 对端 `fs/info` 报 `writable:false`：共享方没开「允许对端写入」，或旧版配置里的根目录是只读的 | 共享方打开开关（会自动重启服务）；v1.2+ 会自动迁移旧配置；页面有只读横幅 + 「重新检查」 |
| 选完保存目录又变回“下载” | 上游原逻辑：destination 非空时点一下=清空 | 已重构为“点击总是开选择器 + ✕ 恢复默认 + SnackBar 确认”（见 `settings_tab.dart`） |
| 接收的文件没进自定义目录 | 目录被删/盘符未挂载 → 现在会自动重建，失败则回退下载目录并记日志 | 看日志 `Destination Directory:` 与「接收历史」里的路径 |
| Android 共享目录添加不了 | 没给「所有文件访问权限」 | 设置 → 文件共享 → 「去授予」→ 系统设置打开开关 |
| Windows 构建报 `C4819` | 系统代码页非 UTF-8，插件源码是 UTF-8 | `$env:CL='/utf-8'` 再构建 |
| Windows 构建报找不到 `localsend_msix_helper.msix` | 浅克隆缺发布产物 | 用 SDK 的 `makepri.exe`/`makeappx.exe` 生成（命令见仓库根 `README.md`「构建」） |
| APK 构建 Gradle 下载失败 | JVM 不读环境代理 | `GRADLE_OPTS=-Dhttp(s).proxyHost/Port` + `~/.gradle/gradle.properties` |

---

## 8. 本 fork 的远端与分支约定

| 远端 | 地址 | 用途 |
| --- | --- | --- |
| `origin` | `https://github.com/localsend/localsend.git` | 上游，只读拉取 |
| `fork` | `https://github.com/Kangmori/localsend.git` | 本 fork（默认分支 `main` = 上游 `44f48f1` + 功能提交） |

```powershell
# 日常：改完直接提交并推到 fork
git add -A
git commit -m "feat(fs): ..."
git push fork main

# 拉上游新版本（见第 3 节）
git fetch upstream --tags
```

> 提交历史只有两个：上游基线 `44f48f1` + 一个功能提交。若要长期维护，
> 建议后续把「协议层」「应用层」「文档」拆成三个提交，便于 `git cherry-pick` 到新基线上。

## 9. 给接手 AI 的最短上手路径

1. 读 [README.md](README.md) 第 1–6 节（结论、现状、架构、协议、安全、平台差异）；
2. 读 [api.md](api.md)（端点与错误码）；
3. 读本文件第 2 节（文件清单）与第 4 节（不变量）；
4. 跑第 6 节验证矩阵，确认基线是绿的；
5. 只有在需要改协议时才碰 `dto_fs.rs` + codegen；应用层改动集中在
   `fs_controller.dart`（服务端）与 `remote_fs_provider.dart`（客户端）。
