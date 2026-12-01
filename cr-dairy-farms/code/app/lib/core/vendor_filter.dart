// Implements: VMG-001
import '../data/models.dart';

/// Filters the vendor list by status and by a search text that matches name, shop or phone (partial, case-insensitive).
// @req VMG-001
List<Vendor> filterVendors(List<Vendor> all, {String? status, String query = ''}) {
  final q = query.trim().toLowerCase();
  final digits = q.replaceAll(RegExp(r'\D'), '');
  final result = all.where((v) {
    if (status != null && v.status != status) return false;
    if (q.isEmpty) return true;
    if (v.name.toLowerCase().contains(q) || v.shopName.toLowerCase().contains(q)) return true;
    return digits.isNotEmpty && v.phone.replaceAll(RegExp(r'\D'), '').contains(digits);
  }).toList();
  result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return result;
}
