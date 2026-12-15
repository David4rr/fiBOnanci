import 'package:flutter_test/flutter_test.dart';
import 'package:fibonanci_app/core/update/changelog_formatter.dart';

void main() {
  group('ChangelogFormatter Tests', () {
    test('returns default categories when raw text is null or empty', () {
      final resNull = ChangelogFormatter.parse(null);
      expect(resNull.isNotEmpty, isTrue);
      expect(resNull.any((c) => c.type == ChangelogType.improvement), isTrue);

      final resEmpty = ChangelogFormatter.parse('   \n  ');
      expect(resEmpty.isNotEmpty, isTrue);
    });

    test('categorizes conventional commit tags correctly', () {
      const raw = '''
## What's Changed
* feat: dynamic theme switching with espresso walnut in #45
* fix: history tap navigation bug by @David4rr in #46
* perf: sqlite query indexing speedup
* chore: bump version to 1.0.5
**Full Changelog**: https://github.com/David4rr/fiBOnanci/commits
''';

      final categories = ChangelogFormatter.parse(raw);
      expect(categories.length, 4);

      final featCat = categories.firstWhere((c) => c.type == ChangelogType.feature);
      expect(featCat.items.first, contains('Dynamic theme switching'));
      expect(featCat.items.first, isNot(contains('#45')));
      expect(featCat.items.first, isNot(contains('feat:')));

      final fixCat = categories.firstWhere((c) => c.type == ChangelogType.fix);
      expect(fixCat.items.first, contains('History tap navigation bug'));
      expect(fixCat.items.first, isNot(contains('@David4rr')));

      final perfCat = categories.firstWhere((c) => c.type == ChangelogType.improvement);
      expect(perfCat.items.first, contains('Sqlite query indexing speedup'));

      final otherCat = categories.firstWhere((c) => c.type == ChangelogType.other);
      expect(otherCat.items.first, contains('Bump version to 1.0.5'));
    });

    test('categorizes emojis correctly', () {
      const raw = '''
✨ Fitur kesehatan finansial baru
⚡ Peningkatan kecepatan animasi
🐛 Perbaikan bug modal profile
''';

      final categories = ChangelogFormatter.parse(raw);
      expect(categories.any((c) => c.type == ChangelogType.feature), isTrue);
      expect(categories.any((c) => c.type == ChangelogType.improvement), isTrue);
      expect(categories.any((c) => c.type == ChangelogType.fix), isTrue);
    });

    test('parses CHANGELOG.md section headers and strips checksums footer', () {
      const raw = '''
## v1.0.9 (2026-12-15)

Ringkasan rilis singkat.

### Fitur Baru
- **Tanya AI Bergaya Chat** — Riwayat percakapan multi-turn.
- **Pelunasan Impas / Dibayarin** — Barter tanpa ubah saldo.

### Perbaikan
- **UX Split Bill** — Area sentuh tombol hapus diperbesar.
- **Pembacaan Nominal OCR** — Prioritas Total dan Nominal.

### Checksums (SHA-256)
- `fiBOnanci-arm64-v8a.apk`: `e1ca034d210e46b4e43a03a3b15bbe52f956ad1e45ca996add3d37a2158048af`
''';

      final categories = ChangelogFormatter.parse(raw);
      expect(categories.map((c) => c.type).toList(), [ChangelogType.feature, ChangelogType.fix]);
      expect(categories[0].items.length, 2);
      expect(categories[0].items.first, contains('Tanya AI Bergaya Chat'));
      expect(categories[1].items.length, 2);
      expect(categories[1].items.last, contains('Pembacaan Nominal OCR'));
    });
  });
}
