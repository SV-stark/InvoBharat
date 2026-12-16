import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:invobharat/models/invoice.dart';
import 'package:invobharat/providers/invoice_repository_provider.dart';

class TdsEntry {
  final String invoiceId;
  final String invoiceNo;
  final DateTime invoiceDate;
  final DateTime paymentDate;
  final String clientName;
  final String clientGstin;
  final double taxableValue;
  final double tdsDeducted;
  final double netReceived;
  final String paymentMode;
  final String notes;

  const TdsEntry({
    required this.invoiceId,
    required this.invoiceNo,
    required this.invoiceDate,
    required this.paymentDate,
    required this.clientName,
    required this.clientGstin,
    required this.taxableValue,
    required this.tdsDeducted,
    required this.netReceived,
    required this.paymentMode,
    required this.notes,
  });
}

class TdsClientSummary {
  final String clientName;
  final String clientGstin;
  final double totalTaxableValue;
  final double totalTdsDeducted;
  final double totalNetReceived;
  final List<TdsEntry> entries;

  const TdsClientSummary({
    required this.clientName,
    required this.clientGstin,
    required this.totalTaxableValue,
    required this.totalTdsDeducted,
    required this.totalNetReceived,
    required this.entries,
  });
}

class TdsReportState {
  final String selectedFy;
  final List<String> availableFys;
  final double totalTdsDeducted;
  final double totalNetReceived;
  final List<TdsEntry> entries;
  final List<TdsClientSummary> clientSummaries;

  const TdsReportState({
    required this.selectedFy,
    required this.availableFys,
    required this.totalTdsDeducted,
    required this.totalNetReceived,
    required this.entries,
    required this.clientSummaries,
  });

  String toCsv() {
    final buf = StringBuffer();
    buf.writeln(
      'Payment Date,Invoice No,Invoice Date,Client Name,Client GSTIN,Taxable Value,TDS Deducted,Net Received,Mode,Notes',
    );
    final df = DateFormat('yyyy-MM-dd');
    for (final e in entries) {
      final escapedClient = '"${e.clientName.replaceAll('"', '""')}"';
      final escapedNotes = '"${e.notes.replaceAll('"', '""')}"';
      buf.writeln(
        '${df.format(e.paymentDate)},${e.invoiceNo},${df.format(e.invoiceDate)},$escapedClient,${e.clientGstin},${e.taxableValue.toStringAsFixed(2)},${e.tdsDeducted.toStringAsFixed(2)},${e.netReceived.toStringAsFixed(2)},${e.paymentMode},$escapedNotes',
      );
    }
    return buf.toString();
  }
}

String indianFinancialYearLabel(final DateTime date) {
  final startYear = date.month >= 4 ? date.year : date.year - 1;
  final endYearShort = (startYear + 1) % 100;
  return 'FY $startYear-${endYearShort.toString().padLeft(2, '0')}';
}

class TdsReportFyNotifier extends Notifier<String> {
  @override
  String build() => 'All';

  void setFy(final String fy) {
    state = fy;
  }
}

final tdsReportFyProvider = NotifierProvider<TdsReportFyNotifier, String>(
  TdsReportFyNotifier.new,
);

final tdsReportProvider = Provider<AsyncValue<TdsReportState>>((final ref) {
  final invoicesAsync = ref.watch(invoiceListProvider);
  final selectedFy = ref.watch(tdsReportFyProvider);

  return invoicesAsync.whenData(
    (final invoices) => buildTdsReportState(invoices, selectedFy),
  );
});

TdsReportState buildTdsReportState(
  final List<Invoice> invoices,
  final String selectedFy,
) {
  final allEntries = <TdsEntry>[];
  final fySet = <String>{indianFinancialYearLabel(DateTime.now())};

  for (final inv in invoices) {
    for (final p in inv.payments) {
      if (p.tdsDeducted <= 0) continue;
      final fy = indianFinancialYearLabel(p.date);
      fySet.add(fy);
      if (selectedFy != 'All' && fy != selectedFy) continue;
      allEntries.add(
        TdsEntry(
          invoiceId: inv.id ?? '',
          invoiceNo: inv.invoiceNo,
          invoiceDate: inv.invoiceDate,
          paymentDate: p.date,
          clientName: inv.receiver.name,
          clientGstin: inv.receiver.gstin,
          taxableValue: inv.totalTaxableValue,
          tdsDeducted: p.tdsDeducted,
          netReceived: p.amount,
          paymentMode: p.paymentMode,
          notes: p.notes ?? '',
        ),
      );
    }
  }

  allEntries.sort((final a, final b) => b.paymentDate.compareTo(a.paymentDate));

  final grouped = <String, List<TdsEntry>>{};
  for (final e in allEntries) {
    final key = '${e.clientName}|${e.clientGstin}';
    grouped.putIfAbsent(key, () => []).add(e);
  }

  final clientSummaries =
      grouped.values.map((final group) {
        final first = group.first;
        final seenInvoices = <String>{};
        double taxable = 0;
        double tds = 0;
        double net = 0;
        for (final e in group) {
          if (seenInvoices.add(
            e.invoiceId.isEmpty ? e.invoiceNo : e.invoiceId,
          )) {
            taxable += e.taxableValue;
          }
          tds += e.tdsDeducted;
          net += e.netReceived;
        }
        return TdsClientSummary(
          clientName: first.clientName,
          clientGstin: first.clientGstin,
          totalTaxableValue: taxable,
          totalTdsDeducted: tds,
          totalNetReceived: net,
          entries: group,
        );
      }).toList()..sort(
        (final a, final b) => b.totalTdsDeducted.compareTo(a.totalTdsDeducted),
      );

  final totalTds = allEntries.fold<double>(
    0,
    (final s, final e) => s + e.tdsDeducted,
  );
  final totalNet = allEntries.fold<double>(
    0,
    (final s, final e) => s + e.netReceived,
  );
  final fys = [
    'All',
    ...fySet.toList()..sort((final a, final b) => b.compareTo(a)),
  ];

  return TdsReportState(
    selectedFy: fys.contains(selectedFy) ? selectedFy : 'All',
    availableFys: fys,
    totalTdsDeducted: totalTds,
    totalNetReceived: totalNet,
    entries: allEntries,
    clientSummaries: clientSummaries,
  );
}
