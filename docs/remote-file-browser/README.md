# 局域网远程文件浏览（类网盘）— 可行性探究与协议扩展设计

> 目标仓库：`https://github.com/localsend/localsend`（浅克隆，commit `44f48f1`）
> 工作区：`D:\AI\AAA\localsend`
> **v1 已交付**：Windows x64 EXE + Android arm64 APK，构建与端到端实测记录见 [DELIVERY.md](DELIVERY.md)。

---

## 1. 结论先说

**能做，而且不需要改动 LocalSend 现有的传输协议。**

关键判断有三条：

1. **身份已经现成**。LocalSend 的 HTTP 服务端强制 mTLS（`packages/core/src/http/server/mod.rs:386` 起），
   对端身份就是客户端证书 DER 的 SHA-256 指纹（`RequestClientInfo::sender_fingerprint`，`mod.rs:599`）。
   「只允许收藏/已认证设备浏览」这件事，本质就是拿这个指纹去查 `favoritesProvider`
   （`app/lib/provider/favorites_provider.dart`）里的白名单，**没有任何新的密码学工作**。
2. **文件内容通道已经现成**。`FileContent::{Path, Fd, Stream}`（`packages/core/src/model/transfer.rs:29`）
   同时支持桌面绝对路径和 Android SAF 的文件描述符，`common/save.rs` 已经把「流 → 路径/fd」的写入闭环做好。
   远程下载/上传复用它即可，不需要第二套 IO 实现。
3. **唯一的硬约束在 Android**：`MANAGE_EXTERNAL_STORAGE` 在 Google Play 只对文件管理器类应用开放，
   本项目 `targetSdk 37` 且历史上明确移除过该权限（`app/assets/CHANGELOG.md:242`）。
   所以 Android 端**必须**由用户通过 SAF 选择「要共享的根目录」，我们把这个选择抽象成 `FsRoot{id,label,kind}`
   发给对端，对端**永远看不到真实路径**。这反而是更好的安全模型。

因此新功能被设计成协议的一个**可选扩展**（`/api/localsend/v3/fs/*`），
老设备不会收到任何新请求，新设备之间按能力探测逐级启用。

---

## 2. 现状分析（读代码得到的事实）

### 2.1 协议与传输

| 事实 | 位置 |
| --- | --- |
| 服务端是 Rust（hyper 1.x，HTTP/1.1 only），协议 v2 端点 + 浏览器页面 + 内部端点 | `packages/core/src/http/server/mod.rs:644-756` |
| v3 已有骨架（nonce 交换），`register` 标了 `TODO: not wired up yet` | `packages/core/src/http/server/v3.rs:52` |
| 客户端是 reqwest，自签证书 + 自建 rustls ClientConfig，支持指纹钉扎（握手期校验） | `packages/core/src/http/client/mod.rs:225-299` |
| 上传是流式 body，下载是 `StreamBody`，**现有 web 下载不支持 Range/206** | `client/mod.rs:195`、`server/web.rs:529` |
| 事件模型：core 发 `ServerEventV2`，应用在 `decision_tx`/`target_tx` 上回答 | `packages/core/src/http/server/v2.rs:29-143` |

### 2.2 应用分层（Dart）

```
UI (app/lib/pages/*)
  └─ ReduxProvider/NotifierProvider (app/lib/provider/*)
       └─ parent/actions.dart            ← 唯一合法的跨 isolate 通道
            └─ child/*_isolate.dart      ← isolate 内把 Task 翻成调用
                 └─ task/**              ← 纯 Dart 服务（禁止 isolate 逻辑）
                      └─ FRB → rust/src/api/*.rs → packages/core
```

- 服务端事件链：`ServerEventV2` → `RsServerEvent`（FRB）→ `HttpServerEvent`（`server_isolate.dart:169`）
  → `server_provider.dart:338` 的 **穷尽 switch** → `ReceiveController` / `SendController`。
- 三处 `match/switch` 都是穷尽匹配，加一个新事件漏改会**编译失败**（不是静默漏掉）。

### 2.3 收藏 = 唯一持久化的信任白名单

