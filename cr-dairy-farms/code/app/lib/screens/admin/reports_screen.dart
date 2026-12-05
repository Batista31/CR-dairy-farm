// Implements: UI-028, RPT-001, RPT-002, RPT-003, RPT-005, RPT-006
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';

/// UI-028: choose a monthly summary or one vendor's month, a month, and PDF or Excel; the file is made on the server in the
/// admin's current language and opened in the phone's share sheet so it can be saved or sent (WhatsApp, email, Drive, ...).
// @req UI-028, RPT-001, RPT-002, RPT-003, RPT-005, RPT-006
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

// @req UI-028, RPT-001, RPT-002, RPT-003, RPT-005, RPT-006
class _ReportsScreenState extends State<ReportsScreen> {
  String _type = 'monthly';
  String _format = 'pdf';
  late String _month = Ist.monthKey(Ist.now());
  Vendor? _vendor;
  bool _busy = false;
  // Read once: a new future on every rebuild would empty the list while the chosen vendor is still selected.
  late final Future<List<Vendor>> _vendors = svc.vendors.watchAll().first;

  Future<void> _create() async {
    if (_type == 'vendor' && _vendor == null) return;
    setState(() => _busy = true);
    try {
      final report = await svc.api.generateReport(type: _type, month: _month, format: _format, lang: Localizations.localeOf(context).languageCode, vendorId: _vendor?.uid);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${report.fileName}');
      await file.writeAsBytes(report.bytes, flush: true);
      if (!mounted) return;
      await Share.shareXFiles([XFile(file.path, mimeType: report.contentType, name: report.fileName)], subject: report.fileName);
    } catch (e) {
      if (mounted) showSnack(context, errorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav.reports'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(context.tr('reports.type'), style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: [ButtonSegment(value: 'monthly', label: Text(context.tr('reports.monthly'))), ButtonSegment(value: 'vendor', label: Text(context.tr('reports.vendor')))],
          selected: {_type},
          onSelectionChanged: (s) => setState(() => _type = s.first),
        ),
        const SizedBox(height: 16),
        MonthSwitcher(month: _month, onChanged: (m) => setState(() => _month = m)),
        if (_type == 'vendor')
          FutureBuilder<List<Vendor>>(
            future: _vendors,
            builder: (context, snap) {
              final vendors = (snap.data ?? const <Vendor>[]).where((v) => v.status == 'active' || v.status == 'deactivated').toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: DropdownButtonFormField<Vendor>(
                  value: _vendor,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.tr('reports.chooseVendor')),
                  items: [for (final v in vendors) DropdownMenuItem(value: v, child: Text('${v.name} · ${v.shopName}', overflow: TextOverflow.ellipsis))],
                  onChanged: (v) => setState(() => _vendor = v),
                ),
              );
            },
          ),
        const SizedBox(height: 12),
        Text(context.tr('reports.format'), style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: [ButtonSegment(value: 'pdf', label: Text(context.tr('reports.pdf')), icon: const Icon(Icons.picture_as_pdf)), ButtonSegment(value: 'xlsx', label: Text(context.tr('reports.excel')), icon: const Icon(Icons.table_chart))],
          selected: {_format},
          onSelectionChanged: (s) => setState(() => _format = s.first),
        ),
        const SizedBox(height: 24),
        if (_busy) Padding(padding: const EdgeInsets.only(bottom: 12), child: Center(child: Text(context.tr('reports.creating')))),
        BigButton(label: context.tr('reports.create'), icon: Icons.share, busy: _busy, onPressed: _type == 'vendor' && _vendor == null ? null : _create),
      ]),
    );
  }
}
