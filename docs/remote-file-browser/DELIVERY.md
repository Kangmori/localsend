# 交付说明（v1.4：文件夹上传/下载 + 多选）

> 构建时间：2026-12-02 15:31（Asia/Shanghai）｜仓库 `D:\AI\AAA\localsend` @ `44f48f1` + 本地改动
> 产物目录：`D:\AI\AAA\dist`

## 0. v1.4：文件夹上传/下载与多选

| 功能 | 位置 | 说明 |
| --- | --- | --- |
| **下载文件夹** | 条目 `⋯` → 「下载文件夹」；或多选后点「下载」 | 客户端 `list` 递归遍历远端目录，逐文件 `prepare-download` + `download`，本地按原结构建目录 |
| **上传整个文件夹** | 顶栏「上传整个文件夹」按钮（Windows/Linux/macOS） | 递归遍历本地目录：先 `op mkdir` 建远端目录（409 视为已存在），再逐文件 `prepare-upload` + `upload`；同名覆盖 |
| **多选** | 顶栏「多选」按钮，或长按任一条目 | 点击条目切换选中；顶栏显示「已选 N 项」，提供 **下载 / 删除 / 全选**；只读共享下只有下载 |
| **多文件上传** | 顶栏「上传文件（可多选）」 | 系统文件选择器支持多选，逐个流式上传，完成后刷新列表 |
| **长按语义变更** | — | 长按 = 进入多选（原来绑定的是重命名）；重命名仍在 `⋯` 菜单里 |
| **进度提示** | 列表顶部 | 运行时显示「下载 3/12：xxx」「上传：yyy」「删除：zzz」等文本 + 进度条，传输期间按钮禁用 |
| **返回键** | 多选状态 | 返回先退出多选，再逐级返回上级目录 |

**递归实现要点**（`app/lib/provider/network/remote_fs_provider.dart`）

- `_listAll()` 按 `nextOffset` 分页读完整目录（每页 2000），避免大目录只下到第一页。
- 目录深度上限 64 层，防止对端返回异常/环形结构把 App 卡死。
- 同名文件本地自动加 `(1)`，远端上传同名覆盖（`overwrite: true`）。
- 每一个文件都走一次令牌（一次性、绑 ip+指纹、60 s），不发明新的批量协议，所以服务端零改动。

**端到端实测（对打包出的 EXE，用 mTLS 客户端模拟客户端递归行为）**

```
op mkdir  myfolder            → 204
op mkdir  myfolder/sub        → 204
upload    myfolder/a.txt      → 200
upload    myfolder/sub/b.txt  → 200
list 递归 myfolder             → myfolder/a.txt(3), myfolder/sub/b.txt(3)
prepare-download + download   → D:/AI/AAA/recv-folder/a.txt、.../sub/b.txt 均 3 字节，结构与源一致
```

## 0.1 v1.3：设置 → 接收 → 保存目录

**排查结论（实测，不是猜）**：后端接收链路本身是正确的。

- 直接给 `%APPDATA%\LocalSend\settings.json` 注入 `ls_destination = D:/AI/AAA/recv-test`，
  用 mTLS 客户端模拟一次 `prepare-upload` + `upload`，文件**确实**写进了 `D:\AI\AAA\recv-test\recv-check.txt`，
  默认下载目录没有出现该文件；
- 接收历史里记录的路径也是 `D:/AI/AAA/recv-test\recv-check.txt`（`settings.json` 的 `ls_receive_history`）。

**真正的问题在设置项那段交互**（上游原样保留的坑）：

```dart
// 旧逻辑：destination 非空时，点一下 = 清空；只有为空时才打开选择器
if (vm.settings.destination != null) { await setDestination(null); return; }
```

于是「想换目录 → 点一下 → 其实被清空了 → 标签变回“下载”」，看起来就像“永远只认下载文件夹”。
另外，选择目录后界面没有任何确认，选到一个不可写目录也没有提示。

