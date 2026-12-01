// Implements: NTF-009, UI-027
/// Where a notification or alert leads. Routes come from the server in the push `route` field (NTF-009).
// @req NTF-009
class DeepLink {
  const DeepLink(this.kind, [this.id]);

  /// approvals | missed | alerts | entry | home
  final String kind;
  final String? id;

  /// `admin/approvals`, `admin/missed`, `admin/alerts`, `admin/entry/<id>`, `vendor/entry/<id>`, `vendor/home`. Anything else is ignored.
  static DeepLink? parse(String? route) {
    if (route == null || route.isEmpty) return null;
    final parts = route.split('/');
    if (parts.length == 2 && parts[0] == 'admin' && const {'approvals', 'missed', 'alerts'}.contains(parts[1])) return DeepLink(parts[1]);
    if (parts.length == 3 && (parts[0] == 'admin' || parts[0] == 'vendor') && parts[1] == 'entry' && parts[2].isNotEmpty) return DeepLink('entry', parts[2]);
    if (route == 'vendor/home') return const DeepLink('home');
    return null;
  }

  /// A link is only followed by the role it was meant for: admin links by the admin, vendor links by a vendor.
  static bool allowedFor(String route, {required bool isAdmin}) => route.startsWith('admin/') ? isAdmin : (route.startsWith('vendor/') && !isAdmin);
}
