# Dart / Kotlin 侧集成指南

> Rust 核心（协议 + 鉴权 + 流式传输）已在 [README.md](README.md#7-已落地的代码rust-侧本工作区已完成) 完成。
> 本文件是剩余部分的逐文件改动清单，代码即可粘贴。
> **前置**：`packages/core` 的改动需要先跑一次 FRB codegen（见 §0），否则 Dart 看不到 `RsFsClient` 与新事件。

---

## 0. 生成绑定

```bash
cd packages/localsend_isolates
flutter_rust_bridge_codegen generate     # 配置在 flutter_rust_bridge.yaml（dart_format_line_length: 150）
```

预期产物：

- `lib/rust/api/fs.dart`（新）：`RsFsClient`、`createFsClient`、`FsInfoResponse` 等模型、
  `RsFsDownloadEvent` / `RsFsUploadEvent`（freezed）、`FileBrowserParams`。
- `lib/rust/api/server.dart`：`RsServerEvent.fsRequest`、`RsHttpServer.respondFs(...)`、`startServer(..., FileBrowserParams? fileBrowser)`。
- `lib/rust/frb_generated.dart` / `server.freezed.dart`：自动分派，**不要手改**。

生成后必须做一次 `git diff app/test/mocks.mocks.dart`，codegen 会把它按 80 列重排，需还原（见 `AGENTS.md`）。

---

## 1. 服务端（被浏览方）改动

### 1.1 `packages/localsend_isolates/lib/src/isolate/child/server_isolate.dart`

**(a) 新增事件与应答任务**（放在 `HttpServerListenerFailedEvent` 之后，约 `:350`）：

```dart
/// 对端请求远程文件浏览（`/api/localsend/v3/fs/*`）。
///
/// 必须用 [HttpServerFsRespondTask] 回答；也可以直接用
/// [FsResponse.denied] 之类拒绝。
class HttpServerFsRequestEvent extends HttpServerEvent {
  /// 用于回答的标识。
  final String requestId;
  final String ip;

  /// 对端客户端证书的 SHA-256 指纹（mTLS 握手已验证）。
  /// 用它匹配收藏，**绝不要**用对端自称的指纹。
  final String? senderFingerprint;

  final FsRequestPayload request;

  HttpServerFsRequestEvent({
    required this.requestId,
    required this.ip,
    required this.senderFingerprint,
    required this.request,
  });
}

/// 回答一次 [HttpServerFsRequestEvent]。
class HttpServerFsRespondTask implements BaseHttpServerTask {
  final String requestId;
  final FsResponse response;

  HttpServerFsRespondTask({required this.requestId, required this.response});
}
```

**(b) 事件循环里转译**（`switch (event)`，约 `:462`，`ListenerFailed` 之前）：

```dart
        case RsServerEvent_FsRequest(
            :final requestId,
            :final ip,
            :final senderFingerprint,
            :final request,
          ):
          emit(
            HttpServerFsRequestEvent(
              requestId: requestId,
              ip: ip,
              senderFingerprint: senderFingerprint,
              request: request,
            ),
          );
```

**(c) 应答任务分支**（`switch (task.data)`，约 `:406`）：

```dart
        case HttpServerFsRespondTask task:
          await ref.read(httpServerProvider).respondFs(requestId: task.requestId, response: task.response);
          return;
```

### 1.2 `packages/localsend_isolates/lib/src/task/server/http_server.dart`

在 `respondPrepareUpload` 附近加：

```dart
  /// 回答一次远程文件浏览请求。
  Future<void> respondFs({required String requestId, required FsResponse response}) async {
    await _server.respondFs(requestId: requestId, response: response);
  }
```

### 1.3 `packages/localsend_isolates/lib/isolate.dart`

导出新类型（`show` 列表里加 `HttpServerFsRequestEvent`、`HttpServerFsRespondTask`）。

### 1.4 `app/lib/provider/network/server/server_provider.dart`（`:338` 的穷尽 switch）

```dart
      case HttpServerFsRequestEvent():
        unawaited(_fsController.onFsRequest(event));
```

并在 `_handleEvent` 以上的字段区加 `late final FsController _fsController;`，在 `startServer` 里（`_receiveController` 初始化旁边）创建：

```dart
    _fsController = FsController(
      ref: ref,
      favorites: () => ref.read(favoritesProvider),
      roots: () => ref.read(fsRootsProvider),
      respond: (requestId, response) => dispatch(
        IsolateHttpServerFsRespondAction(requestId: requestId, response: response),
      ),
    );
```

### 1.5 `app/lib/provider/network/server/controller/fs_controller.dart`（新）

这是**最关键**的应用侧文件：它把 `FsRequestPayload` 落到真实的文件系统访问。

```dart
import 'dart:io';

import 'package:localsend_app/model/persistence/favorite_device.dart';
import 'package:localsend_app/provider/fs/fs_access_policy.dart';
import 'package:localsend_app/provider/fs/fs_roots_provider.dart';
import 'package:localsend_isolates/isolate.dart';
import 'package:path/path.dart' as p;

typedef Respond = void Function(String requestId, FsResponse response);

/// 处理对端的远程文件浏览请求。
///
/// 每个请求都会重新判权（不缓存「已授权」），因为用户随时可能取消收藏。
class FsController {
  final FsAccessPolicy _policy;
  final Respond _respond;
  final List<FavoriteDevice> Function() _favorites;
  final FsRoots Function() _roots;

  FsController({
    required List<FavoriteDevice> Function() favorites,
    required FsRoots Function() roots,
    required Respond respond,
  })  : _favorites = favorites,
        _roots = roots,
        _respond = respond,
        _policy = FsAccessPolicy();

  Future<void> onFsRequest(HttpServerFsRequestEvent event) async {
    final fingerprint = event.senderFingerprint;
    // 匿名对端（无客户端证书）永远拒绝。
    if (fingerprint == null) {
      _respond(event.requestId, const FsResponse.denied());
      return;
    }

    final favorite = _favorites().where((e) => e.fingerprint == fingerprint).firstOrNull;
    final permission = favorite == null ? null : _policy.permissionFor(fingerprint);
    if (favorite == null || permission == null || !permission.enabled) {
      _respond(event.requestId, const FsResponse.denied());
      return;
    }

    try {
      final response = await _handle(event.request, permission);
      _respond(event.requestId, response);
    } catch (e) {
      _respond(event.requestId, _error(e));
    }
  }

  Future<FsResponse> _handle(FsRequestPayload request, FsPermission permission) async {
    switch (request) {
      case FsRequestPayload_Info():
        final roots = _roots().roots;
        return FsResponse.info(
          info: FsInfoResponse(
            apiVersion: 1,
            writable: permission.readWrite,
            roots: [for (final r in roots) r.toDto(readOnly: !permission.readWrite || r.readOnly)],
            maxUploadSize: null,
            features: const [],
          ),
        );

      case FsRequestPayload_List(:final request):
        final root = _roots().byId(request.root);
        if (root == null) return _forbidden();
        return FsResponse.list(list: await root.list(request));

      case FsRequestPayload_Stat(:final request):
        final root = _roots().byId(request.root);
        if (root == null) return _forbidden();
        return FsResponse.stat(stat: FsStatResponse(entry: await root.stat(request.path)));

      case FsRequestPayload_Read(:final request):
        final root = _roots().byId(request.root);
        if (root == null) return _forbidden();
        final source = await root.openRead(request.path);
        return FsResponse.download(source: source);

      case FsRequestPayload_UploadPlan(:final request):
        if (!permission.readWrite) return _forbidden();
        final root = _roots().byId(request.root);
        if (root == null || root.readOnly) return _forbidden();
        await root.planWrite(request);
        return const FsResponse.done();

      case FsRequestPayload_UploadWrite(:final request):
        if (!permission.readWrite) return _forbidden();
        final root = _roots().byId(request.root);
        if (root == null || root.readOnly) return _forbidden();
        return FsResponse.uploadTarget(target: await root.openWrite(request));

      case FsRequestPayload_Op(:final request):
        if (!permission.readWrite) return _forbidden();
        final root = _roots().byId(request.root);
        if (root == null || root.readOnly) return _forbidden();
        await root.applyOp(request);
        return const FsResponse.done();
    }
  }

  FsResponse _forbidden() => const FsResponse.denied();

  FsResponse _error(Object e) {
    // 注意：不要把本机绝对路径拼进 message（会泄露目录结构）。
    final message = switch (e) {
      FileSystemException(:final osError) => osError?.message ?? 'File system error',
      _ => 'Request failed',
    };
    final status = switch (e) {
      PathNotFoundException() => 404,
      FileSystemException() => 403,
      _ => 500,
    };
    return FsResponse.error(error: FsError(status: status, message: message));
  }
}
```

### 1.6 `app/lib/provider/fs/fs_roots_provider.dart`（新）—— 共享根注册表

```dart
/// 一个共享根：Windows 上是绝对路径，Android 上是 SAF 目录树。
class FsRootEntry {
  final String id;         // 随机 id，对端唯一可见的标识
  final String label;
  final FsRootKind kind;   // local / androidSaf
  final String location;   // Windows: 绝对路径；Android: content:// tree uri
  final bool readOnly;

  FsRoot toDto({required bool readOnly}) => FsRoot(
        id: id,
        label: label,
        kind: kind,
        readOnly: readOnly || this.readOnly,
      );
}

class FsRoots {
  final List<FsRootEntry> roots;
  const FsRoots(this.roots);

  FsRootEntry? byId(String id) => roots.where((r) => r.id == id).firstOrNull;
}
```

`FsRootEntry` 需要带实现 `list` / `stat` / `openRead` / `openWrite` / `applyOp` 的
`FsRootBackend`（Windows 用 `dart:io`，Android 调 Kotlin）。Windows 版本的核心是**每段校验 + 落地后包含性检查**：

```dart
class LocalFsRoot implements FsRootBackend {
  final String basePath; // 已 canonicalize

  @override
  Future<FsListResponse> list(FsListRequest request) async {
    final dir = _resolve(request.path);
    final entities = await dir.list(followLinks: false).toList();
    final entries = <FsEntry>[];
    for (final entity in entities) {
      try {
        final stat = await entity.stat();
        final type = stat.type;
        if (type == FileSystemEntityType.link) {
          // 绝不跟随：符号链接/junction 可能指到 root 之外。
          entries.add(FsEntry(name: p.basename(entity.path), path: _rel(entity.path),
              kind: FsEntryKind.symlink, size: 0, readOnly: true));
          continue;
        }
        final isDir = type == FileSystemEntityType.directory;
        entries.add(FsEntry(
          name: p.basename(entity.path),
          path: _rel(entity.path),
          kind: isDir ? FsEntryKind.directory : FsEntryKind.file,
          size: isDir ? 0 : stat.size,
          modified: stat.modified.toUtc().toIso8601String(),
          readOnly: false,
        ));
      } catch (_) {
        // 逐条容错：一个读不到的条目不能让整个目录失败。
        continue;
      }
    }
    // 排序 + 分页在这里完成（directoriesFirst / sort / offset / limit）。
    entries.sort(...);
    final page = entries.skip(request.offset).take(request.limit).toList();
    final next = request.offset + page.length < entries.length ? request.offset + page.length : null;
    return FsListResponse(entries: page, nextOffset: next, total: entries.length);
  }

  /// 关键：把相对路径安全地变成 root 之内的绝对路径。
  Directory _resolve(String relPath) {
    if (relPath.isEmpty) return Directory(basePath);
    for (final segment in relPath.split('/')) {
      if (segment.isEmpty || segment == '.' || segment == '..') {
        throw const FileSystemException('Invalid path');
      }
    }
    final target = Directory(p.join(basePath, ...relPath.split('/')));
    // canonicalize 之后仍必须位于 basePath 之内（防 junction / 大小写 / 短名绕过）。
    final resolved = target.resolveSymbolicLinksSync();
    if (!p.isWithin(basePath, resolved) && resolved != basePath) {
      throw const FileSystemException('Path outside the shared root');
    }
    return Directory(resolved);
  }

  String _rel(String absolute) => p.relative(absolute, from: basePath).replaceAll('\\', '/');
}
```

> Windows 注意事项：
> - `basePath` 本身要 `resolveSymbolicLinks()` 后再对比，但**不要**用 Dart 的 `/` 规范化形式去和 `\\?\C:\...` 比较。
> - 单一 `p.isWithin` 不够：还要拒绝 `p.equals(basePath)` 之外的驱动器根、UNC 根。
> - 长路径（>260）在 Dart 里会失败；若需要支持，把 list/stat 的实现下沉到 Rust（core 已有 `std::fs` 访问路径）。

### 1.7 Android：Kotlin channel 新增方法

`app/android/app/src/main/kotlin/org/localsend/localsend_app/MainActivity.kt`（channel 名 `org.localsend.localsend_app/localsend`）：

```kotlin
"listDirectoryByTreeUri" -> {
    val treeUri = call.argument<String>("treeUri")!!
    val relPath = call.argument<String>("path") ?: ""
    // 1) 用 DocumentsContract.buildDocumentUriUsingTree 逐段下钻（一次 query 取全部子项）
    // 2) 返回 [{name, isDirectory, size, lastModified, mime, flags}]
    // 3) 单条失败只跳过该条，不要 catch 后返回部分结果（现有 FastDocumentFile.kt:65 的问题）
    result.success(listDirectory(treeUri, relPath))
}
"getFileDescriptorByPath" -> {
    val treeUri = call.argument<String>("treeUri")!!
    val relPath = call.argument<String>("path")!!
    val pfd = contentResolver.openFileDescriptor(resolveDocumentUri(treeUri, relPath), "r")
    result.success(mapOf("fd" to pfd!!.detachFd(), "size" to pfd.statSize))
}
```

配套 Dart 通道（两处都要加：`app/lib/util/native/channel/android_channel.dart` 与
`packages/localsend_isolates/lib/util/android_channel.dart` —— 仓库里 channel 定义有两份）。

同时补齐两个已知缺口（见 README §6.2）：

1. `MainActivity.kt:330` 的 `ACTION_OPEN_DOCUMENT_TREE` 要加 `FLAG_GRANT_WRITE_URI_PERMISSION`；
2. 删除共享根时调 `releasePersistableUriPermission`，启动时用 `contentResolver.persistedUriPermissions` 校验。

### 1.8 启动服务端时打开文件浏览

`app/lib/provider/network/server/server_provider.dart` 的 `dispatchTakeResult(IsolateHttpServerStartAction(...))` 调用里，
把设置项透传下去（`HttpServerStartTask` → `startServer()` → `start_server(...)`）：

```dart
    browser: ref.read(settingsProvider).fileBrowserEnabled
        ? FileBrowserParams(
            enabled: true,
            writable: ref.read(settingsProvider).fileBrowserWritable,
            maxUploadSize: null,
            ticketTtlSeconds: BigInt.from(60),
          )
        : null,
```

> `u64` 在 FRB 里映射成 `BigInt`；`Option<u64>` 就是 `BigInt?`。
>
> 运行中改设置不需要重启服务端：`ref.read(serverProvider.notifier)` 里拿到 `RsHttpServer` 后调
> `setFileBrowser(params)`（对应 Rust 的 `RsHttpServer::set_file_browser`），传 `null` 即关闭。

---

## 2. 客户端（浏览方）改动

### 2.1 `packages/localsend_isolates/lib/src/isolate/child/fs_isolate.dart`（新）

```dart
sealed class BaseFsTask {}

class FsInfoTask implements BaseFsTask {
  final Device device;
  final int? timeoutMs;   // 未验证对端必须有超时
  FsInfoTask({required this.device, this.timeoutMs});
}

class FsListTask implements BaseFsTask {
  final Device device;
  final FsListRequest request;
  final int? timeoutMs;
  FsListTask({required this.device, required this.request, this.timeoutMs});
}

class FsDownloadTask implements BaseFsTask {
  final Device device;
  final FsDownloadRequest request;
  final String savePath;
  FsDownloadTask({required this.device, required this.request, required this.savePath});
}

sealed class FsEvent {}

class FsInfoEvent extends FsEvent { final FsInfoResponse info; FsInfoEvent(this.info); }
class FsListEvent extends FsEvent { final FsListResponse list; FsListEvent(this.list); }
class FsDownloadProgressEvent extends FsEvent { final double progress; FsDownloadProgressEvent(this.progress); }
class FsDownloadDoneEvent extends FsEvent { final String path; FsDownloadDoneEvent(this.path); }
class FsFailedEvent extends FsEvent { final String error; FsFailedEvent(this.error); }

Future<void> setupFsIsolate(
  Stream<SendToIsolateData<IsolateTask<BaseFsTask>>> receiveFromMain,
  void Function(IsolateTaskStreamResult<FsEvent>) sendToMain,
  InitialData initialData,
) async {
  await setupChildIsolateHelper(
    debugLabel: 'FsIsolate',
    receiveFromMain: receiveFromMain,
    sendToMain: sendToMain,
    initialData: initialData,
    handler: (ref, task) async {
      // pinnedTo 在 TLS 握手期校验对端证书；浏览不可达设备务必带 timeoutMs。
      final client = ref.read(httpProvider).pinnedTo(task.data.device.fingerprint, timeoutMs: 20000);
      final device = task.data.device;
      try {
        switch (task.data) {
          case FsInfoTask():
            final info = await client.info(
              protocol: device.getProtocolType(),
              ip: device.ip!,
              port: device.port,
            );
            sendToMain(IsolateTaskStreamResult.event(id: task.id, data: FsInfoEvent(info)));
          case FsListTask(:final request):
            final list = await client.list(
              protocol: device.getProtocolType(),
              ip: device.ip!,
              port: device.port,
              request: request,
            );
            sendToMain(IsolateTaskStreamResult.event(id: task.id, data: FsListEvent(list)));
          case FsDownloadTask(:final request, :final savePath):
            final ticket = await client.prepareDownload(
              protocol: device.getProtocolType(),
              ip: device.ip!,
              port: device.port,
              request: request,
            );
            final cancel = createCancellationToken();
            await for (final event in client.download(
              ticket: ticket,
              protocol: device.getProtocolType(),
              ip: device.ip!,
              port: device.port,
              range: null,
              path: savePath,
              fileDescriptor: null,
              cancelToken: cancel,
            )) {
              switch (event) {
                case RsFsDownloadEvent_Progress(:final progress):
                  sendToMain(IsolateTaskStreamResult.event(
                      id: task.id, data: FsDownloadProgressEvent(progress.toDouble())));
                case RsFsDownloadEvent_Failed(:final error):
                  throw error;
              }
            }
            sendToMain(IsolateTaskStreamResult.event(id: task.id, data: FsDownloadDoneEvent(savePath)));
        }
      } catch (e) {
        sendToMain(IsolateTaskStreamResult.event(id: task.id, data: FsFailedEvent(e.humanErrorMessage)));
      }
      sendToMain(IsolateTaskStreamResult.done(id: task.id));
    },
  );
}
```

### 2.2 `packages/localsend_isolates/lib/src/isolate/parent/parent_isolate_provider.dart`

三个位置（照现有 `upload`/`server` connector 的写法）：

```dart
  final IsolateConnector<IsolateTaskStreamResult<FsEvent>,
      SendToIsolateData<IsolateTask<BaseFsTask>>>? fs;   // 字段
  // 构造函数：required this.fs
  // initial()：fs: null
  // IsolateSetupAction.reduce()：
  final fs = await TypedIsolates.startIsolate<...>(task: setupFsIsolate, param: ...);
  // copyWith：fs: fs
  // IsolateDisposeAction：state.fs?.isolate.kill();
```

改完 `ParentIsolateState` 必须跑 `fvm dart run build_runner build` 重生成 `parent_isolate_provider.mapper.dart`。

### 2.3 `packages/localsend_isolates/lib/src/isolate/parent/actions.dart`

```dart
class IsolateFsListAction extends ReduxActionWithResult<IsolateController, ParentIsolateState, Stream<FsEvent>> {
  final Device device;
  final FsListRequest request;

  IsolateFsListAction({required this.device, required this.request});

  @override
  (ParentIsolateState, Stream<FsEvent>) reduce() {
    final connection = state.fs;
    if (connection == null) {
      throw StateError('fs is not initialized');
    }
    return (
      state,
      connection.sendWrappedTaskAndListenStream(task: FsListTask(device: device, request: request)),
    );
  }
}
// 同理：IsolateFsInfoAction / IsolateFsDownloadAction / IsolateHttpServerFsRespondAction
```

### 2.4 `app/lib/provider/network/remote_fs_provider.dart`（新）

```dart
final remoteFsProvider =
    ReduxProvider<RemoteFsService, Map<String, RemoteFsState>>((ref) {
  return RemoteFsService(isolateController: ref.notifier(parentIsolateProvider));
});
```

状态按设备指纹索引（可同时浏览多台设备）：

```dart
class RemoteFsState {
  final FsInfoResponse? info;
  final String rootId;
  final String path;          // 当前目录（root 相对）
  final List<FsEntry> entries;
  final bool loading;
  final String? error;
}
```

### 2.5 `app/lib/pages/remote_files_page.dart`（新）

结构见 README §9：`AppBar`（设备名 + 当前路径）+ 根选择器 + 面包屑 + 列表 + 下拉刷新 + 加载更多。
条目点击：目录 → `OpenFsDirectoryAction`，文件 → `DownloadFsFileAction`（保存到默认下载目录并提示）。

### 2.6 `app/lib/pages/device_details_page.dart`（`:78-101`）

该 `Row` 已经有两个 120 宽按钮，第三个会挤。改成 `Wrap` 并加入口：

```dart
            Wrap(
              spacing: 20,
              alignment: WrapAlignment.center,
              children: [
                BigButton(icon: Icons.qr_code, label: ..., width: 120, onTap: ...),
                BigButton(icon: Icons.security, label: ..., width: 120, onTap: ...),
                if (favoriteEntry != null && fsAvailable)
                  BigButton(
                    icon: Icons.folder_open,
                    label: t.remoteFiles.title,   // i18n
                    filled: false,
                    width: 120,
                    onTap: () async => await context.push(() => RemoteFilesPage(device: device)),
                  ),
              ],
            ),
```

`favoriteEntry` 已在 `:69` 取好；`fsAvailable` 由一次 `fs/info` 探活（失败即隐藏入口）。

---

## 3. i18n

`app/assets/i18n/_missing_translations_en.json` 与 `en.json` 里加一组键（`app/test/unit/i18n_test.dart` 会校验 locale 集合）：

```json
{
  "remoteFiles": {
    "title": "Browse files",
    "roots": "Shared folders",
    "empty": "This folder is empty",
    "denied": "This device does not share files with you",
    "notEnabled": "The device has not enabled file sharing",
    "download": "Download",
    "upload": "Upload here",
    "newFolder": "New folder",
    "deleteConfirm": "Delete {name}?",
    "conflict": "An item with this name already exists"
  }
}
```

生成：`cd app && fvm dart run slang`。

---

## 4. 测试建议

| 层 | 用例 |
| --- | --- |
| Rust `core`（已有单测，`server/fs.rs` 底部） | 路径穿越、Windows 保留名、Range 边界、令牌常量时间比较、root id 校验 |
| Rust 集成（`packages/core/tests/fs_server.rs`，待补） | 起服务 + `set_file_browser` + 一个假应用线程应答；覆盖：无证书 403、非收藏 403、正常 list、下载 206、令牌复用 403、限流 429 |
| Dart 单元 | `FsAccessPolicy`（白名单/权限）、`LocalFsRoot._resolve`（`..`、符号链接、UNC、大小写） |
| Dart widget | `RemoteFilesPage` 空态/错误态/分页 |

Rust 集成测试骨架（与 `tests/v2_server.rs` 同构）：

```rust
// 1) 生成双方证书
let server_id = localsend::crypto::cert::generate_self_signed().unwrap();
let client_id = localsend::crypto::cert::generate_self_signed().unwrap();
// 2) start_with_port(...)，然后 handle.set_file_browser(Some(FileBrowserConfig { writable: true, ..Default::default() }))
// 3) 起一个 task 消费 ServerEventV2::FsRequest 并回答
// 4) 用 LsFsClient::try_new(.., Some(server_id.fingerprint), ..) 发请求断言
```

---

## 5. 顺序建议

1. §0 codegen → `cargo check`（修 mirror 的小问题）。
2. §1.1–1.4（服务端事件链先跑通，先返回 `Denied` 也能编译）。
3. §1.5–1.7（真正的文件系统访问，先只做 Windows `local` 根）。
4. §2（客户端浏览 + 页面）。
5. §2.6 + i18n（入口与文案）。
6. Android SAF（可与 3-5 并行，风险最高，建议最后接）。
