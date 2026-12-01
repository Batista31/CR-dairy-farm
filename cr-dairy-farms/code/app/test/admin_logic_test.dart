// Verifies: VMG-001, VMG-007, REG-004
import 'package:cr_dairy_farms/core/audit_text.dart';
import 'package:cr_dairy_farms/core/vendor_filter.dart';
import 'package:cr_dairy_farms/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

Vendor _v(String uid, String name, String shop, String phone, String status) =>
    Vendor(uid: uid, name: name, shopName: shop, address: 'Somewhere', area: '', phone: phone, status: status);

void main() {
  final vendors = [
    _v('1', 'Ravi Kumar', 'Ravi Milk Centre', '+919876543210', 'active'),
    _v('2', 'anita rao', 'Anita Dairy', '+919000011111', 'pending'),
    _v('3', 'Suresh', 'Sai Tea Stall', '+919123456780', 'deactivated'),
    _v('4', 'Meena', 'Meena Sweets', '+919555500000', 'rejected'),
  ];

  // @verifies VMG-001
  test('status filter: All shows everyone, a status shows only that status', () {
    expect(filterVendors(vendors).length, 4);
    expect(filterVendors(vendors, status: 'active').map((v) => v.uid), ['1']);
    expect(filterVendors(vendors, status: 'pending').map((v) => v.uid), ['2']);
    expect(filterVendors(vendors, status: 'rejected').map((v) => v.uid), ['4']);
    expect(filterVendors(vendors, status: 'deactivated').map((v) => v.uid), ['3']);
  });

  // @verifies VMG-001
  test('search matches name, shop or phone, partially and ignoring case', () {
    expect(filterVendors(vendors, query: 'RAVI').map((v) => v.uid), ['1']);
    expect(filterVendors(vendors, query: 'tea stall').map((v) => v.uid), ['3']);
    expect(filterVendors(vendors, query: '98765').map((v) => v.uid), ['1']);
    expect(filterVendors(vendors, query: '+91 90000').map((v) => v.uid), ['2']);
    expect(filterVendors(vendors, query: 'zzz'), isEmpty);
  });

  // @verifies VMG-001
  test('search and status combine; the list is sorted by name', () {
    expect(filterVendors(vendors, status: 'active', query: 'anita'), isEmpty);
    expect(filterVendors(vendors).map((v) => v.name), ['anita rao', 'Meena', 'Ravi Kumar', 'Suresh']);
  });

  // @verifies VMG-007
  test('an audit record is summarised as what changed', () {
    expect(describeChange({'name': 'Ravi', 'area': ''}, {'name': 'Ravi K', 'area': 'Kukatpally'}), 'name: Ravi → Ravi K; area: — → Kukatpally');
    expect(describeChange({'status': 'pending'}, {'status': 'active', 'reason': null}), 'status: pending → active');
    expect(describeChange(null, null), '');
  });
}
