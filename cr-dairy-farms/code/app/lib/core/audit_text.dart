// Implements: VMG-007
/// A short human-readable summary of what an audit record changed, e.g. "name: Ravi → Ravi K; area: — → Kukatpally".
// @req VMG-007
String describeChange(Object? before, Object? after) {
  Map<String, Object?> asMap(Object? o) => o is Map ? Map<String, Object?>.from(o) : const {};
  final b = asMap(before);
  final a = asMap(after);
  if (b.isEmpty && a.isEmpty) return '';
  String show(Object? v) => v == null || '$v'.isEmpty ? '—' : '$v';
  final keys = {...b.keys, ...a.keys};
  final parts = <String>[];
  for (final k in keys) {
    if (b[k] != a[k]) parts.add('$k: ${show(b[k])} → ${show(a[k])}');
  }
  return parts.join('; ');
}
