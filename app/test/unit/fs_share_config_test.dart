import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/model/persistence/fs_share_config.dart';

void main() {
  group('FsShareConfig', () {
    test('migrates the first release layout, where every root was read-only', () {
      // Version 1 stored every root with readOnly: true and had no version
      // field, which made writing impossible even with "allow writing" on.
      const legacy =
          '{"enabled":true,"writable":true,"roots":[{"id":"r-1","label":"Downloads","path":"D:/Downloads","readOnly":true}]}';

      final config = FsShareConfig.decode(legacy);

      expect(config.enabled, isTrue);
      expect(config.writable, isTrue);
      expect(config.roots, hasLength(1));
      expect(config.roots.single.readOnly, isFalse, reason: 'a legacy root must become writable again');
    });

    test('keeps the read-only flag of a newer layout', () {
      const current =
          '{"v":2,"enabled":true,"writable":true,"roots":[{"id":"r-1","label":"Downloads","path":"D:/Downloads","readOnly":true}]}';

      final config = FsShareConfig.decode(current);

      expect(config.roots.single.readOnly, isTrue);
    });

    test('round trips through encode and decode', () {
      const config = FsShareConfig(
        enabled: true,
        writable: true,
        roots: [FsShareRoot(id: 'r-1', label: 'Downloads', path: 'D:/Downloads', readOnly: false)],
      );

      final decoded = FsShareConfig.decode(config.encode());

      expect(decoded.enabled, isTrue);
      expect(decoded.writable, isTrue);
      expect(decoded.roots.single.path, 'D:/Downloads');
      expect(decoded.roots.single.readOnly, isFalse);
    });

    test('empty and malformed values decode to the disabled default', () {
      expect(FsShareConfig.decode(null).enabled, isFalse);
      expect(FsShareConfig.decode('').enabled, isFalse);
      expect(FsShareConfig.decode('not json').enabled, isFalse);
    });
  });
}
