import 'dart:io';

import 'package:localsend_app/provider/http_provider.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/rust/api/cancel.dart' show createCancellationToken;
import 'package:localsend_isolates/rust/api/fs.dart';
import 'package:localsend_isolates/rust/api/model.dart' show ProtocolType;
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:refena_flutter/refena_flutter.dart';

final _logger = Logger('RemoteFs');

/// How many entries a single `list` request asks for while walking a tree.
const _listPageSize = 2000;

/// Upper bound of directory levels walked, so a malformed (or cyclic) tree
/// cannot keep the app busy forever.
const _maxDepth = 64;

/// Browsing state of one remote device.
class RemoteFsState {
  final FsInfoResponse? info;
  final String? rootId;
  final String path;
  final List<FsEntry> entries;
  final bool loading;
  final String? error;
  final int? total;

  /// What a running transfer is doing right now, e.g. "下载 3/12：photo.jpg".
  /// `null` when nothing runs.
  final String? busy;

  const RemoteFsState({
    this.info,
    this.rootId,
    this.path = '',
    this.entries = const [],
    this.loading = false,
    this.error,
    this.total,
    this.busy,
  });

  static const empty = RemoteFsState();

  RemoteFsState copyWith({
    FsInfoResponse? info,
    String? rootId,
    String? path,
    List<FsEntry>? entries,
    bool? loading,
    String? error,
    int? total,
    String? busy,
    bool clearBusy = false,
  }) => RemoteFsState(
    info: info ?? this.info,
    rootId: rootId ?? this.rootId,
    path: path ?? this.path,
    entries: entries ?? this.entries,
    loading: loading ?? this.loading,
    error: error,
    total: total ?? this.total,
    busy: clearBusy ? null : (busy ?? this.busy),
  );

  /// The root currently browsed, when the peer announced it.
  FsRoot? get root {
    final roots = info?.roots ?? const <FsRoot>[];
    for (final root in roots) {
      if (root.id == rootId) {
        return root;
      }
    }
    return roots.isEmpty ? null : roots.first;
  }
}

/// Browses the shared directories of a favorite device.
///
/// State is keyed by the device fingerprint, so several devices can be browsed
/// at the same time.
final remoteFsProvider = NotifierProvider<RemoteFsService, Map<String, RemoteFsState>>((ref) {
  return RemoteFsService();
});

class RemoteFsService extends Notifier<Map<String, RemoteFsState>> {
  @override
  Map<String, RemoteFsState> init() => {};

  RemoteFsState? stateOf(Device device) => state[device.fingerprint];

  /// Loads [path] of [rootId] (or the first shared root) of [device].
  Future<void> open(Device device, {String? rootId, String? path}) async {
    final key = device.fingerprint;
    final previous = state[key] ?? RemoteFsState.empty;
    _set(key, previous.copyWith(loading: true));

    try {
      final client = ref.read(httpProvider).fsClientTo(key);
      final protocol = _protocol(device);
      // Always re-read the capabilities: the peer may enable or revoke writing
      // while this page is open, and a cached answer would keep the write
      // actions hidden forever.
      final info = await client.info(protocol: protocol, ip: device.ip!, port: device.port);

      final targetRoot = rootId ?? previous.rootId ?? (info.roots.isEmpty ? null : info.roots.first.id);
      if (targetRoot == null) {
        _set(key, RemoteFsState(info: info, loading: false, error: '对端没有共享任何目录'));
        return;
      }

      final targetPath = path ?? (rootId != null && rootId != previous.rootId ? '' : previous.path);
      final list = await client.list(
        protocol: protocol,
        ip: device.ip!,
        port: device.port,
        request: FsListRequest(
          root: targetRoot,
          path: targetPath,
          offset: 0,
          limit: 500,
          sort: FsSort.name,
          directoriesFirst: true,
          includeHidden: false,
        ),
      );

      _set(
        key,
        RemoteFsState(
          info: info,
          rootId: targetRoot,
          path: targetPath,
          entries: list.entries,
          loading: false,
          total: list.total,
        ),
      );
    } catch (e) {
      _logger.warning('Failed to list ${device.alias}', e);
      _set(key, previous.copyWith(loading: false, error: _describe(e)));
    }
  }

  /// Whether the peer allows writing in the directory currently shown.
  bool canWrite(Device device) {
    final current = stateOf(device);
    final info = current?.info;
    final root = current?.root;
    if (current == null || info == null || root == null) {
      return false;
    }
    return info.writable && !root.readOnly;
  }

  // --- downloads -----------------------------------------------------------

  /// Downloads a single file into [directory] and returns the saved path.
  Future<String?> download(Device device, FsEntry entry, String directory) async {
    final client = _client(device);
    final rootId = _rootId(device);
    final localPath = _uniquePath(directory, entry.name);
    await _downloadFile(client, device, rootId, entry, localPath);
    return localPath;
  }

