import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:localsend_app/provider/network/remote_fs_provider.dart';
import 'package:localsend_app/util/native/channel/android_channel.dart';
import 'package:localsend_app/util/native/directories.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/util/ui/snackbar.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/rust/api/fs.dart';
import 'package:path_provider/path_provider.dart' as path_provider;
import 'package:refena_flutter/refena_flutter.dart';

/// Browses the shared directories of a favorite device, like a small network
/// drive: navigate folders, download single files or whole folders, upload
/// files and folders, create, rename and delete — single or multi-selected.
class RemoteFilesPage extends StatefulWidget {
  final Device device;

  const RemoteFilesPage({required this.device});

  @override
  State<RemoteFilesPage> createState() => _RemoteFilesPageState();
}

class _RemoteFilesPageState extends State<RemoteFilesPage> with Refena {
  /// Paths of the selected entries. Non-empty means "selection mode".
  final Set<String> _selected = {};

  bool _busy = false;

  bool get _selectionMode => _selected.isNotEmpty;

  @override
  void initState() {
    super.initState();
    ensureRef((ref) async {
      await ref.notifier(remoteFsProvider).open(widget.device);
    });
  }

  RemoteFsState get _state => ref.watch(remoteFsProvider)[widget.device.fingerprint] ?? RemoteFsState.empty;

  Future<void> _open({String? rootId, String? path}) async {
    setState(_selected.clear);
    await ref.notifier(remoteFsProvider).open(widget.device, rootId: rootId, path: path);
  }

  String _parentOf(String path) {
    final index = path.lastIndexOf('/');
    return index <= 0 ? '' : path.substring(0, index);
  }

  /// Where downloaded files are stored. On Android the shared "Download"
  /// directory is only writable with the "all files access" permission, so it
  /// falls back to the app directory.
  Future<String> _downloadDirectory() async {
    if (checkPlatform([TargetPlatform.android])) {
      if (await hasAllFilesAccessAndroid()) {
        return await getDefaultDestinationDirectory();
      }
      final documents = await path_provider.getApplicationDocumentsDirectory();
      return documents.path;
    }
    return getDefaultDestinationDirectory();
  }

  // --- transfers -----------------------------------------------------------