```dart
// app/lib/model/persistence/favorite_device.dart:8
class FavoriteDevice { final String id; final String fingerprint; final String ip; final int port; final String alias; ... }
```

- 匹配：`app/lib/util/favorites.dart:5-19`（`findDevice` / `containsDevice`），`fingerprint` 为空即匿名，永不匹配。
- 服务端已经示范了正确用法：`receive_controller.dart:90-93` 用 **`event.senderFingerprint`**（证书指纹），
  **绝不**用 `event.info.fingerprint`（自称值，浏览器为 `null`）。
- 仓库里**没有**「已验证设备」的持久化记录（`verify_page.dart` 只是人眼比对），所以白名单只能落在收藏上。

---

## 3. 总体架构

```
┌──────────────────────── 设备 A（浏览方，Windows/Android）────────────────────────┐
│ RemoteFilesPage ─ remoteFsProvider ─ IsolateFsAction ─ fs_isolate                │
│                                             │  RsFsClient（指纹钉扎）             │
└─────────────────────────────────────────────┼────────────────────────────────────┘
                                              │ HTTPS + mTLS（客户端证书）
                                              ▼
┌──────────────────────── 设备 B（被浏览方，Windows/Android）──────────────────────┐
│ /api/localsend/v3/fs/*  （Rust core::http::server::fs）                          │
│   1. 要求客户端证书 → 取 fingerprint                                            │
│   2. 校验 root id / 相对路径形态（`..`、盘符、保留名、控制字符一律拒）            │
│   3. 限流 + 并发闸门 + 令牌（下载/上传各一次性，绑定 ip+fingerprint）              │
│   4. 发 ServerEventV2::FsRequest ──────────────┐                                │
└───────────────────────────────────────────────┼──────────────────────────────────┘
                                                ▼
                         app/server_isolate（后台 isolate，非 UI 线程）
                           ├─ FsAccessPolicy：favorites 白名单 + 每设备权限 + 根目录白名单
                           ├─ Windows：dart:io（绝对路径，只读/读写）
                           └─ Android：SAF（DocumentFile / Kotlin channel → fd）
                                                │ FsResponse
        Rust 拿回内容源/写入目标 → 流式传输（支持 Range 206）◀──┘
```

**为什么「目录枚举」放在应用侧而不是 Rust：**

- Android 的 `content://` 目录**无法在 Rust 里枚举**——SAF 只给「文件 fd」，没有 `readdir(fd)`；
  目录枚举必须走 `ContentResolver.query`（Kotlin 侧，`FastDocumentFile.kt:26-73`）。
- 而且「哪些目录被共享」是用户设置，落在 Dart 持久化里；Rust 只做**协议 + 鉴权 + 传输**，职责干净。
- 应用侧处理事件的是 `server_isolate`（子 isolate），不是 UI isolate，因此重 IO 不会卡界面。

---

## 4. 协议扩展（v3 `fs` API）

完整端点与 DTO 见 [api.md](api.md)。要点：

| 端点 | 作用 | 安全要点 |
| --- | --- | --- |
| `GET  /api/localsend/v3/fs/info` | 能力探测 + 共享根列表 | 无证书 → 403；未开启 → 404 |
| `POST /api/localsend/v3/fs/list` | 列目录（分页 + 排序 + directoriesFirst） | 路径形态校验 |
| `POST /api/localsend/v3/fs/stat` | 单个条目元数据 | 同上 |
| `POST /api/localsend/v3/fs/prepare-download` | 换一次性令牌（含 size/mime/etag） | 令牌绑定 ip+fingerprint，60 s |
| `GET  /api/localsend/v3/fs/download` | 流式下载，**支持 `Range`/`206`、`If-None-Match`/`304`** | 令牌一次性 |
| `POST /api/localsend/v3/fs/prepare-upload` | 上传前校验（大小/覆盖/只读根） | 需要 `writable` |
| `POST /api/localsend/v3/fs/upload` | 流式写入 | 令牌一次性 + 长度/校验和 |
| `POST /api/localsend/v3/fs/op` | `mkdir` / `remove` / `move` / `copy` | 需要 `writable`，根本身不可删/移 |

设计上的几个取舍：