**本次修复**

| 改动 | 说明 |
| --- | --- |
| 点击总是打开目录选择器 | 不再有“点一下先清空”的行为 |
| 新增 ✕ 按钮 | 明确「恢复默认（下载目录）」，并提示已恢复 |
| 选中后立即校验可写 | 目录不存在则创建；写探针文件失败会提示「该目录不可写入」，不写入设置 |
| 选中后弹出确认 | SnackBar 显示「保存目录已设为：<完整路径>」，所见即所得 |
| 设置项加说明文字 | 「点按选择目录；右侧 ✕ 恢复为系统下载目录。目录不可用时会自动回退。」 |
| 接收侧增加回退 | 配置的目录被删/盘符未挂载时，自动重建；重建失败则回退到下载目录并记日志，而不是让传输失败 |

**验证方法**：设置 → 接收 → 保存目录点一下 → 选目录 → 应看到「保存目录已设为：…」且标签变成该路径；
接收一个文件后到「接收历史」里看该条记录的路径，就是实际落盘位置。

## 0.2 v1.2 修了什么（针对“看不到上传/重命名/删除”）

| 问题 | 根因 | 修复 |
| --- | --- | --- |
| 浏览页右上只有刷新，没有上传/新建文件夹；目录菜单空白，文件菜单只有“下载” | **共享配置里每个根目录都被写成 `readOnly: true`**（v1.1 的 `addRoot` 写死），于是 `info` 永远报告只读，客户端 `canWrite` 恒为 false | `addRoot` 改为 `readOnly: false`；旧配置在读取时**自动迁移**（`v` 字段缺失即视为旧版，强制解除只读），并加了 4 个单测 `app/test/unit/fs_share_config_test.dart` |
| 在共享方打开「允许对端写入」后，浏览方仍看不到按钮 | 客户端把对端 `info` 缓存在状态里（`previous.info ?? ...`），一次都没重新取 | `open()` 每次都重新请求 `fs/info`（进入页面、切目录、点刷新都会刷新能力） |
| 只读时界面没有任何解释 | 无提示 | 新增只读横幅：「对端当前为只读共享」+ 操作步骤 + 「重新检查」按钮 |
| 只读共享下目录菜单是空弹窗 | `itemBuilder` 返回空列表 | 菜单项为空时不再渲染按钮；可写时目录额外提供「在此新建文件夹」；长按条目也能改名 |

> 升级后请**两端都装新包**：共享方在「设置 → 网络 → 文件共享」里打开「允许对端写入」，浏览方点一下刷新（或重新进入浏览页）即可看到上传/新建文件夹按钮与条目菜单里的重命名/删除。

## 1. 交付物

| 文件 | 大小 | 说明 |
| --- | --- | --- |
| `dist\LocalSend-win-x64.zip` | 25.8 MB | Windows x64 Release，解压后运行 `localsend_app.exe`（含 `rust_lib_localsend_app.dll`） |
| `dist\LocalSend-android-arm64.apk` | 46.1 MB | Android arm64-v8a Release，已用侧载密钥签名（`CN=LocalSend Sideload`），可直接 `adb install` |

- Windows 版本号 `1.19.0+65`（沿用仓库 `pubspec.yaml`）；Dart AOT 快照 `data/app.so` 已随本次修复重建。
- APK 内 `lib/arm64-v8a/` 含 `libapp.so`、`libflutter.so`、`librust_lib_localsend_app.so`；
  已确认声明 `android.permission.MANAGE_EXTERNAL_STORAGE`（`apkanalyzer manifest permissions`）。
- 侧载签名密钥：`app/android/localsend-sideload.jks`（口令 `localsend`，`key.properties` 已被 `.gitignore` 忽略）。

## 2. 功能范围（v1.1）

**被浏览端（共享方）——Windows 与 Android 都支持**