  Future<void> _downloadEntries(List<FsEntry> entries) async {
    if (entries.isEmpty || _busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final directory = await _downloadDirectory();
      await ref.notifier(remoteFsProvider).downloadEntries(widget.device, entries, directory);
      if (mounted) {
        context.showSnackBar('已保存到 $directory');
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar('下载失败：$e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _uploadFiles() async {
    if (_busy) {
      return;
    }
    final picked = await openFiles();
    if (picked.isEmpty || !mounted) {
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.notifier(remoteFsProvider).uploadFiles(widget.device, picked.map((file) => File(file.path)).toList());
      if (mounted) {
        context.showSnackBar('已上传 ${picked.length} 个文件');
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar('上传失败：$e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _uploadFolder() async {
    if (_busy) {
      return;
    }
    if (!checkPlatform([TargetPlatform.windows, TargetPlatform.linux, TargetPlatform.macOS])) {
      if (mounted) {
        context.showSnackBar('当前平台不支持选择整个文件夹上传，请用「上传文件」多选');
      }
      return;
    }

    final directory = await getDirectoryPath();
    if (directory == null || !mounted) {
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.notifier(remoteFsProvider).uploadFolder(widget.device, directory);
      if (mounted) {
        context.showSnackBar('已上传文件夹');
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar('上传失败：$e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _createFolder() async {
    final name = await _promptName(title: '新建文件夹', initial: '新建文件夹');
    if (name == null || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.notifier(remoteFsProvider).createFolder(widget.device, name);
    } catch (e) {
      if (mounted) {
        context.showSnackBar('创建失败：$e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _rename(FsEntry entry) async {
    final name = await _promptName(title: '重命名', initial: entry.name);
    if (name == null || name == entry.name || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.notifier(remoteFsProvider).rename(widget.device, entry, name);
    } catch (e) {
      if (mounted) {
        context.showSnackBar('重命名失败：$e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _deleteEntries(List<FsEntry> entries) async {
    if (entries.isEmpty) {
      return;
    }
    final label = entries.length == 1 ? '「${entries.first.name}」' : '选中的 ${entries.length} 项';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除'),
        content: Text('删除$label？文件夹会连同内容一起删除。'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('删除')),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.notifier(remoteFsProvider).deleteEntries(widget.device, entries);
      if (mounted) {
        setState(_selected.clear);
        context.showSnackBar('已删除 ${entries.length} 项');
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar('删除失败：$e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<String?> _promptName({required String title, required String initial}) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: '名称'),
          onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.of(context).pop(controller.text.trim()), child: const Text('确定')),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.isEmpty) {
      return null;
    }
    return result;
  }

  List<FsEntry> _selectedEntries() => [
    for (final entry in _state.entries)
      if (_selected.contains(entry.path)) entry,
  ];

  void _toggle(FsEntry entry) {
    setState(() {
      if (!_selected.remove(entry.path)) {
        _selected.add(entry.path);
      }
    });
  }

  // --- UI ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final roots = state.info?.roots ?? const <FsRoot>[];
    final canWrite = ref.notifier(remoteFsProvider).canWrite(widget.device);
    final entryCount = state.entries.length;
    final busyText = state.busy;

    return PopScope(
      // Inside a directory the back gesture goes up one level; in selection
      // mode it leaves the selection first.
      canPop: state.path.isEmpty && !_selectionMode,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        if (_selectionMode) {
          setState(_selected.clear);
          return;
        }
        if (state.path.isNotEmpty) {
          unawaited(_open(path: _parentOf(state.path)));
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _selectionMode ? IconButton(icon: const Icon(Icons.close), onPressed: () => setState(_selected.clear)) : null,
          title: _selectionMode
              ? Text('已选 ${_selected.length} 项')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.device.alias, style: const TextStyle(fontSize: 18)),
                    Text(
                      '${state.root?.label ?? ''}${state.path.isEmpty ? '' : ' / ${state.path}'}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
          actions: _selectionMode ? _selectionActions(canWrite) : _browseActions(roots, canWrite, state),
        ),
        body: ResponsiveListView(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
          children: [
            if (state.loading || _busy || busyText != null) const LinearProgressIndicator(),
            if (busyText != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Text(busyText, style: const TextStyle(fontSize: 12)),
              ),
            if (state.info != null && !canWrite)
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('对端当前为只读共享'),
                  subtitle: const Text('要上传、重命名或删除，请在对方设备上打开：设置 → 网络 → 文件共享 → 「允许对端写入」，然后点这里重新检查。'),
                  trailing: TextButton(
                    onPressed: state.loading ? null : () async => await _open(),
                    child: const Text('重新检查'),
                  ),
                ),
              ),
            if (state.error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(state.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            if (!state.loading && state.error == null && entryCount == 0)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('这个目录是空的'))),
            if (state.path.isNotEmpty && !_selectionMode)
              ListTile(
                leading: const Icon(Icons.arrow_upward),
                title: const Text('..'),
                onTap: () async => await _open(path: _parentOf(state.path)),
              ),
            for (final entry in state.entries) _buildEntry(entry, canWrite),
          ],
        ),
      ),
    );
  }

  List<Widget> _browseActions(List<FsRoot> roots, bool canWrite, RemoteFsState state) {
    final blocked = _busy || state.loading;
    return [
      if (roots.length > 1)
        PopupMenuButton<String>(
          icon: const Icon(Icons.folder_shared),
          tooltip: '切换共享目录',
          onSelected: (rootId) async => await _open(rootId: rootId, path: ''),
          itemBuilder: (context) => [
            for (final root in roots) PopupMenuItem(value: root.id, child: Text(root.label)),
          ],
        ),
      if (canWrite)
        IconButton(
          icon: const Icon(Icons.drive_folder_upload),
          tooltip: '上传文件（可多选）',
          onPressed: blocked ? null : () async => await _uploadFiles(),
        ),
      if (canWrite)
        IconButton(
          icon: const Icon(Icons.upload_file),
          tooltip: '上传整个文件夹',
          onPressed: blocked ? null : () async => await _uploadFolder(),
        ),
      if (canWrite)
        IconButton(
          icon: const Icon(Icons.create_new_folder),
          tooltip: '新建文件夹',
          onPressed: blocked ? null : () async => await _createFolder(),
        ),
      IconButton(
        icon: const Icon(Icons.checklist),
        tooltip: '多选',
        onPressed: blocked || state.entries.isEmpty
            ? null
            : () => setState(() {
                _selected.addAll(state.entries.map((entry) => entry.path));
              }),
      ),
      IconButton(
        icon: const Icon(Icons.refresh),
        tooltip: '刷新',
        onPressed: blocked ? null : () async => await _open(),
      ),
    ];
  }

  List<Widget> _selectionActions(bool canWrite) {
    final entries = _selectedEntries();
    return [
      IconButton(
        icon: const Icon(Icons.download),
        tooltip: '下载选中项',
        onPressed: _busy ? null : () async => await _downloadEntries(entries),
      ),
      if (canWrite)
        IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: '删除选中项',
          onPressed: _busy ? null : () async => await _deleteEntries(entries),
        ),
      IconButton(
        icon: const Icon(Icons.select_all),
        tooltip: '全选 / 取消全选',
        onPressed: () => setState(() {
          if (_selected.length == _state.entries.length) {
            _selected.clear();
          } else {
            _selected.addAll(_state.entries.map((entry) => entry.path));
          }
        }),
      ),
    ];
  }

  Widget _buildEntry(FsEntry entry, bool canWrite) {
    final selected = _selected.contains(entry.path);
    final isDirectory = entry.kind == FsEntryKind.directory;

    final actions = <PopupMenuEntry<String>>[
      if (isDirectory) const PopupMenuItem(value: 'downloadFolder', child: Text('下载文件夹')),
      if (!isDirectory) const PopupMenuItem(value: 'download', child: Text('下载')),
      if (canWrite) const PopupMenuItem(value: 'rename', child: Text('重命名')),
      if (canWrite && isDirectory) const PopupMenuItem(value: 'newFolder', child: Text('在此新建文件夹')),
      if (canWrite) const PopupMenuItem(value: 'delete', child: Text('删除')),
    ];

    return ListTile(
      leading: _selectionMode
          ? Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked, color: selected ? Theme.of(context).colorScheme.primary : null)
          : Icon(_iconFor(entry)),
      title: Text(entry.name),
      subtitle: isDirectory ? null : Text(_formatSize(entry.size)),
      trailing: _selectionMode || actions.isEmpty
          ? null
          : PopupMenuButton<String>(
              tooltip: '操作',
              onSelected: (action) async {
                switch (action) {
                  case 'download':
                    await _downloadEntries([entry]);
                  case 'downloadFolder':
                    await _downloadEntries([entry]);
                  case 'rename':
                    await _rename(entry);
                  case 'newFolder':
                    await _createFolderAt(entry.path);
                  case 'delete':
                    await _deleteEntries([entry]);
                }
              },
              itemBuilder: (context) => actions,
            ),
      selected: selected,
      onTap: _selectionMode
          ? () => _toggle(entry)
          : (isDirectory ? () async => await _open(path: entry.path) : null),
      onLongPress: _selectionMode ? () => _toggle(entry) : () => _toggle(entry),
    );
  }

  Future<void> _createFolderAt(String parentPath) async {
    final name = await _promptName(title: '新建文件夹', initial: '新建文件夹');
    if (name == null || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.notifier(remoteFsProvider).createFolder(widget.device, name, directory: parentPath);
    } catch (e) {
      if (mounted) {
        context.showSnackBar('创建失败：$e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  IconData _iconFor(FsEntry entry) {
    if (entry.kind == FsEntryKind.directory) {
      return Icons.folder;
    }
    if (entry.kind == FsEntryKind.symlink) {
      return Icons.link;
    }
    final mime = entry.mime;
    if (mime == null) {
      return Icons.insert_drive_file;
    }
    if (mime.startsWith('image/')) {
      return Icons.image;
    }
    if (mime.startsWith('video/')) {
      return Icons.movie;
    }
    if (mime.startsWith('audio/')) {
      return Icons.audiotrack;
    }
    if (mime == 'application/pdf') {
      return Icons.picture_as_pdf;
    }
    return Icons.insert_drive_file;
  }

  String _formatSize(BigInt size) {
    final bytes = size.toDouble();
    if (bytes < 1024) {
      return '${size}B';
    }
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}