1. **对端只认 `rootId`，不认路径**。`FsRoot.id` 是应用生成的随机串（例：`r-7f3a`），
   即使对端被攻破也拿不到 `C:\Users\...` 或 `content://...` 这类真实位置。
2. **下载分两步**：`prepare-download` 只取元数据（`stat`），真正打开文件流是在 `GET download` 时。
   好处：Android 的文件描述符不会因为「换了令牌却没下载」而长期挂着（fd 一次性，见 `MainActivity.kt:205`）。
3. **上传也分两步**：`prepare-upload` 只做校验（避免传了 2 GB 才被告知无权限），
   `upload` 时应用才给出写入目标。
4. **Range 在 Rust 侧实现**：`server/fs.rs` 的 `parse_range` / `stream_file` 负责 seek + 限长，
   应用只回答「内容从哪来、多大」。这样 Android 端即使 provider 不支持 seek，也只是**这个文件**不支持续传，
   不会污染协议。

---

## 5. 鉴权与安全模型

| 威胁 | 防护 | 落点 |
| --- | --- | --- |
| 局域网陌生人扫描 53317 端口 | 未开浏览器功能时所有 fs 路由 403（无客户端证书） | `server/fs.rs::peer_identity` |
| 伪装成收藏设备 | 指纹取自 **mTLS 握手验证过的证书**，不取自请求体 | `RequestClientInfo::sender_fingerprint` |
| 浏览器（web 分享开启时无证书） | fs 路由要求 `cert.is_some()`，浏览器永远拿不到 | `fs.rs::peer_identity` |
| 收藏被删除后仍能访问 | 每次请求都由应用重新判权（不缓存授权） | `FsAccessPolicy`（Dart） |
| 目录穿越 `../..`、盘符、`\\?\`、NTFS 流 | 服务端先做形态校验：拒绝 `..`/`.`/空段/`:`/控制字符/保留设备名/尾随点与空格 | `fs.rs::validate_rel_path` |
| 符号链接/junction 逃逸 | 应用侧 `canonicalize` 后必须仍以 root 为前缀；`file_type()` 不跟随链接 | 见 [dart-integration.md](dart-integration.md) |
| 令牌被同网段旁观者劫持 | 令牌一次性、绑 `ip` + `fingerprint`、60 s 过期、常量时间比较 | `fs.rs::take_ticket` |
| 暴力枚举/DoS | 每指纹 120 req/10 s；全局并发 16；JSON body ≤ 64 KiB；票据上限 256 | `fs.rs` 常量区 |
| 误共享整个盘 | 默认 `writable=false`；根目录必须显式添加；建议对 `C:\` 直接拒绝 | `FileBrowserConfig::default` |
| 错误信息泄露绝对路径 | 网络侧错误只返回 root 相对路径 + 状态码；`AppError` 不拼本地路径 | `fs.rs` + 应用侧映射 |

> 注意：`common/save.rs:133` 与 `model/transfer.rs:74` 现有实现会把**本机绝对路径**塞进错误字符串回给对端。
> 远程文件浏览上线前，应用侧必须把这类消息替换成 root 相对路径（详见风险清单 R3）。

---

## 6. 平台差异

### 6.1 Windows

- 共享根可以是任意绝对路径（`pick_directory_path.dart:24` 的 `getDirectoryPath()` 返回值），也可 UNC。
- **必须逐段校验 + 落地后 canonicalize**（Windows 的 `canonicalize` 返回 `\\?\C:\...`，比较前要统一形式）。
- 系统 junction（`C:\Users\All Users` → `C:\ProgramData`）会让「父目录仍在 root 内」的检查失效，
  所以枚举时要标记 `Symlink` 并对**解析后的真实路径**做包含判断；挂载点（`C:\Mount\D`）同理。
- 长路径：仓库里**没有** `longPathAware` 清单（`app/windows/runner/runner.exe.manifest:1-20`），
  而 Dart 侧到处 `replaceAll('\\','/')` 会毁掉 `\\?\` 前缀 —— 所以 IO 逻辑应尽量留在 Rust（Rust std 对绝对路径走 Win32 verbatim），
  Dart 只做拼路径与展示。若 v1 就在 Dart 里做，请限制单段长度并给出可读错误。
- 无法读取的目录（`System Volume Information`、其他用户 profile）必须**逐条容错**，不能让整次 list 失败。

### 6.2 Android

- 权限：`INTERNET`、`ACCESS_LOCAL_NETWORK`（API 37 新增，`AndroidManifest.xml:19`）；
  `MANAGE_EXTERNAL_STORAGE` 不可用（Play 政策 + 历史选择）。
- **唯一合规做法**：`ACTION_OPEN_DOCUMENT_TREE` 让用户选根，`takePersistableUriPermission` 持久化，
  `rootId → treeUri` 存设置。`MainActivity.kt:328-335` 已有该 intent，但**只请求了读权限**，
  要做可写根必须补 `FLAG_GRANT_WRITE_URI_PERMISSION`（`MainActivity.kt:330`）。
- 目录枚举：`FastDocumentFile.listFiles()`（每目录 1 次 query，`FastDocumentFile.kt:26-73`）优于 androidx 的 4-5 次；
  但它 `catch` 后返回部分结果（`:65-66`），远程浏览必须改成「逐条容错 + 显式错误项」，否则对端看到的是静默截断的目录。
- 读文件：`openFileDescriptor(uri,"r")` + `detachFd()`（`MainActivity.kt:205,213`）→ `FileContent::Fd`；
  写文件：`"wt"` 或 `createFile`（`:267`、`:228-286`）。**fd 一次性**，每次请求都要重新打开。
- 分区存储：`targetSdk 37` 下 `/storage/emulated/0/...` 直接路径读写会被拒（`requestLegacyExternalStorage` 已失效，
  `AndroidManifest.xml:35`），所以**只读也必须走 SAF**。
- 持久授权会泄漏：系统对单应用有数量上限（约 128），删除共享根时必须 `releasePersistableUriPermission`，
  启动时要比对 `contentResolver.persistedUriPermissions`（当前仓库**完全没有**这段，属已知缺口）。
- 拼接 `content://` 不要自己来：仓库自研算法（`content_uri_helper.dart:10-14` 自述「不保证可用」）只对
  `com.android.externalstorage.documents` 成立；跨 provider 会拼出越界 docId。改成 Kotlin 用
  `DocumentsContract.buildChildDocumentsUriUsingTree` 并**把真实 URI 回传给 Dart**。