  /// Downloads [entries] (files and whole folders) into [directory].
  ///
  /// The structure below each folder is recreated locally.
  Future<void> downloadEntries(Device device, List<FsEntry> entries, String destination) async {
    final client = _client(device);
    final rootId = _rootId(device);
    final total = entries.length;

    await Directory(destination).create(recursive: true);

    for (var index = 0; index < entries.length; index++) {
      final entry = entries[index];
      _busy(device, '下载 ${index + 1}/$total：${entry.name}');
      if (entry.kind == FsEntryKind.directory) {
        await _downloadDirectory(
          client,
          device,
          rootId,
          entry,
          p.join(destination, entry.name),
          0,
        );
      } else {
        await _downloadFile(client, device, rootId, entry, _uniquePath(destination, entry.name));
      }
    }

    _busy(device, null);
  }

  Future<void> _downloadDirectory(
    RsFsClient client,
    Device device,
    String rootId,
    FsEntry directory,
    String localDirectory,
    int depth,
  ) async {
    if (depth > _maxDepth) {
      throw StateError('目录层级过深');
    }

    await Directory(localDirectory).create(recursive: true);
    final entries = await _listAll(client, device, rootId, directory.path);

    for (final entry in entries) {
      if (entry.kind == FsEntryKind.directory) {
        await _downloadDirectory(client, device, rootId, entry, p.join(localDirectory, entry.name), depth + 1);
      } else {
        _busy(device, '下载：${entry.name}');
        await _downloadFile(client, device, rootId, entry, _uniquePath(localDirectory, entry.name));
      }
    }
  }

  Future<void> _downloadFile(RsFsClient client, Device device, String rootId, FsEntry entry, String savePath) async {
    final ticket = await client.prepareDownload(
      protocol: _protocol(device),
      ip: device.ip!,
      port: device.port,
      request: FsDownloadRequest(root: rootId, path: entry.path),
    );

    await for (final event in client.download(
      protocol: _protocol(device),
      ip: device.ip!,
      port: device.port,
      ticket: ticket,
      path: savePath,
      cancelToken: createCancellationToken(),
    )) {
      if (event is RsFsDownloadEvent_Failed) {
        throw event.error;
      }
    }
  }

  // --- uploads -------------------------------------------------------------

  /// Uploads [files] into the directory currently shown (or [directory]).
  Future<void> uploadFiles(Device device, List<File> files, {String? directory}) async {
    final client = _client(device);
    final rootId = _rootId(device);
    final target = directory ?? stateOf(device)?.path ?? '';

    for (var index = 0; index < files.length; index++) {
      final file = files[index];
      _busy(device, '上传 ${index + 1}/${files.length}：${p.basename(file.path)}');
      await _uploadFile(client, device, rootId, file, target);
    }

    _busy(device, null);
    await open(device, rootId: rootId, path: target);
  }

  /// Uploads a local directory (recursively) into the directory currently
  /// shown. The folder itself is created on the peer.
  Future<void> uploadFolder(Device device, String sourceDirectory, {String? directory}) async {
    final client = _client(device);
    final rootId = _rootId(device);
    final target = directory ?? stateOf(device)?.path ?? '';
    final folderName = p.basename(sourceDirectory);
    final remoteRoot = target.isEmpty ? folderName : '$target/$folderName';

    await _walkUpload(client, device, rootId, Directory(sourceDirectory), remoteRoot, 0);

    _busy(device, null);
    await open(device, rootId: rootId, path: target);
  }

  Future<void> _walkUpload(
    RsFsClient client,
    Device device,
    String rootId,
    Directory localDirectory,
    String remoteDirectory,
    int depth,
  ) async {
    if (depth > _maxDepth) {
      throw StateError('目录层级过深');
    }

    await _mkdir(client, device, rootId, remoteDirectory);
    final entities = await localDirectory.list(followLinks: false).toList();

    for (final entity in entities) {
      final name = p.basename(entity.path);
      final remote = '$remoteDirectory/$name';
      if (entity is Directory) {
        await _walkUpload(client, device, rootId, entity, remote, depth + 1);
      } else if (entity is File) {
        _busy(device, '上传：$name');
        await _uploadFile(client, device, rootId, entity, remoteDirectory);
      }
    }
  }

  Future<void> _mkdir(RsFsClient client, Device device, String rootId, String path) async {
    try {
      await client.op(
        protocol: _protocol(device),
        ip: device.ip!,
        port: device.port,
        request: FsOpRequest.mkdir(root: rootId, path: path),
      );
    } on RsFsClientError_StatusCode catch (e) {
      // 409: the folder already exists, which is fine while walking a tree.
      if (e.status != 409) {
        rethrow;
      }
    }
  }

  Future<void> _uploadFile(RsFsClient client, Device device, String rootId, File file, String remoteDirectory) async {
    final size = await file.length();
    final ticket = await client.prepareUpload(
      protocol: _protocol(device),
      ip: device.ip!,
      port: device.port,
      request: FsUploadRequest(
        root: rootId,
        path: remoteDirectory,
        fileName: p.basename(file.path),
        size: BigInt.from(size),
        overwrite: true,
        sha256: null,
      ),
    );

    await for (final event in client.upload(
      protocol: _protocol(device),
      ip: device.ip!,
      port: device.port,
      ticket: ticket,
      path: file.path,
      contentLength: BigInt.from(size),
      cancelToken: createCancellationToken(),
    )) {
      if (event is RsFsUploadEvent_Failed) {
        throw event.error;
      }
    }
  }

