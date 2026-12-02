import 'dart:convert';

/// A directory of this device that is shared with trusted devices for the
/// remote file browser.
///
/// The peer never learns [path]: the protocol only carries [id]
/// (`FsRoot.id`), so a peer cannot address anything outside the shared
/// directories.
class FsShareRoot {
  /// Stable identifier generated locally (not the path).
  final String id;

  /// Human readable label shown to the peer.
  final String label;

  /// Absolute directory path on this device.
  final String path;

  /// Whether the peer may only read. The current build always shares
  /// read-only, but the flag is carried so it can be enabled later.
  final bool readOnly;

  const FsShareRoot({
    required this.id,
    required this.label,
    required this.path,
    required this.readOnly,
  });

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'path': path,
    'readOnly': readOnly,
  };

  factory FsShareRoot.fromJson(Map<String, Object?> json) => FsShareRoot(
    id: json['id']! as String,
    label: json['label']! as String,
    path: json['path']! as String,
    readOnly: (json['readOnly'] as bool?) ?? false,
  );
}

/// Local configuration of the remote file browser (the "shared side").
class FsShareConfig {
  /// Whether the file browser endpoints are served at all.
  final bool enabled;

  /// Whether peers may write: upload files, create/rename/move/delete entries.
  ///
  /// Read-only is the default; a root can still be read-only on its own.
  final bool writable;

  /// Directories shared with trusted devices.
  final List<FsShareRoot> roots;

  const FsShareConfig({required this.enabled, required this.writable, required this.roots});

  static const empty = FsShareConfig(enabled: false, writable: false, roots: []);

  FsShareConfig copyWith({bool? enabled, bool? writable, List<FsShareRoot>? roots}) =>
      FsShareConfig(enabled: enabled ?? this.enabled, writable: writable ?? this.writable, roots: roots ?? this.roots);

  String encode() => jsonEncode({
    // Bumped when the meaning of a field changed. Version 1 (the first release)
    // stored every root as read-only, which made writing impossible even with
    // "allow writing" enabled.
    'v': 2,
    'enabled': enabled,
    'writable': writable,
    'roots': [for (final root in roots) root.toJson()],
  });

  /// Reads the configuration, migrating the first release's layout: its roots
  /// were all stored as read-only, so they could never be written to.
  ///
  /// A migration is only applied when the stored data has no `v` field; a value
  /// stored by a newer version is kept as-is.
  static FsShareConfig decode(String? raw) {
    if (raw == null || raw.isEmpty) {
      return empty;
    }
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      final legacy = !json.containsKey('v');
      final roots = (json['roots'] as List<Object?>? ?? const [])
          .map((entry) => FsShareRoot.fromJson(entry! as Map<String, Object?>))
          .map((root) => legacy && root.readOnly ? FsShareRoot(id: root.id, label: root.label, path: root.path, readOnly: false) : root)
          .toList();
      return FsShareConfig(
        enabled: (json['enabled'] as bool?) ?? false,
        writable: (json['writable'] as bool?) ?? false,
        roots: roots,
      );
    } catch (_) {
      return empty;
    }
  }
}