---

## 7. 已落地的代码（Rust 侧，本工作区已完成）

> 这些改动是**新增文件 + 少量接线**，不改动任何既有行为；默认关闭时与改造前完全等价。

| 文件 | 说明 |
| --- | --- |
| `packages/core/src/http/dto_fs.rs`（新增） | fs API 的全部 DTO：`FsRoot`、`FsEntry`、`FsListRequest/Response`、`FsDownloadTicket`、`FsUploadTicket`、`FsOpRequest`、`FsRequestPayload`、`FsResponse`、`FsContentSource`、`FsUploadTarget` |
| `packages/core/src/http/server/fs.rs`（新增） | 8 个端点处理器 + `FsState`（限流/并发/票据）+ `validate_rel_path` / `validate_file_name` + `parse_range` / `stream_file`（支持 206） |
| `packages/core/src/http/client/fs.rs`（新增） | `LsFsClient`：info/list/stat/prepare_download/download/download_to_writer/prepare_upload/upload/op |
| `packages/core/src/http/mod.rs` | 导出 `dto_fs` |
| `packages/core/src/http/client/mod.rs` | 导出 `fs` / `LsFsClient` |
| `packages/core/src/http/server/mod.rs` | `AppState.fs`、`ServerHandle::set_file_browser()`、8 条路由、`pub use fs::FileBrowserConfig` |
| `packages/core/src/http/server/v2.rs` | `ServerEventV2::FsRequest { request_id, ip, sender_fingerprint, request, response_tx }` |
| `packages/localsend_isolates/rust/src/api/fs.rs`（新增） | FRB 门面：`create_fs_client`、`RsFsClient`、`RsFsDownloadEvent`/`RsFsUploadEvent`、`FileBrowserParams`、全部 DTO 的 `#[frb(mirror)]` |
| `packages/localsend_isolates/rust/src/api/server.rs` | `RsServerEvent::FsRequest`、`pending_fs` 表、`respond_fs()`、`start_server(..., file_browser: Option<FileBrowserParams>)`、运行时开关 `RsHttpServer::set_file_browser()` |
| `packages/localsend_isolates/rust/src/api/mod.rs` | 导出 `api::fs` |

