import 'dart:io';

import 'package:localsend_app/model/persistence/fs_share_config.dart';
import 'package:localsend_app/provider/favorites_provider.dart';
import 'package:localsend_app/provider/fs_share_provider.dart';
import 'package:localsend_isolates/isolate.dart';
import 'package:localsend_isolates/rust/api/fs.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:refena_flutter/refena_flutter.dart';

final _logger = Logger('FsController');

/// Serves the remote file browser of this device.
///
/// A peer may only browse when
/// - the user enabled file sharing ([fsShareProvider]),
/// - the peer is a favorite device (matched by the fingerprint of its client
///   certificate, which Rust verified during the mTLS handshake),
/// - and the requested path stays inside one of the shared directories.
///
/// Reading is always allowed for a shared root; writing (upload, mkdir,
/// rename, move, copy, delete) additionally requires the user to enable
/// "allow writing" and a root that is not read-only.
class FsController {
  final Ref ref;

  FsController(this.ref);

  Future<void> onFsRequest(HttpServerFsRequestEvent event) async {
    final config = ref.read(fsShareProvider);
    final response = await _handle(event, config);

    ref
        .redux(parentIsolateProvider)
        .dispatch(IsolateHttpServerFsRespondAction(requestId: event.requestId, response: response));
  }

  Future<FsResponse> _handle(HttpServerFsRequestEvent event, FsShareConfig config) async {
    if (!config.enabled) {
      return const FsResponse.denied();
    }

    // Anonymous peers (no client certificate) are never trusted.
    final fingerprint = event.senderFingerprint;
    if (fingerprint == null) {
      return const FsResponse.denied();
    }

    if (!ref.read(favoritesProvider).any((favorite) => favorite.fingerprint == fingerprint)) {
      _logger.info('Denying file browser request from ${event.ip}: not a favorite device');
      return const FsResponse.denied();
    }

    try {
      return await switch (event.request) {
        FsRequestPayload_Info() => _info(config),
        FsRequestPayload_List(:final request) => _list(config, request),
        FsRequestPayload_Stat(:final request) => _stat(config, request),
        FsRequestPayload_Read(:final request) => _read(config, request),
        FsRequestPayload_UploadPlan(:final request) => _uploadPlan(config, request),
        FsRequestPayload_UploadWrite(:final request) => _uploadWrite(config, request),
        FsRequestPayload_Op(:final request) => _op(config, request),
      };
    } on _FsException catch (e) {
      return FsResponse.error(error: FsError(status: e.status, message: e.message));
    } catch (e) {
      // Never leak local paths in the error message.
      _logger.warning('File browser request failed', e);
      return FsResponse.error(error: FsError(status: 500, message: 'Request failed'));
    }
  }

  List<String> _features(FsShareConfig config) => [
    'info',
    'list',
    'stat',
    'download',
    if (config.writable) ...['upload', 'op'],
  ];

  FsResponse _info(FsShareConfig config) {
    return FsResponse.info(
      info: FsInfoResponse(
        apiVersion: 1,
        writable: config.writable,
        roots: [
          for (final root in config.roots)
            FsRoot(id: root.id, label: root.label, kind: FsRootKind.local, readOnly: root.readOnly || !config.writable),
        ],
        maxUploadSize: null,
        features: _features(config),
      ),
    );
  }

