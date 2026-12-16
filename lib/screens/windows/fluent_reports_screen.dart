import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:material_ui/material_ui.dart' as material;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:invobharat/providers/aging_report_provider.dart';
import 'package:invobharat/providers/invoice_repository_provider.dart';
import 'package:invobharat/providers/business_profile_provider.dart';
import 'package:invobharat/screens/windows/reports/tds_report_view.dart';
import 'package:invobharat/services/audit_service.dart';
import 'package:invobharat/services/gstr3b_service.dart';
import 'package:invobharat/services/gstr_service.dart';
import 'package:invobharat/services/excel_export_service.dart';
import 'package:invobharat/services/tally_xml_export_service.dart';
import 'package:file_saver/file_saver.dart';
import 'package:invobharat/utils/formatters.dart';
import 'package:gap/gap.dart';
import 'package:intl/intl.dart';
import 'package:invobharat/models/invoice.dart';
import 'package:file_picker/file_picker.dart';
import 'package:invobharat/utils/einvoice_exporter.dart';
import 'package:data_table_2/data_table_2.dart';
import 'package:material_ui/material_ui.dart' as mu;

class FluentReportsScreen extends ConsumerStatefulWidget {
  const FluentReportsScreen({super.key});

  @override
  ConsumerState<FluentReportsScreen> createState() =>
      _FluentReportsScreenState();
}

class _FluentReportsScreenState extends ConsumerState<FluentReportsScreen> {
  int _selectedIndex = 0;

  final List<Map<String, dynamic>> _tabs = [
    {'icon': FluentIcons.clock, 'label': 'Receivables Aging'},
    {'icon': FluentIcons.financial, 'label': 'GST Reports (GSTR)'},
    {'icon': FluentIcons.bulleted_list, 'label': 'Sequence Audit'},
    {'icon': FluentIcons.money, 'label': 'TDS Summary (26AS)'},
  ];