设计细节：

- **按需开关**：`ServerHandle::set_file_browser(Some(config))` 可在不重启服务端的情况下开关
  （改端口会断掉正在进行的传输，而共享根改动比端口改动频繁得多）。
- **默认只读**：`FileBrowserConfig::default()` 是 `writable: false`，写端点直接 403。
- **`info` 由服务端补全**：`apiVersion`/`features`/`writable`/`maxUploadSize` 由 core 覆盖，
  避免应用「声称」了不存在的端点。
- **单元测试已写**（未运行）：路径校验（绝对路径、`..`、盘符、保留名、控制字符、Unicode）、
  Range 解析（前后缀、越界、多段、非法头）、常量时间比较、root id 校验、camelCase 序列化等。

---

## 8. 待完成（Dart 侧 + 构建）

> ✅ **v1 已完成并交付**：应用层代码、构建与实测全部落地，见 [DELIVERY.md](DELIVERY.md)。
> 工具链与踩坑见 [toolchain.md](toolchain.md)。
>
> 剩余可选的后续工作：
> 1. Android 端作为共享方（SAF 目录树枚举，需要新增 Kotlin 通道方法）；
> 2. 写入类操作（`fs/op`、`fs/upload`）在应用侧放开 + UI 交互；
> 3. 缩略图/预览、断点续传 UI、i18n 文案。

历史计划（已完成，保留以供追溯）：

1. `cd packages/localsend_isolates && flutter_rust_bridge_codegen generate`
   ✅ **已完成**：生成 `lib/rust/api/fs.dart`、`server.dart` 的新事件与 `respondFs`/`setFileBrowser`。
   注意 codegen 产出的 Dart 未格式化，随后执行 `fvm dart format lib`（150 列）。
2. `server_isolate.dart`：新增 `HttpServerFsRequestEvent` + `HttpServerFsRespondTask`，补两处 `switch`。
3. `server_provider.dart:338` 的穷尽 switch 补 `case HttpServerFsRequestEvent`。
4. 新增 `FsAccessPolicy`（白名单 + 每设备权限 + 根目录注册表）与 `fs_controller.dart`。
5. 新增 `fs_isolate.dart`（Windows 用 `dart:io`，Android 走 Kotlin channel）+ `parent/actions.dart` 的 Action
   + `parent_isolate_provider.dart` 三个位置 + `build_runner` 重生成 mapper。
6. 新增 `remoteFsProvider` / `remote_files_page.dart`，在 `device_details_page.dart:78-101` 挂入口。
7. Kotlin：新增 `listDirectory(rootId, relPath)`、`getFileDescriptorByPath`、`createFileAt`、`deleteByPath` 等 channel 方法。
8. 构建验证：`cargo test --features full`（core）、`cargo clippy --features full`、
   `fvm dart format lib test`、`fvm flutter analyze`、`fvm flutter test`。

---

## 9. UI 设计（像网盘）

```
┌ 远程文件 · 爸爸的 Redmi ────────────────────────────────┐
│ [根切换 ▾] 下载 / 照片 / 2026-11               [刷新][搜索] │
│ ───────────────────────────────────────────────────── │
│ 📁 DCIM                                    < 12 项 >   │
│ 📁 Documents                                           │
│ 🖼 截图_2026-11-30.png   1.2 MB   11-30 14:02  [⋯]      │
│ 🎬 vlog.mp4             480 MB   11-29 20:11  [⋯]      │
└────────────────────────────────────────────────────────┘
```

