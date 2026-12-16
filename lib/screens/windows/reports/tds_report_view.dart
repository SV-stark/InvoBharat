import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:intl/intl.dart';
import 'package:invobharat/providers/business_profile_provider.dart';
import 'package:invobharat/providers/tds_report_provider.dart';
import 'package:invobharat/utils/formatters.dart';

class TdsReportView extends ConsumerWidget {
  const TdsReportView({super.key});

  @override
  Widget build(final BuildContext context, final WidgetRef ref) {
    final reportAsync = ref.watch(tdsReportProvider);
    final currency = ref.watch(
      businessProfileProvider.select((final p) => p.currency),
    );
    final theme = FluentTheme.of(context);
    final dateFmt = DateFormat('dd MMM yyyy');

    return reportAsync.when(
      loading: () => const Center(child: ProgressRing()),
      error: (final err, final _) =>
          Center(child: Text('Error loading TDS report: $err')),
      data: (final report) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Financial Year:',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const Gap(10),
              ComboBox<String>(
                value: report.selectedFy,
                items: report.availableFys
                    .map((final fy) => ComboBoxItem(value: fy, child: Text(fy)))
                    .toList(),
                onChanged: (final val) {
                  if (val != null) {
                    ref.read(tdsReportFyProvider.notifier).setFy(val);
                  }
                },
              ),
              const Spacer(),
              FilledButton(
                onPressed: report.entries.isEmpty
                    ? null
                    : () async {
                        final csv = report.toCsv();
                        final bytes = Uint8List.fromList(utf8.encode(csv));
                        final suffix = report.selectedFy
                            .toLowerCase()
                            .replaceAll(' ', '_');
                        await FileSaver.instance.saveFile(
                          name: 'tds_26as_reconciliation_$suffix',
                          bytes: bytes,
                          fileExtension: 'csv',
                          mimeType: MimeType.csv,
                        );
                        if (!context.mounted) return;
                        await displayInfoBar(
                          context,
                          builder: (final ctx, final close) => InfoBar(
                            title: const Text('Exported'),
                            content: const Text(
                              'TDS 26AS reconciliation CSV saved.',
                            ),
                            severity: InfoBarSeverity.success,
                            onClose: close,
                          ),
                        );
                      },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(FluentIcons.download, size: 14),
                    Gap(6),
                    Text('Export 26AS CSV'),
                  ],
                ),
              ),
            ],
          ),
          const Gap(16),
          Row(
            children: [
              Expanded(
                child: _TdsSummaryCard(
                  title: 'Total TDS Deducted (26AS Credit)',
                  value: report.totalTdsDeducted.toIndianFormat(
                    includeSymbol: true,
                    symbol: currency,
                  ),
                  accentColor: theme.accentColor,
                ),
              ),
              const Gap(12),
              Expanded(
                child: _TdsSummaryCard(
                  title: 'Net Cash Received (After TDS)',
                  value: report.totalNetReceived.toIndianFormat(
                    includeSymbol: true,
                    symbol: currency,
                  ),
                  accentColor: Colors.green,
                ),
              ),
              const Gap(12),
              Expanded(
                child: _TdsSummaryCard(
                  title: 'Deducting Clients / Entries',
                  value:
                      '${report.clientSummaries.length} clients (${report.entries.length} txns)',
                  accentColor: Colors.blue,
                ),
              ),
            ],
          ),
          const Gap(16),
          Expanded(
            child: report.entries.isEmpty
                ? const Center(
                    child: Text(
                      'No TDS deductions recorded for the selected period.',
                    ),
                  )
                : ListView(
                    children: [
                      const Text(
                        'Client-wise TDS Summary',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Gap(8),
                      for (final client in report.clientSummaries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Expander(
                            header: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        client.clientName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (client.clientGstin.isNotEmpty)
                                        Text(
                                          'GSTIN: ${client.clientGstin}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: theme.inactiveColor,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  'TDS: ${client.totalTdsDeducted.toIndianFormat(includeSymbol: true, symbol: currency)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: theme.accentColor,
                                  ),
                                ),
                                const Gap(16),
                                Text(
                                  '${client.entries.length} payment(s)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.inactiveColor,
                                  ),
                                ),
                              ],
                            ),
                            content: Column(
                              children: [
                                for (final entry in client.entries)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 105,
                                          child: Text(
                                            dateFmt.format(entry.paymentDate),
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 130,
                                          child: Text(
                                            entry.invoiceNo,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: Text(
                                            entry.notes.isNotEmpty
                                                ? '${entry.paymentMode} • ${entry.notes}'
                                                : entry.paymentMode,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: theme.inactiveColor,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Text(
                                          'TDS: ${entry.tdsDeducted.toIndianFormat(includeSymbol: true, symbol: currency)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const Gap(16),
                                        Text(
                                          'Net: ${entry.netReceived.toIndianFormat(includeSymbol: true, symbol: currency)}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _TdsSummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final Color accentColor;

  const _TdsSummaryCard({
    required this.title,
    required this.value,
    required this.accentColor,
  });

  @override
  Widget build(final BuildContext context) {
    return Card(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: FluentTheme.of(context).inactiveColor,
            ),
          ),
          const Gap(6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: accentColor,
            ),
          ),
        ],
      ),
    );
  }
}