- 设置 → 网络 → 「文件共享」：开关 + 「允许对端写入」开关 + 添加/删除共享目录。
  - Windows：系统目录选择器（`file_selector`）。
  - Android：底部选择器列出共享存储的常用目录（`/storage/emulated/0`、`Download`、`DCIM`、`Pictures`、`Documents`、`Movies`、`Music`），也可手动输入路径。
- **Android 共享依赖「所有文件访问权限」**（`MANAGE_EXTERNAL_STORAGE`，系统设置页授予，不是运行时弹窗）：
  - 清单里已声明；设置页有状态行 + 「去授予」按钮（跳转 `ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION`）。
  - 未授予时只能访问应用私有目录，界面会明确提示。
- 端点：`info` / `list` / `stat` / `download`（带 `Range` 206）+ 开启写入后 `prepare-upload` / `upload` / `op`（`mkdir` / `remove` / `move` / `copy`）。
- 授权模型：**必须**同时满足
  1. 本机开启了文件共享且至少有一个目录；
  2. 对端建立了 mTLS 连接（有客户端证书，浏览器永远进不来）；
  3. 对端证书的 SHA-256 指纹在本机**收藏列表**里；
  4. 请求路径在共享目录内（`..`、绝对路径、盘符、保留设备名、控制字符一律 400；越界 403）；
  5. 写操作额外要求「允许对端写入」为真且该根不是只读（`readOnly`）。
- 下载令牌一次性、绑定 `ip + 指纹`、60 秒过期、常量时间比较；每指纹 120 req/10 s；共享根本身禁止删除/移动/复制。

**浏览方（客户端）——Windows 与 Android**

- 设备详情页（收藏设备才显示）→ 「浏览文件」：目录导航、**返回键回到上级目录**（`PopScope`，到根才退出页面）、切换共享目录、刷新。
- 文件：下载（重名自动 `(1)`；Android 未授予所有文件访问时回落到应用目录）。
- 写入（对端允许时）：**上传**（系统文件选择器，流式上传）、**新建文件夹**、**重命名**、**删除**（目录递归删除，带二次确认）。

**端到端协议测试（`packages/core/tests/fs_server.rs`，4 例全绿）**

- info → list → prepare-download → `Range: bytes=1-3` 得到 `206` + `Content-Range: bytes 1-3/11` + body `ell` → 令牌复用 `403`
- `../secret` → `400`；无客户端证书（浏览器）→ `403`
- 可写服务器：`prepare-upload` + `upload` 落盘内容一致 → `mkdir` → `move` → `remove` 全部 204/200
- 只读服务器：`prepare-upload` → `403`

## 3. 使用步骤

1. 解压 Windows 包，运行 `localsend_app.exe`（共享方）。
2. 设置 → 网络 → 「文件共享」→ 打开开关 →（需要写操作再开「允许对端写入」）→「添加共享文件夹」选一个目录。
   - Android：同一页面先点「所有文件访问权限 → 去授予」，在系统设置里打开开关再回来；然后从常用目录里挑一个或手动输入路径。
   - 切换开关会自动重启本地 HTTP 服务使配置生效。
3. 两台设备互相加为**收藏**（设备卡片 → 详情 → 收藏；对端也要收藏本机，指纹在「设备详情」里可核对）。
4. 在浏览方打开「设备详情 → 浏览文件」，即可浏览/下载/上传/改名/删除。

> 端口与协议沿用 LocalSend 默认：53317 / HTTPS（mTLS）。

## 4. 实测记录

### 4.1 对打包出的 EXE 做的**写入类**端到端验证（v1.1）

用应用自身证书作客户端证书，注入一条**可写**共享目录与"自我收藏"，启动 EXE 后请求：

