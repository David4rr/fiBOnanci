/// Strict SemVer 2.0.0 comparator supporting 2 to 4 numeric core segments.
class SemVer implements Comparable<SemVer> {
  static final RegExp _rx = RegExp(
    r'^\s*[vV]?(\d+(?:\.\d+){1,3})(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?\s*$',
  );
  static final RegExp _digitsRx = RegExp(r'^\d+$');

  final List<int> core;
  final List<String> prerelease;

  const SemVer(this.core, this.prerelease);

  static SemVer? tryParse(String raw) {
    final match = _rx.firstMatch(raw);
    if (match == null) return null;
    final core = match.group(1)!.split('.').map(int.parse).toList();
    final prerelease = match.group(2)?.split('.') ?? const <String>[];
    return SemVer(core, prerelease);
  }

  @override
  int compareTo(SemVer other) {
    final maxLen = core.length > other.core.length ? core.length : other.core.length;
    for (var i = 0; i < maxLen; i++) {
      final a = i < core.length ? core[i] : 0;
      final b = i < other.core.length ? other.core[i] : 0;
      if (a != b) return a.compareTo(b);
    }
    if (prerelease.isEmpty && other.prerelease.isEmpty) return 0;
    if (prerelease.isEmpty) return 1;
    if (other.prerelease.isEmpty) return -1;
    final minPre = prerelease.length < other.prerelease.length ? prerelease.length : other.prerelease.length;
    for (var i = 0; i < minPre; i++) {
      final a = prerelease[i];
      final b = other.prerelease[i];
      if (a == b) continue;
      final aNum = _digitsRx.hasMatch(a);
      final bNum = _digitsRx.hasMatch(b);
      if (aNum && bNum) return int.parse(a).compareTo(int.parse(b));
      if (aNum != bNum) return aNum ? -1 : 1;
      return a.compareTo(b);
    }
    return prerelease.length.compareTo(other.prerelease.length);
  }
}