  // --- mutations -----------------------------------------------------------

  /// Renames [entry] inside the directory currently shown.
  Future<void> rename(Device device, FsEntry entry, String newName) async {
    final client = _client(device);
    final rootId = _rootId(device);
    if (newName.isEmpty || newName.contains('/') || newName.contains('\\')) {
      throw const FormatException('名称不能包含 / 或 \\');
    }

    final parent = entry.path.contains('/') ? entry.path.substring(0, entry.path.lastIndexOf('/')) : '';
    final target = parent.isEmpty ? newName : '$parent/$newName';

    await client.op(
      protocol: _protocol(device),
      ip: device.ip!,
      port: device.port,
      request: FsOpRequest.move(root: rootId, from: entry.path, to: target, overwrite: false),
    );

    await open(device, rootId: rootId, path: stateOf(device)?.path ?? '');
  }

  /// Deletes [entry] (directories recursively).
  Future<void> delete(Device device, FsEntry entry) async {
    await deleteEntries(device, [entry]);
  }

  /// Deletes [entries] (directories recursively) and refreshes the listing once.
  Future<void> deleteEntries(Device device, List<FsEntry> entries) async {
    final client = _client(device);
    final rootId = _rootId(device);

    for (final entry in entries) {
      _busy(device, '删除：${entry.name}');
      await client.op(
        protocol: _protocol(device),
        ip: device.ip!,
        port: device.port,
        request: FsOpRequest.remove(root: rootId, path: entry.path, recursive: true),
      );
    }

    _busy(device, null);
    await open(device, rootId: rootId, path: stateOf(device)?.path ?? '');
  }

  /// Creates a directory inside [directory] (defaults to the directory shown).
  Future<void> createFolder(Device device, String name, {String? directory}) async {
    final client = _client(device);
    final rootId = _rootId(device);
    if (name.isEmpty || name.contains('/') || name.contains('\\')) {
      throw const FormatException('名称不能包含 / 或 \\');
    }

    final parent = directory ?? stateOf(device)?.path ?? '';
    final path = parent.isEmpty ? name : '$parent/$name';
    await client.op(
      protocol: _protocol(device),
      ip: device.ip!,
      port: device.port,
      request: FsOpRequest.mkdir(root: rootId, path: path),
    );

    await open(device, rootId: rootId, path: parent);
  }

  // --- helpers -------------------------------------------------------------

  RsFsClient _client(Device device) => ref.read(httpProvider).fsClientTo(device.fingerprint);

  String _rootId(Device device) {
    final rootId = stateOf(device)?.rootId;
    if (rootId == null) {
      throw StateError('No root selected');
    }
    return rootId;
  }

  /// Reads a whole directory, paging through it.
  Future<List<FsEntry>> _listAll(RsFsClient client, Device device, String rootId, String path) async {
    final entries = <FsEntry>[];
    var offset = 0;
    while (true) {
      final page = await client.list(
        protocol: _protocol(device),
        ip: device.ip!,
        port: device.port,
        request: FsListRequest(
          root: rootId,
          path: path,
          offset: offset,
          limit: _listPageSize,
          sort: FsSort.name,
          directoriesFirst: true,
          includeHidden: false,
        ),
      );
      entries.addAll(page.entries);
      final next = page.nextOffset;
      if (next == null || page.entries.isEmpty) {
        break;
      }
      offset = next;
    }
    return entries;
  }

  ProtocolType _protocol(Device device) => device.https ? ProtocolType.https : ProtocolType.http;

  /// Avoids overwriting an existing file of the same name.
  String _uniquePath(String directory, String fileName) {
    var candidate = p.join(directory, fileName);
    if (!File(candidate).existsSync()) {
      return candidate;
    }
    final stem = p.basenameWithoutExtension(fileName);
    final extension = p.extension(fileName);
    for (var i = 1; i < 1000; i++) {
      candidate = p.join(directory, '$stem ($i)$extension');
      if (!File(candidate).existsSync()) {
        return candidate;
      }
    }
    return p.join(directory, '$stem-${DateTime.now().millisecondsSinceEpoch}$extension');
  }

  void _busy(Device device, String? label) {
    final key = device.fingerprint;
    final current = state[key];
    if (current == null) {
      return;
    }
    _set(key, current.copyWith(busy: label, clearBusy: label == null));
  }

  String _describe(Object error) {
    return switch (error) {
      RsFsClientError_StatusCode(:final status, :final message) => switch (status) {
        403 => '对端未授权这台设备（需要双方互相添加为收藏）',
        404 => '对端未开启文件共享',
        409 => '同名文件已存在',
        429 => '请求过于频繁，请稍后再试',
        504 => '对端没有响应',
        _ => message ?? '请求失败（$status）',
      },
      RsFsClientError_Unreachable() => '无法连接对端，可能不在同一网络',
      _ => error.toString(),
    };
  }

  void _set(String key, RemoteFsState value) {
    state = {...state, key: value};
  }
}