```
GET  /api/localsend/v3/fs/info      → 200 writable=true features=[info,list,stat,download,upload,op]
POST /fs/prepare-upload             → 200 令牌（fileName=up.txt, size=15）
POST /fs/upload                     → 200；磁盘内容 b'uploaded via api' 完全一致
POST /fs/op  {"op":"mkdir"}         → 204；目录「新文件夹」已创建（中文名正常）
POST /fs/op  {"op":"move"}          → 204；up.txt → renamed.txt 成功
POST /fs/op  {"op":"remove"} (文件)  → 204；文件已删除
POST /fs/op  {"op":"remove"} (目录)  → 204；目录递归删除成功
POST /fs/op  {"op":"remove"} (path="")→ 400 {"message":"The shared root itself cannot be removed"}
POST /fs/list                       → 200 目录项 readOnly=false（可写根）
```

### 4.2 只读场景（v1 已验证，仍然成立）

```
GET  /api/localsend/v3/fs/info    → 200 writable=false features=[info,list,stat,download]
POST /fs/list  (根 / path=sub)     → 200（含中文名、mime、total）
POST /fs/stat  (hello.txt)         → 200 size=25 mime=text/plain
POST /fs/prepare-download          → 200 令牌 + entry + expiresIn=60
GET  /fs/download                  → 200 25 字节，内容一致
GET  /fs/download（复用令牌）       → 403
POST /fs/stat  (../settings.json)  → 400 {"message":"Invalid path"}
POST /fs/stat  (root=nope)         → 403 {"message":"Unknown shared directory"}
```

### 4.3 自动化

```
cd packages/core
cargo test --features full --test fs_server    → 4 passed（读、写、越权、匿名）
cargo test --features full --lib http::server::fs → 9 passed
cd app && fvm flutter analyze                  → No issues found!
apkanalyzer manifest permissions <apk>         → 含 MANAGE_EXTERNAL_STORAGE
Windows 冒烟：启动 10 s 进程存活，生成 %APPDATA%\LocalSend\settings.json
```

## 5. 排障：看不到上传 / 重命名 / 删除

按顺序检查（v1.2 已在界面上给出提示）：

1. **共享方**是否打开了「允许对端写入」：设置 → 网络 → 文件共享 → 该开关（切换会自动重启本地服务）。
2. **浏览方**是否还开着旧页面：点右上刷新，或退出重进「设备详情 → 浏览文件」——v1.2 每次进入都会重新读取对端能力。
3. 浏览页若显示「对端当前为只读共享」横幅，说明对端此刻确实报告 `writable=false`；横幅右侧的「重新检查」可直接再取一次。
4. 若仍不行，用 curl 看对端到底怎么报告的（把 `<cert>`/`<key>` 换成应用证书）：

```bash
curl -sS -k --cert cert.pem --key key.pem https://<ip>:53317/api/localsend/v3/fs/info
# 期望：{"apiVersion":1,"writable":true,"roots":[{"readOnly":false,...}],"features":[...,"upload","op"]}
```

5. Android 作为共享方时，还要确认「所有文件访问权限」已授予，否则添加目录/读写共享存储会失败。

## 6. 已知限制

1. **Android 共享仅经过代码审查 + 构建验证**：本机没有连接 Android 设备，无法做运行时实测。逻辑走的是与 Windows 完全相同的 `dart:io` 路径（靠 `MANAGE_EXTERNAL_STORAGE` 拿到权限），预期可行，但请在真机上确认一次「授予权限 → 添加 /storage/emulated/0/Download → 对端能看到文件」。
2. **无缩略图/预览**：列表只显示图标与大小；图片/视频需下载后打开。
3. **无断点续传 UI**：协议支持 `Range`，客户端当前整文件下载；上传也是整文件。
4. **文案硬编码中文**：为控制改动面，没有新增 slang i18n 键（仓库其余界面仍是多语言）。
5. **白名单仍然只有收藏**：没有引入"已验证设备"的独立概念（与仓库现状一致）；单向收藏不足以授权（有意的安全选择）。
6. **复制大目录没有进度**：`fs/op copy` 在应用侧递归复制，界面只有一个忙碌提示。
7. **不支持符号链接**：列表直接跳过 symlink/junction，避免越界读取。

