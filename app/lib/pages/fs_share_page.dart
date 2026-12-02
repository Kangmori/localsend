import 'package:flutter/material.dart';
import 'package:localsend_app/provider/fs_share_provider.dart';
import 'package:localsend_app/provider/network/server/server_provider.dart';
import 'package:localsend_app/util/native/channel/android_channel.dart';
import 'package:localsend_app/util/native/pick_directory_path.dart';
import 'package:localsend_app/util/native/platform_check.dart';
import 'package:localsend_app/widget/responsive_list_view.dart';
import 'package:path/path.dart' as p;
import 'package:refena_flutter/refena_flutter.dart';

/// Configures which directories of this device are shared with favorite
/// devices for the remote file browser, and whether they may write.
class FsSharePage extends StatefulWidget {
  const FsSharePage();

  @override
  State<FsSharePage> createState() => _FsSharePageState();
}

class _FsSharePageState extends State<FsSharePage> with Refena {
  bool _busy = false;
  bool _hasAllFilesAccess = true;

  @override
  void initState() {
    super.initState();
    ensureRef((ref) async {
      await _refreshAllFilesAccess();
    });
  }

  Future<void> _refreshAllFilesAccess() async {
    if (!checkPlatform([TargetPlatform.android])) {
      return;
    }
    final granted = await hasAllFilesAccessAndroid();
    if (mounted) {
      setState(() => _hasAllFilesAccess = granted);
    }
  }

  Future<void> _restartServer() async {
    final notifier = ref.notifier(serverProvider);
    if (ref.read(serverProvider) == null) {
      return;
    }
    await notifier.stopServer();
    await notifier.startServerFromSettings();
  }

  Future<void> _setEnabled(bool enabled) async {
    setState(() => _busy = true);
    try {
      await ref.notifier(fsShareProvider).setEnabled(enabled);
      await _restartServer();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _setWritable(bool writable) async {
    setState(() => _busy = true);
    try {
      await ref.notifier(fsShareProvider).setWritable(writable);
      await _restartServer();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _addFolder() async {
    if (checkPlatform([TargetPlatform.android])) {
      await _showAndroidPicker();
      return;
    }

    final path = await pickDirectoryPath();
    if (path == null || !mounted) {
      return;
    }
    await ref.notifier(fsShareProvider).addRoot(label: p.basename(path), path: path);
  }

  /// Android cannot use a desktop style directory dialog: with "all files
  /// access" granted, the shared storage can be browsed with plain paths, so
  /// the well-known directories are offered directly (plus a manual path).
  Future<void> _showAndroidPicker() async {
    await _refreshAllFilesAccess();
    if (!mounted) {
      return;
    }

    final root = await externalStorageRootAndroid();
    if (!mounted) {
      return;
    }
    final presets = <String>[
      if (root != null) ...[
        root,
        '$root/Download',
        '$root/DCIM',
        '$root/Pictures',
        '$root/Documents',
        '$root/Movies',
        '$root/Music',
      ],
    ];

    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (!_hasAllFilesAccess)
              const ListTile(
                leading: Icon(Icons.warning_amber),
                title: Text('需要“所有文件访问权限”'),
                subtitle: Text('请先在系统设置里授予权限，否则无法读取共享存储。'),
              ),
            for (final preset in presets)
              ListTile(
                leading: const Icon(Icons.folder),
                title: Text(preset),
                onTap: () => Navigator.of(context).pop(preset),
              ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('手动输入路径'),
              onTap: () => Navigator.of(context).pop('__manual__'),
            ),
          ],
        ),
      ),
    );

    if (selected == null || !mounted) {
      return;
    }
    if (selected == '__manual__') {
      final path = await _promptPath();
      if (path != null) {
        await ref.notifier(fsShareProvider).addRoot(label: p.basename(path), path: path);
      }
      return;
    }
    await ref.notifier(fsShareProvider).addRoot(label: p.basename(selected), path: selected);
  }

  Future<String?> _promptPath() async {
    final controller = TextEditingController(text: '/storage/emulated/0/');
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('共享目录路径'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('添加'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.isEmpty) {
      return null;
    }
    return result;
  }

  Future<void> _removeFolder(String id) async {
    await ref.notifier(fsShareProvider).removeRoot(id);
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(fsShareProvider);
    final isAndroid = checkPlatform([TargetPlatform.android]);
    final canShareLocal = checkPlatform([TargetPlatform.windows, TargetPlatform.android]);

    return Scaffold(
      appBar: AppBar(title: const Text('文件共享')),
      body: ResponsiveListView(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        children: [
          SwitchListTile(
            title: const Text('允许收藏设备浏览我的文件'),
            subtitle: const Text('只有双方互相收藏（证书指纹匹配）时才能访问。'),
            value: config.enabled,
            onChanged: _busy ? null : (value) async => await _setEnabled(value),
          ),
          SwitchListTile(
            title: const Text('允许对端写入'),
            subtitle: const Text('允许上传、新建文件夹、重命名、移动、复制与删除。'),
            value: config.writable,
            onChanged: _busy ? null : (value) async => await _setWritable(value),
          ),
          if (isAndroid)
            ListTile(
              leading: Icon(_hasAllFilesAccess ? Icons.check_circle : Icons.warning_amber),
              title: const Text('所有文件访问权限'),
              subtitle: Text(
                _hasAllFilesAccess ? '已授予，可共享共享存储中的任意目录' : '未授予，仅能访问应用私有目录',
              ),
              trailing: TextButton(
                onPressed: () async {
                  await requestAllFilesAccessAndroid();
                  await _refreshAllFilesAccess();
                },
                child: Text(_hasAllFilesAccess ? '重新检查' : '去授予'),
              ),
            ),
          const Divider(),
          if (canShareLocal)
            ListTile(
              leading: const Icon(Icons.create_new_folder),
              title: const Text('添加共享文件夹'),
              subtitle: const Text('对端只会拿到目录编号，看不到真实路径'),
              onTap: config.enabled ? _addFolder : null,
            )
          else
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('当前平台暂不支持共享目录'),
              subtitle: Text('本版本支持 Windows 与 Android 作为共享方，其他平台只能作为浏览方。'),
            ),
          if (config.roots.isEmpty && canShareLocal)
            const ListTile(
              title: Text('还没有共享目录'),
              subtitle: Text('至少添加一个目录，对端才能浏览。'),
            ),
          for (final root in config.roots)
            ListTile(
              leading: const Icon(Icons.folder),
              title: Text(root.label),
              subtitle: Text(root.path),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async => await _removeFolder(root.id),
              ),
            ),
          const SizedBox(height: 20),
          const Text(
            '提示：浏览方必须是收藏设备；对端在“设备详情 → 浏览文件”里能看到这里的目录。',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 8),
          const Text(
            'Android 说明：共享共享存储目录需要系统设置里的“所有文件访问权限”（MANAGE_EXTERNAL_STORAGE）。',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}
