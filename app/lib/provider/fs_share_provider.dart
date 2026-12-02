import 'package:localsend_app/model/persistence/fs_share_config.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Configuration of the remote file browser on this device: whether the
/// endpoints are served and which directories are shared.
final fsShareProvider = NotifierProvider<FsShareService, FsShareConfig>((ref) {
  return FsShareService(ref.read(persistenceProvider));
});

class FsShareService extends PureNotifier<FsShareConfig> {
  final PersistenceService _persistence;

  FsShareService(this._persistence);

  @override
  FsShareConfig init() => FsShareConfig.decode(_persistence.getFsShareRaw());

  Future<void> setEnabled(bool enabled) async {
    state = state.copyWith(enabled: enabled);
    await _save();
  }

  Future<void> setWritable(bool writable) async {
    state = state.copyWith(writable: writable);
    await _save();
  }

  Future<void> addRoot({required String label, required String path}) async {
    final root = FsShareRoot(
      id: 'r-${_uuid.v4().substring(0, 8)}',
      label: label,
      path: path.replaceAll('\\', '/'),
      // Writing is controlled by the global "allow writing" switch, not per
      // root. A root that starts read-only could never be written to, because
      // the UI has no per-root toggle.
      readOnly: false,
    );
    // Re-adding the same directory replaces the previous entry instead of
    // sharing it twice.
    state = state.copyWith(
      roots: [
        for (final existing in state.roots)
          if (existing.path != root.path) existing,
        root,
      ],
    );
    await _save();
  }

  Future<void> removeRoot(String id) async {
    state = state.copyWith(roots: [for (final root in state.roots) if (root.id != id) root]);
    await _save();
  }

  Future<void> _save() async {
    await _persistence.setFsShareRaw(state.encode());
  }
}