## 6. 复现构建

```powershell
$env:Path = "$env:USERPROFILE\.cargo\bin;$env:USERPROFILE\scoop\shims;$env:Path"

# Windows
cd D:\AI\AAA\localsend\app
$env:CL='/utf-8'                       # 规避中文代码页下插件源码的 C4819（被当成 error）
fvm flutter build windows --release

# Android（arm64-v8a）
$env:ANDROID_HOME='C:\Users\Steve\AppData\Local\Android\Sdk'
$env:ANDROID_NDK_HOME='C:\Users\Steve\AppData\Local\Android\Sdk\ndk\28.2.13676358'
$env:JAVA_HOME='C:\Users\Steve\scoop\apps\zulu21-jdk\current'
$env:GRADLE_OPTS='-Dhttp.proxyHost=127.0.0.1 -Dhttp.proxyPort=13751 -Dhttps.proxyHost=127.0.0.1 -Dhttps.proxyPort=13751'
fvm flutter build apk --release --target-platform android-arm64
```

首次构建 Windows 前需补齐 `app/windows/localsend_msix_helper.msix`（浅克隆没带这个构建产物）：

```powershell
$sdk='C:\Program Files (x86)\Windows Kits\10\bin\10.0.26100.0\x64'
cd D:\AI\AAA\localsend
& "$sdk\makepri.exe" new /pr .\support\build\msix\content /cf .\support\build\msix\priconfig.xml /mn .\support\build\msix\content\AppxManifest.xml /of .\support\build\msix\content\resources.pri /o
& "$sdk\makeappx.exe" pack /o /d .\support\build\msix\content /nv /p .\app\windows\localsend_msix_helper.msix
```

## 7. 代码改动清单

| 层 | 文件 | 内容 |
| --- | --- | --- |
| Rust core | `dto_fs.rs`、`server/fs.rs`、`client/fs.rs`（新）+ `http/mod.rs`、`client/mod.rs`、`server/mod.rs`、`server/v2.rs` | 8 个 fs 端点、鉴权、限流、令牌、Range、路径校验；`ServerEventV2::FsRequest`；`ServerHandle::set_file_browser` |
| Rust 测试 | `tests/fs_server.rs`（新，4 例）、`tests/v2_server.rs` | 读/写/越权/匿名端到端；事件穷尽匹配补 `FsRequest` |
| FRB | `api/fs.rs`（新）、`api/server.rs`、`api/mod.rs` + codegen 产物 | `RsFsClient`、`FileBrowserParams`、`respondFs`、`setFileBrowser` |
| Isolate | `http_server.dart`、`server_isolate.dart`、`actions.dart`、`isolate.dart` | `HttpServerFsRequestEvent` / `HttpServerFsRespondTask` / `IsolateHttpServerFsRespondAction` |
| Android 原生 | `AndroidManifest.xml`、`MainActivity.kt` | `MANAGE_EXTERNAL_STORAGE`；`hasAllFilesAccess` / `requestAllFilesAccess` / `externalStorageRoot` 通道方法 |
| App | `fs_share_provider.dart`、`model/persistence/fs_share_config.dart`、`controller/fs_controller.dart`（新） | 共享配置（enabled/writable/roots）持久化 + 服务端请求处理（读 + 写 + 目录操作 + 越权拦截） |
| App | `remote_fs_provider.dart`、`pages/remote_files_page.dart`、`pages/fs_share_page.dart`（新） | 浏览状态、上传/改名/删除/新建、返回上级（PopScope）、共享设置页（含 Android 权限与目录选择） |
| App | `http_provider.dart`、`server_provider.dart`、`persistence_provider.dart`、`device_details_page.dart`、`settings_tab.dart`、`util/native/channel/android_channel.dart` | `fsClientTo`、接线、持久化键、入口按钮、设置入口、Android 权限通道封装 |