  Future<FsResponse> _list(FsShareConfig config, FsListRequest request) async {
    final root = _root(config, request.root);
    final directory = Directory(_absolute(root, request.path));

    final entries = <FsEntry>[];
    await for (final entity in directory.list(followLinks: false)) {
      try {
        final stat = await entity.stat();
        final isDirectory = stat.type == FileSystemEntityType.directory;
        final isLink = stat.type == FileSystemEntityType.link;
        if (isLink) {
          // Symlinks and Windows junctions may point outside the shared root,
          // so they are not offered.
          continue;
        }

        entries.add(
          FsEntry(
            name: p.basename(entity.path),
            path: _relative(root, entity.path),
            kind: isDirectory ? FsEntryKind.directory : FsEntryKind.file,
            size: BigInt.from(isDirectory ? 0 : stat.size),
            modified: stat.modified.toUtc().toIso8601String(),
            mime: isDirectory ? null : _mimeType(entity.path),
            readOnly: !_isWritable(config, root),
          ),
        );
      } catch (_) {
        // A single unreadable entry must not fail the whole listing.
        continue;
      }
    }

    entries.sort((a, b) {
      if (request.directoriesFirst) {
        final aDir = a.kind == FsEntryKind.directory;
        final bDir = b.kind == FsEntryKind.directory;
        if (aDir != bDir) {
          return aDir ? -1 : 1;
        }
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    final offset = request.offset;
    final page = entries.skip(offset).take(request.limit).toList();
    final next = offset + page.length < entries.length ? offset + page.length : null;

    return FsResponse.list(list: FsListResponse(entries: page, nextOffset: next, total: entries.length));
  }

  Future<FsResponse> _stat(FsShareConfig config, FsStatRequest request) async {
    final root = _root(config, request.root);
    final path = _absolute(root, request.path);
    final stat = await FileStat.stat(path);
    if (stat.type == FileSystemEntityType.notFound) {
      return FsResponse.error(error: const FsError(status: 404, message: 'Not found'));
    }

    final isDirectory = stat.type == FileSystemEntityType.directory;
    return FsResponse.stat(
      stat: FsStatResponse(
        entry: FsEntry(
          name: request.path.isEmpty ? root.label : p.basename(path),
          path: _relative(root, path),
          kind: isDirectory ? FsEntryKind.directory : FsEntryKind.file,
          size: BigInt.from(isDirectory ? 0 : stat.size),
          modified: stat.modified.toUtc().toIso8601String(),
          mime: isDirectory ? null : _mimeType(path),
          readOnly: !_isWritable(config, root),
        ),
      ),
    );
  }

  Future<FsResponse> _read(FsShareConfig config, FsDownloadRequest request) async {
    final root = _root(config, request.root);
    final path = _absolute(root, request.path);

    // Resolve symlinks so a link inside the shared directory cannot be used to
    // read a file outside of it.
    final resolved = await File(path).resolveSymbolicLinks();
    final resolvedRoot = await Directory(_absolute(root, '')).resolveSymbolicLinks();
    if (!p.equals(resolved, resolvedRoot) && !p.isWithin(resolvedRoot, resolved)) {
      throw const _FsException(403, 'Path outside the shared directory');
    }

    final stat = await File(resolved).stat();
    if (stat.type != FileSystemEntityType.file) {
      throw const _FsException(400, 'Not a file');
    }

    return FsResponse.download(
      source: FsContentSource(
        path: resolved,
        fileDescriptor: null,
        size: BigInt.from(stat.size),
        entry: FsEntry(
          name: p.basename(resolved),
          path: _relative(root, path),
          kind: FsEntryKind.file,
          size: BigInt.from(stat.size),
          modified: stat.modified.toUtc().toIso8601String(),
          mime: _mimeType(resolved),
          readOnly: !_isWritable(config, root),
        ),
        mime: _mimeType(resolved),
        etag: null,
      ),
    );
  }

  /// Validates an announced upload and creates the target directory.
  Future<FsResponse> _uploadPlan(FsShareConfig config, FsUploadRequest request) async {
    final root = _writableRoot(config, request.root);
    final directory = Directory(_absolute(root, request.path));
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }

    final target = File(_absolute(root, _join(request.path, request.fileName)));
    if (await target.exists() && !request.overwrite) {
      throw const _FsException(409, 'An item with this name already exists');
    }

    return const FsResponse.done();
  }

  /// Answers where the body of a validated upload is written to.
  Future<FsResponse> _uploadWrite(FsShareConfig config, FsUploadRequest request) async {
    final root = _writableRoot(config, request.root);
    final directory = Directory(_absolute(root, request.path));
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }

    final name = request.fileName;
    if (name.isEmpty || name.contains('/') || name.contains('\\') || name == '.' || name == '..') {
      throw const _FsException(400, 'Invalid file name');
    }

    final relative = _join(request.path, name);
    final target = _absolute(root, relative);

    return FsResponse.uploadTarget(
      target: FsUploadTarget(
        path: target,
        fileDescriptor: null,
        entry: FsEntry(
          name: name,
          path: relative,
          kind: FsEntryKind.file,
          size: request.size,
          readOnly: false,
        ),
      ),
    );
  }

  Future<FsResponse> _op(FsShareConfig config, FsOpRequest request) async {
    switch (request) {
      case FsOpRequest_Mkdir(:final root, :final path):
        final sharedRoot = _writableRoot(config, root);
        final directory = Directory(_absolute(sharedRoot, path));
        if (await directory.exists()) {
          throw const _FsException(409, 'An item with this name already exists');
        }
        await directory.create(recursive: false);
        return const FsResponse.done();

      case FsOpRequest_Remove(:final root, :final path, :final recursive):
        final sharedRoot = _writableRoot(config, root);
        if (path.isEmpty) {
          throw const _FsException(403, 'The shared root itself cannot be removed');
        }
        final absolute = _absolute(sharedRoot, path);
        final directory = Directory(absolute);
        if (await directory.exists()) {
          if (!recursive) {
            await directory.delete();
          } else {
            await directory.delete(recursive: true);
          }
        } else {
          final file = File(absolute);
          if (!await file.exists()) {
            throw const _FsException(404, 'Not found');
          }
          await file.delete();
        }
        return const FsResponse.done();

      case FsOpRequest_Move(:final root, :final from, :final to, :final overwrite):
        final sharedRoot = _writableRoot(config, root);
        if (from.isEmpty || to.isEmpty) {
          throw const _FsException(403, 'The shared root itself cannot be moved');
        }
        await _moveEntry(sharedRoot, from, to, overwrite);
        return const FsResponse.done();

      case FsOpRequest_Copy(:final root, :final from, :final to, :final overwrite):
        final sharedRoot = _writableRoot(config, root);
        if (from.isEmpty) {
          throw const _FsException(403, 'The shared root itself cannot be copied');
        }
        await _copyEntry(sharedRoot, from, to, overwrite);
        return const FsResponse.done();
    }
  }

  Future<void> _moveEntry(FsShareRoot root, String from, String to, bool overwrite) async {
    final source = _absolute(root, from);
    final target = _absolute(root, to);
    final sourceStat = await FileStat.stat(source);
    if (sourceStat.type == FileSystemEntityType.notFound) {
      throw const _FsException(404, 'Not found');
    }

    final targetStat = await FileStat.stat(target);
    if (targetStat.type != FileSystemEntityType.notFound) {
      if (!overwrite) {
        throw const _FsException(409, 'An item with this name already exists');
      }
      await _deletePath(target);
    }

    await Directory(p.dirname(target)).create(recursive: true);
    if (sourceStat.type == FileSystemEntityType.directory) {
      await Directory(source).rename(target);
    } else {
      await File(source).rename(target);
    }
  }

  Future<void> _copyEntry(FsShareRoot root, String from, String to, bool overwrite) async {
    final source = _absolute(root, from);
    final target = _absolute(root, to);
    final sourceStat = await FileStat.stat(source);
    if (sourceStat.type == FileSystemEntityType.notFound) {
      throw const _FsException(404, 'Not found');
    }

    if (p.equals(source, target)) {
      throw const _FsException(400, 'Source and target are the same');
    }
    if (p.isWithin(source, target)) {
      throw const _FsException(400, 'A directory cannot be copied into itself');
    }

    final targetStat = await FileStat.stat(target);
    if (targetStat.type != FileSystemEntityType.notFound) {
      if (!overwrite) {
        throw const _FsException(409, 'An item with this name already exists');
      }
      await _deletePath(target);
    }

    await Directory(p.dirname(target)).create(recursive: true);
    if (sourceStat.type == FileSystemEntityType.directory) {
      await _copyDirectory(Directory(source), Directory(target));
    } else {
      await File(source).copy(target);
    }
  }

  Future<void> _copyDirectory(Directory source, Directory target) async {
    await target.create(recursive: true);
    await for (final entity in source.list(followLinks: false)) {
      final name = p.basename(entity.path);
      final destination = p.join(target.path, name);
      if (entity is Directory) {
        await _copyDirectory(entity, Directory(destination));
      } else if (entity is File) {
        await entity.copy(destination);
      }
    }
  }

  Future<void> _deletePath(String path) async {
    final directory = Directory(path);
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    } else {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  FsShareRoot _root(FsShareConfig config, String rootId) {
    for (final root in config.roots) {
      if (root.id == rootId) {
        return root;
      }
    }
    throw const _FsException(403, 'Unknown shared directory');
  }

  /// The root to write to: sharing must allow writing and the root itself must
  /// not be read-only.
  FsShareRoot _writableRoot(FsShareConfig config, String rootId) {
    final root = _root(config, rootId);
    if (!_isWritable(config, root)) {
      throw const _FsException(403, 'This directory is shared read-only');
    }
    return root;
  }

  bool _isWritable(FsShareConfig config, FsShareRoot root) => config.writable && !root.readOnly;

  /// Joins [relativePath] to the shared root and rejects anything that would
  /// leave it.
  String _absolute(FsShareRoot root, String relativePath) {
    final base = p.normalize(p.absolute(root.path));
    if (relativePath.isEmpty) {
      return base;
    }
    for (final segment in relativePath.split('/')) {
      if (segment.isEmpty || segment == '.' || segment == '..') {
        throw const _FsException(400, 'Invalid path');
      }
    }
    final target = p.normalize(p.joinAll([base, ...relativePath.split('/')]));
    if (!p.equals(target, base) && !p.isWithin(base, target)) {
      throw const _FsException(403, 'Path outside the shared directory');
    }
    return target;
  }

  String _relative(FsShareRoot root, String absolutePath) {
    final base = p.normalize(p.absolute(root.path));
    return p.relative(absolutePath, from: base).replaceAll('\\', '/');
  }

  String _join(String directory, String name) => directory.isEmpty ? name : '$directory/$name';

  String? _mimeType(String path) {
    final extension = p.extension(path).toLowerCase();
    return switch (extension) {
      '.jpg' || '.jpeg' => 'image/jpeg',
      '.png' => 'image/png',
      '.gif' => 'image/gif',
      '.webp' => 'image/webp',
      '.bmp' => 'image/bmp',
      '.svg' => 'image/svg+xml',
      '.mp4' => 'video/mp4',
      '.webm' => 'video/webm',
      '.mkv' => 'video/x-matroska',
      '.mov' => 'video/quicktime',
      '.mp3' => 'audio/mpeg',
      '.m4a' => 'audio/mp4',
      '.flac' => 'audio/flac',
      '.wav' => 'audio/wav',
      '.pdf' => 'application/pdf',
      '.json' => 'application/json',
      '.txt' || '.md' || '.log' => 'text/plain',
      '.zip' => 'application/zip',
      '.apk' => 'application/vnd.android.package-archive',
      _ => null,
    };
  }
}

class _FsException implements Exception {
  final int status;
  final String message;

  const _FsException(this.status, this.message);
}
