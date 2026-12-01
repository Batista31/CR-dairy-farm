// Implements: VMG-002, UI-022
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/strings.dart';
import '../../core/validators.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';

/// Admin edits a vendor's name, shop, address and area. The phone number is shown but cannot be changed (VMG-002, A-10).
// @req VMG-002, UI-022
class EditVendorScreen extends StatefulWidget {
  const EditVendorScreen({super.key, required this.vendor});

  final Vendor vendor;

  @override
  State<EditVendorScreen> createState() => _EditVendorScreenState();
}

// @req VMG-002
class _EditVendorScreenState extends State<EditVendorScreen> {
  late final TextEditingController _name = TextEditingController(text: widget.vendor.name);
  late final TextEditingController _shop = TextEditingController(text: widget.vendor.shopName);
  late final TextEditingController _address = TextEditingController(text: widget.vendor.address);
  late final TextEditingController _area = TextEditingController(text: widget.vendor.area);
  Map<String, String> _errors = {};
  bool _busy = false;

  static const Map<String, List<int>> _limits = {'name': [2, 60], 'shopName': [2, 80], 'address': [5, 200], 'area': [0, 60]};

  @override
  void dispose() {
    _name.dispose();
    _shop.dispose();
    _address.dispose();
    _area.dispose();
    super.dispose();
  }

  String? _error(String field) {
    final code = _errors[field];
    if (code == null) return null;
    if (code == 'required') return context.tr('validation.required');
    final l = _limits[field]!;
    return context.tr('validation.length', {'min': l[0], 'max': l[1]});
  }

  Future<void> _save() async {
    final errors = Validators.profile(name: _name.text, shopName: _shop.text, address: _address.text, area: _area.text);
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => svc.api.editVendorProfile(vendorId: widget.vendor.uid, name: _name.text.trim(), shopName: _shop.text.trim(), address: _address.text.trim(), area: _area.text.trim()),
      successMessage: context.tr('vendor.saved'),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  Widget _field(TextEditingController c, String labelKey, String field, {int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c, maxLines: lines, decoration: InputDecoration(labelText: context.tr(labelKey), errorText: _error(field))),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('vendor.edit'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _field(_name, 'signup.name', 'name'),
        _field(_shop, 'signup.shop', 'shopName'),
        _field(_address, 'signup.address', 'address', lines: 3),
        _field(_area, 'signup.area', 'area'),
        TextField(controller: TextEditingController(text: widget.vendor.phone), enabled: false, decoration: InputDecoration(labelText: context.tr('signup.phone'), helperText: context.tr('vendor.phoneFixed'), helperMaxLines: 2)),
        const SizedBox(height: 20),
        BigButton(label: context.tr('action.save'), busy: _busy, onPressed: _save),
      ]),
    );
  }
}