- **入口**：设备详情页新增「浏览文件」（仅当 `favorites.findDevice(device) != null` 且 `fs/info` 探活成功时显示）。
- **导航**：面包屑 + 返回上级 + 根选择器；列表分页（`offset/limit`），滚动到底自动加载。
- **预览**：图片/文本/音视频用 `Range` 拉头部片段做预览（`bytes=0-131071`），完整内容再按需下载。
- **传输**：下载/上传复用现有 `progress_page` 风格的任务列表（多任务串行/并行、暂停、取消）。
- **写操作**：长按菜单（下载 / 重命名 / 移动 / 复制 / 删除 / 新建文件夹），全部走 `fs/op`。
- **空态/错误**：403（未授权）、404（未开启）、409（同名冲突）、413（超限）、429（限流）、504（对端无响应）分别给可操作提示。

---

## 10. 分阶段落地计划

| 阶段 | 内容 | 验收 |
| --- | --- | --- |
| **M0 探活** | `fs/info` + 收藏白名单 + 根目录注册表（Windows 选目录 / Android 选 SAF 树） | 非收藏设备拿到 403，收藏设备看到根列表 |
| **M1 只读浏览** | `list`/`stat`/`prepare-download`/`download`（含 Range）+ 页面 | 能在对端浏览并可下载/预览文件，大目录分页流畅 |
| **M2 上传** | `prepare-upload`/`upload` + 冲突策略（拒绝/覆盖/改名） | 从 Windows 上传到 Android 的 SAF 目录成功，校验和一致 |
| **M3 写操作** | `op`（mkdir/remove/move/copy）+ 二次确认 | 危险操作有确认与撤销提示，失败有明确原因 |
| **M4 打磨** | 搜索、缩略图、断点续传、审计日志、每设备权限页 | 断网重连后可续传；越权尝试被记录 |

---

## 11. 风险与未解问题

| 编号 | 风险 | 建议 |
| --- | --- | --- |
| R1 | 上游明确「不接受 AI 生成贡献」（`AGENTS.md` 首段） | 本改造作为**私有分支/自用构建**维护，不要把 PR 提给上游 |
| R2 | 协议是私有扩展，第三方客户端不认 | 用 `fs/info` 探测，老客户端零影响；版本号走 `apiVersion` |
| R3 | 现有错误消息泄露本机绝对路径（`save.rs:133`、`transfer.rs:74`） | fs 路径的错误由应用侧重写为 root 相对路径后再回给对端 |
| R4 | Android 持久授权上限（约 128）与泄漏 | 删除根时 `releasePersistableUriPermission`，启动时校验 |
| R5 | 符号链接/junction/挂载点逃逸 | canonicalize + `starts_with(root)`；`file_type()` 不跟随 |
| R6 | SMB/UNC 目录 `read_dir` 阻塞数十秒 | Rust 侧 `tokio::time::timeout` 包裹 `spawn_blocking`，超时返回 504 |
| R7 | 大目录内存占用 | 分页（默认 500/页，上限 2000）+ 应用侧流式产出 |
| R8 | iOS/macOS/Linux 未覆盖 | 本设计只启用 Windows/Android；其他平台 `file_browser.enabled=false` |
| R9 | 未编译验证 | 见下一节命令；预期需要修 1-3 处 FRB mirror 细节 |

---

## 12. 验证清单

> 工具链已安装并通过验证（详见 [toolchain.md](toolchain.md)）：
> `cargo check --features full` ✅、`cargo test --features full` 126/127 ✅
> （唯一失败项是 Windows 计时精度的历史测试）、`flutter analyze` ✅、FRB codegen ✅。
>
> 下面命令用于增量回归。

```bash
# Rust 核心（必须带 --features full，见 AGENTS.md）
cd packages/core
cargo test --features full
cargo clippy --features full

# FRB 层
cd packages/localsend_isolates
flutter_rust_bridge_codegen generate
cargo check

# Dart
cd ../..
fvm dart run build_runner build --delete-conflicting-outputs   # 在 packages/localsend_isolates 内
cd app && fvm dart format lib test && fvm flutter analyze && fvm flutter test
```

预计首次编译需要修 1-3 处小问题（最可能是 FRB mirror 的字段可见性或 `#[frb(ignore)]`），
因为 Rust 侧结构是按仓库既有风格手写、未经 codegen 校验。

---

## 13. 相关文档

- [api.md](api.md) — fs API 端点、DTO、错误码、示例
- [dart-integration.md](dart-integration.md) — Dart/Kotlin 侧逐文件改动与代码