  @override
  Widget build(final BuildContext context) {
    return ScaffoldPage(
      header: const PageHeader(title: Text('Reports & Analytics')),
      content: Column(
        children: [
          Container(
            height: 110,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _tabs.length,
              itemBuilder: (final context, final index) {
                final tab = _tabs[index];
                final isSelected = _selectedIndex == index;
                final theme = FluentTheme.of(context);
                final color = isSelected ? theme.accentColor : theme.cardColor;
                final fgColor = isSelected
                    ? Colors.white
                    : theme.typography.body?.color;

                return Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedIndex = index),
                    child: Card(
                      backgroundColor: color,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      borderRadius: BorderRadius.circular(8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(tab['icon'], size: 24, color: fgColor),
                          const Gap(8),
                          Text(
                            tab['label'],
                            style: TextStyle(
                              color: fgColor,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: _buildSelectedReport(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedReport() {
    switch (_selectedIndex) {
      case 0:
        return const AgingReportContent();
      case 1:
        return const GstReportsView();
      case 2:
        return const SequenceAuditView();
      case 3:
        return const TdsReportView();
      default:
        return const Center(child: Text('Select a report'));
    }
  }
}

class AgingReportContent extends ConsumerWidget {
  const AgingReportContent({super.key});

  @override
  Widget build(final BuildContext context, final WidgetRef ref) {
    final reportAsync = ref.watch(agingReportProvider);
    final currencySymbol = ref.read(businessProfileProvider).currency;

    return reportAsync.when(
      data: (final data) {
        if (data.totalReceivable == 0) {
          return const Center(
            child: Text("Great news! You have no outstanding receivables."),
          );
        }

        final sections = data.buckets
            .where((final b) => b.amount > 0)
            .map(
              (final b) => PieChartSectionData(
                color: b.color,
                value: b.amount,
                title: '',
                radius: 50,
              ),
            )
            .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Total Outstanding: ${data.totalReceivable.toIndianFormat(includeSymbol: true, symbol: currencySymbol)}",
                  style: FluentTheme.of(context).typography.title,
                ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 200,
              child: Row(
                children: [
                  Expanded(
                    child: PieChart(
                      PieChartData(
                        sections: sections,
                        centerSpaceRadius: 40,
                        sectionsSpace: 2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 32),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: data.buckets.map((final b) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Row(
                            children: [
                              Container(width: 16, height: 16, color: b.color),
                              const SizedBox(width: 8),
                              Text(
                                "${b.label}: ${b.amount.toIndianFormat(includeSymbol: true, symbol: currencySymbol)} (${b.count} inv)",
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              "Client Breakdown",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: data.clientBreakdown.length,
                itemBuilder: (final ctx, final index) {
                  final name = data.clientBreakdown.keys.elementAt(index);
                  final amount = data.clientBreakdown[name]!;
                  return ListTile(
                    leading: const Icon(FluentIcons.contact),
                    title: Text(name),
                    trailing: Text(
                      amount.toIndianFormat(
                        includeSymbol: true,
                        symbol: currencySymbol,
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: material.Colors.red,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
      loading: () => const Center(child: ProgressRing()),
      error: (final e, final s) => Center(child: Text("Error: $e")),
    );
  }
}

class GstReportsView extends ConsumerStatefulWidget {
  const GstReportsView({super.key});

  @override
  ConsumerState<GstReportsView> createState() => _GstReportsViewState();
}

class _GstReportsViewState extends ConsumerState<GstReportsView> {
  int _gstTab = 0;
  String _selectedMonth = 'All';

  final List<String> _months = [
    'All',
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  Widget build(final BuildContext context) {
    final invoiceListAsync = ref.watch(invoiceListProvider);
    final currencySymbol = ref.read(businessProfileProvider).currency;

    return invoiceListAsync.when(
      loading: () => const Center(child: ProgressRing()),
      error: (final e, final s) => Center(child: Text('Error: $e')),
      data: (final invoices) {
        final filteredInvoices = invoices.where((final inv) {
          if (_selectedMonth == 'All') return true;
          final monthName = DateFormat('MMMM').format(inv.invoiceDate);
          return monthName == _selectedMonth;
        }).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Row(
                  children: [
                    ToggleButton(
                      checked: _gstTab == 0,
                      onChanged: (_) => setState(() => _gstTab = 0),
                      child: const Text('GSTR-1 Summary'),
                    ),
                    const Gap(8),
                    ToggleButton(
                      checked: _gstTab == 1,
                      onChanged: (_) => setState(() => _gstTab = 1),
                      child: const Text('GSTR-3B Summary'),
                    ),
                  ],
                ),
                const Spacer(),
                const Text('Period: '),
                const Gap(8),
                ComboBox<String>(
                  value: _selectedMonth,
                  items: _months
                      .map(
                        (final e) =>
                            ComboBoxItem<String>(value: e, child: Text(e)),
                      )
                      .toList(),
                  onChanged: (final val) =>
                      setState(() => _selectedMonth = val ?? 'All'),
                ),
                const Gap(16),
                Button(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(FluentIcons.download, size: 14),
                      const Gap(6),
                      Text(
                        _gstTab == 0
                            ? 'Export GSTR-1 CSV'
                            : 'Export GSTR-3B CSV',
                      ),
                    ],
                  ),
                  onPressed: () => _exportReport(context, filteredInvoices),
                ),
                const Gap(8),
                FilledButton(
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(FluentIcons.excel_document, size: 14),
                      Gap(6),
                      Text('Export Excel (.xlsx)'),
                    ],
                  ),
                  onPressed: () =>
                      _exportExcelReport(context, filteredInvoices),
                ),
                const Gap(8),
                DropDownButton(
                  title: const Text('Portal JSONs'),
                  leading: const Icon(FluentIcons.cloud_download, size: 14),
                  items: [
                    MenuFlyoutItem(
                      text: const Text('Export GSTR-1 Portal JSON'),
                      leading: const Icon(FluentIcons.financial),
                      onPressed: () =>
                          _exportGstr1PortalJson(context, filteredInvoices),
                    ),
                    MenuFlyoutItem(
                      text: const Text('Export E-Invoice JSON (Batch)'),
                      leading: const Icon(FluentIcons.download),
                      onPressed: () =>
                          _exportBatchEInvoice(context, filteredInvoices),
                    ),
                    MenuFlyoutItem(
                      text: const Text('Export E-Way Bill JSON (Batch)'),
                      leading: const Icon(FluentIcons.car),
                      onPressed: () =>
                          _exportBatchEWayBill(context, filteredInvoices),
                    ),
                    const MenuFlyoutSeparator(),
                    MenuFlyoutItem(
                      text: const Text('Export Tally XML (.xml)'),
                      leading: const Icon(FluentIcons.document),
                      onPressed: () =>
                          _exportTallyXml(context, filteredInvoices),
                    ),
                  ],
                ),
              ],
            ),
            const Gap(16),
            Expanded(
              child: _gstTab == 0
                  ? _buildGstr1Preview(filteredInvoices, currencySymbol)
                  : _buildGstr3bPreview(filteredInvoices, currencySymbol),
            ),
          ],
        );
      },
    );
  }

  Widget _buildGstr1Preview(
    final List<Invoice> invoices,
    final String currencySymbol,
  ) {
    final List<Map<String, dynamic>> items = [];
    for (final inv in invoices) {
      if (inv.isCancelled || inv.isDeleted) continue;
      final dateStr = DateFormat('dd-MM-yyyy').format(inv.invoiceDate);
      final isB2B = inv.receiver.gstin.trim().isNotEmpty;
      for (final item in inv.items) {
        items.add({
          'invoiceNo': inv.invoiceNo,
          'date': dateStr,
          'gstin': inv.receiver.gstin.isEmpty ? 'B2C' : inv.receiver.gstin,
          'name': inv.receiver.name,
          'taxable': inv.itemTaxableValue(item),
          'cgst': inv.itemCgstAmount(item),
          'sgst': inv.itemSgstAmount(item),
          'igst': inv.itemIgstAmount(item),
          'type': isB2B ? 'B2B' : 'B2C',
        });
      }
    }

    if (items.isEmpty) {
      return const Center(
        child: Text('No invoice entries for GSTR-1 in this period.'),
      );
    }

    return Card(
      child: DataTable2(
        minWidth: 950,
        columnSpacing: 16,
        horizontalMargin: 12,
        columns: const [
          DataColumn2(label: Text('Invoice No'), size: ColumnSize.S),
          DataColumn2(label: Text('Date'), size: ColumnSize.S),
          DataColumn2(label: Text('Recipient GSTIN')),
          DataColumn2(label: Text('Name'), size: ColumnSize.L),
          DataColumn2(label: Text('Taxable Value'), numeric: true),
          DataColumn2(label: Text('CGST'), size: ColumnSize.S, numeric: true),
          DataColumn2(label: Text('SGST'), size: ColumnSize.S, numeric: true),
          DataColumn2(label: Text('IGST'), size: ColumnSize.S, numeric: true),
          DataColumn2(label: Text('Type'), size: ColumnSize.S),
        ],
        rows: items.map((final item) {
          return mu.DataRow(
            cells: [
              mu.DataCell(Text(item['invoiceNo'])),
              mu.DataCell(Text(item['date'])),
              mu.DataCell(Text(item['gstin'])),
              mu.DataCell(Text(item['name'])),
              mu.DataCell(
                Text(
                  (item['taxable'] as double).toIndianFormat(
                    includeSymbol: true,
                    symbol: currencySymbol,
                  ),
                ),
              ),
              mu.DataCell(
                Text(
                  (item['cgst'] as double).toIndianFormat(
                    includeSymbol: true,
                    symbol: currencySymbol,
                  ),
                ),
              ),
              mu.DataCell(
                Text(
                  (item['sgst'] as double).toIndianFormat(
                    includeSymbol: true,
                    symbol: currencySymbol,
                  ),
                ),
              ),
              mu.DataCell(
                Text(
                  (item['igst'] as double).toIndianFormat(
                    includeSymbol: true,
                    symbol: currencySymbol,
                  ),
                ),
              ),
              mu.DataCell(Text(item['type'])),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildGstr3bPreview(
    final List<Invoice> invoices,
    final String currencySymbol,
  ) {
    final grouped = <String, Map<String, dynamic>>{};

    for (final inv in invoices) {
      if (inv.isCancelled || inv.isDeleted || inv.items.isEmpty) continue;
      final isInter = inv.isInterState;

      for (final item in inv.items) {
        final rateKey = item.gstRate.toStringAsFixed(2);
        final section = isInter
            ? '3.1(a) - Inter-State'
            : '3.1(b) - Intra-State';
        final nature = isInter
            ? 'Inter-State supplies'
            : 'Intra-State supplies';
        final compositeKey = '$section|$rateKey';

        if (!grouped.containsKey(compositeKey)) {
          grouped[compositeKey] = {
            'section': section,
            'nature': nature,
            'rate': item.gstRate,
            'taxable': 0.0,
            'igst': 0.0,
            'cgst': 0.0,
            'sgst': 0.0,
          };
        }

        final entry = grouped[compositeKey]!;
        entry['taxable'] =
            (entry['taxable'] as double) + inv.itemTaxableValue(item);
        if (isInter) {
          entry['igst'] = (entry['igst'] as double) + inv.itemIgstAmount(item);
        } else {
          entry['cgst'] = (entry['cgst'] as double) + inv.itemCgstAmount(item);
          entry['sgst'] = (entry['sgst'] as double) + inv.itemSgstAmount(item);
        }
      }
    }

    if (grouped.isEmpty) {
      return const Center(
        child: Text('No invoice entries for GSTR-3B in this period.'),
      );
    }

    return Card(
      child: DataTable2(
        minWidth: 850,
        columnSpacing: 16,
        horizontalMargin: 12,
        columns: const [
          DataColumn2(label: Text('Section')),
          DataColumn2(label: Text('Nature of Supplies'), size: ColumnSize.L),
          DataColumn2(
            label: Text('GST Rate'),
            size: ColumnSize.S,
            numeric: true,
          ),
          DataColumn2(label: Text('Taxable Value'), numeric: true),
          DataColumn2(label: Text('IGST'), size: ColumnSize.S, numeric: true),
          DataColumn2(label: Text('CGST'), size: ColumnSize.S, numeric: true),
          DataColumn2(label: Text('SGST'), size: ColumnSize.S, numeric: true),
        ],
        rows: grouped.values.map((final entry) {
          return mu.DataRow(
            cells: [
              mu.DataCell(Text(entry['section'])),
              mu.DataCell(Text(entry['nature'])),
              mu.DataCell(
                Text('${(entry['rate'] as double).toStringAsFixed(1)}%'),
              ),
              mu.DataCell(
                Text(
                  (entry['taxable'] as double).toIndianFormat(
                    includeSymbol: true,
                    symbol: currencySymbol,
                  ),
                ),
              ),
              mu.DataCell(
                Text(
                  (entry['igst'] as double).toIndianFormat(
                    includeSymbol: true,
                    symbol: currencySymbol,
                  ),
                ),
              ),
              mu.DataCell(
                Text(
                  (entry['cgst'] as double).toIndianFormat(
                    includeSymbol: true,
                    symbol: currencySymbol,
                  ),
                ),
              ),
              mu.DataCell(
                Text(
                  (entry['sgst'] as double).toIndianFormat(
                    includeSymbol: true,
                    symbol: currencySymbol,
                  ),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Future<void> _exportReport(
    final BuildContext context,
    final List<Invoice> invoices,
  ) async {
    try {
      if (_gstTab == 0) {
        final csvData = await GstrService().generateGstr1CsvAsync(invoices);
        final saveUri = await FilePicker.saveFile(
          dialogTitle: 'Save GSTR-1 CSV',
          fileName: 'GSTR1_$_selectedMonth.csv',
          bytes: Uint8List.fromList(utf8.encode(csvData)),
        );
        String? outputFile = saveUri?.toFilePath();
        if (outputFile != null) {
          if (!outputFile.toLowerCase().endsWith('.csv')) {
            outputFile = '$outputFile.csv';
          }
          await File(outputFile).writeAsString(csvData);
          if (context.mounted) {
            unawaited(
              displayInfoBar(
                context,
                builder: (final context, final close) => InfoBar(
                  title: const Text('Export Complete'),
                  content: Text('GSTR-1 CSV saved to $outputFile'),
                  severity: InfoBarSeverity.success,
                  onClose: close,
                ),
              ),
            );
          }
        }
      } else {
        final csvData = await Gstr3bService().generateGstr3bCsvAsync(invoices);
        final saveUri = await FilePicker.saveFile(
          dialogTitle: 'Save GSTR-3B CSV',
          fileName: 'GSTR3B_$_selectedMonth.csv',
          bytes: Uint8List.fromList(utf8.encode(csvData)),
        );
        String? outputFile = saveUri?.toFilePath();
        if (outputFile != null) {
          if (!outputFile.toLowerCase().endsWith('.csv')) {
            outputFile = '$outputFile.csv';
          }
          await File(outputFile).writeAsString(csvData);
          if (context.mounted) {
            unawaited(
              displayInfoBar(
                context,
                builder: (final context, final close) => InfoBar(
                  title: const Text('Export Complete'),
                  content: Text('GSTR-3B CSV saved to $outputFile'),
                  severity: InfoBarSeverity.success,
                  onClose: close,
                ),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (context.mounted) {
        unawaited(
          displayInfoBar(
            context,
            builder: (final context, final close) => InfoBar(
              title: const Text('Export Failed'),
              content: Text(e.toString()),
              severity: InfoBarSeverity.error,
              onClose: close,
            ),
          ),
        );
      }
    }
  }

  Future<void> _exportExcelReport(
    final BuildContext context,
    final List<Invoice> invoices,
  ) async {
    try {
      final excelBytes = await ExcelExportService().generateInvoiceExcel(
        invoices,
      );
      final savedPath = await ExcelExportService().saveExcelFile(
        excelBytes,
        'Invoices_Export_$_selectedMonth.xlsx',
      );
      if (savedPath != null && context.mounted) {
        unawaited(
          displayInfoBar(
            context,
            builder: (final context, final close) => InfoBar(
              title: const Text('Excel Export Complete'),
              content: Text('Workbook saved successfully to $savedPath'),
              severity: InfoBarSeverity.success,
              onClose: close,
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        unawaited(
          displayInfoBar(
            context,
            builder: (final context, final close) => InfoBar(
              title: const Text('Excel Export Failed'),
              content: Text(e.toString()),
              severity: InfoBarSeverity.error,
              onClose: close,
            ),
          ),
        );
      }
    }
  }

  Future<void> _exportGstr1PortalJson(
    final BuildContext context,
    final List<Invoice> invoices,
  ) async {
    try {
      if (invoices.isEmpty) {
        if (context.mounted) {
          unawaited(
            displayInfoBar(
              context,
              builder: (final context, final close) => InfoBar(
                title: const Text('Export Notice'),
                content: const Text(
                  'No invoices available in selected period to export.',
                ),
                severity: InfoBarSeverity.warning,
                onClose: close,
              ),
            ),
          );
        }
        return;
      }
      final profile = ref.read(businessProfileProvider);
      final savedPath = await GstrService.exportGstr1PortalJson(
        invoices,
        gstin: profile.gstin,
      );
      if (savedPath != null && context.mounted) {
        unawaited(
          displayInfoBar(
            context,
            builder: (final context, final close) => InfoBar(
              title: const Text('GSTR-1 Portal JSON Exported'),
              content: Text(
                'GSTN Offline Tool JSON saved successfully to $savedPath',
              ),
              severity: InfoBarSeverity.success,
              onClose: close,
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        unawaited(
          displayInfoBar(
            context,
            builder: (final context, final close) => InfoBar(
              title: const Text('GSTR-1 JSON Export Failed'),
              content: Text(e.toString()),
              severity: InfoBarSeverity.error,
              onClose: close,
            ),
          ),
        );
      }
    }
  }

  Future<void> _exportBatchEInvoice(
    final BuildContext context,
    final List<Invoice> invoices,
  ) async {
    try {
      if (invoices.isEmpty) {
        if (context.mounted) {
          unawaited(
            displayInfoBar(
              context,
              builder: (final context, final close) => InfoBar(
                title: const Text('Export Notice'),
                content: const Text(
                  'No invoices available in selected period to export.',
                ),
                severity: InfoBarSeverity.warning,
                onClose: close,
              ),
            ),
          );
        }
        return;
      }
      final profile = ref.read(businessProfileProvider);
      final savedPath = await EInvoiceExporter.exportBatchEInvoice(
        invoices,
        profile,
      );
      if (savedPath != null && context.mounted) {
        unawaited(
          displayInfoBar(
            context,
            builder: (final context, final close) => InfoBar(
              title: const Text('Batch E-Invoice Exported'),
              content: Text('E-Invoice JSON saved successfully to $savedPath'),
              severity: InfoBarSeverity.success,
              onClose: close,
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        unawaited(
          displayInfoBar(
            context,
            builder: (final context, final close) => InfoBar(
              title: const Text('E-Invoice Export Failed'),
              content: Text(e.toString()),
              severity: InfoBarSeverity.error,
              onClose: close,
            ),
          ),
        );
      }
    }
  }

  Future<void> _exportBatchEWayBill(
    final BuildContext context,
    final List<Invoice> invoices,
  ) async {
    try {
      if (invoices.isEmpty) {
        if (context.mounted) {
          unawaited(
            displayInfoBar(
              context,
              builder: (final context, final close) => InfoBar(
                title: const Text('Export Notice'),
                content: const Text(
                  'No invoices available in selected period to export.',
                ),
                severity: InfoBarSeverity.warning,
                onClose: close,
              ),
            ),
          );
        }
        return;
      }
      final profile = ref.read(businessProfileProvider);
      final savedPath = await EInvoiceExporter.exportBatchEWayBill(
        invoices,
        profile,
      );
      if (savedPath != null && context.mounted) {
        unawaited(
          displayInfoBar(
            context,
            builder: (final context, final close) => InfoBar(
              title: const Text('Batch E-Way Bill Exported'),
              content: Text('E-Way Bill JSON saved successfully to $savedPath'),
              severity: InfoBarSeverity.success,
              onClose: close,
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        unawaited(
          displayInfoBar(
            context,
            builder: (final context, final close) => InfoBar(
              title: const Text('E-Way Bill Export Failed'),
              content: Text(e.toString()),
              severity: InfoBarSeverity.error,
              onClose: close,
            ),
          ),
        );
      }
    }
  }

  Future<void> _exportTallyXml(
    final BuildContext context,
    final List<Invoice> invoices,
  ) async {
    try {
      if (invoices.isEmpty) {
        if (context.mounted) {
          unawaited(
            displayInfoBar(
              context,
              builder: (final context, final close) => InfoBar(
                title: const Text('Export Notice'),
                content: const Text(
                  'No invoices available in selected period to export.',
                ),
                severity: InfoBarSeverity.warning,
                onClose: close,
              ),
            ),
          );
        }
        return;
      }
      final profile = ref.read(businessProfileProvider);
      final xmlContent = await TallyXmlExportService()
          .generateTallySalesXmlAsync(
            invoices,
            companyName: profile.companyName,
          );
      final bytes = Uint8List.fromList(utf8.encode(xmlContent));
      final timestamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final savedPath = await FileSaver.instance.saveFile(
        name: 'Tally_Vouchers_$timestamp',
        bytes: bytes,
        fileExtension: 'xml',
      );
      if (context.mounted) {
        unawaited(
          displayInfoBar(
            context,
            builder: (final context, final close) => InfoBar(
              title: const Text('Tally XML Exported'),
              content: Text('Tally XML saved successfully to $savedPath'),
              severity: InfoBarSeverity.success,
              onClose: close,
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        unawaited(
          displayInfoBar(
            context,
            builder: (final context, final close) => InfoBar(
              title: const Text('Tally XML Export Failed'),
              content: Text(e.toString()),
              severity: InfoBarSeverity.error,
              onClose: close,
            ),
          ),
        );
      }
    }
  }
}

class SequenceAuditView extends ConsumerWidget {
  const SequenceAuditView({super.key});

  @override
  Widget build(final BuildContext context, final WidgetRef ref) {
    final invoiceListAsync = ref.watch(invoiceListProvider);

    return invoiceListAsync.when(
      loading: () => const Center(child: ProgressRing()),
      error: (final err, final stack) => Center(child: Text("Error: $err")),
      data: (final invoices) {
        final missingSequences = AuditService.detectGaps(invoices);

        if (missingSequences.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(FluentIcons.completed, size: 64, color: Colors.green),
                const SizedBox(height: 16),
                const Text(
                  "No invoice sequence gaps found.",
                  style: TextStyle(fontSize: 18),
                ),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Sequence Gaps Detected",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const Gap(12),
            Expanded(
              child: ListView.separated(
                itemCount: missingSequences.length,
                separatorBuilder: (final _, final _) => const Divider(),
                itemBuilder: (final context, final index) {
                  final missing = missingSequences[index];
                  return ListTile(
                    leading: Icon(FluentIcons.warning, color: Colors.orange),
                    title: Text("Missing Invoice: $missing"),
                    subtitle: const Text(
                      "This invoice number is skipped in your sequence.",
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
