import 'package:flutter_test/flutter_test.dart';
import 'package:invobharat/models/invoice.dart';
import 'package:invobharat/models/payment_transaction.dart';
import 'package:invobharat/providers/tds_report_provider.dart';

void main() {
  Invoice makeInvoice({
    required final String id,
    required final String invoiceNo,
    required final String clientName,
    required final String clientGstin,
    required final List<PaymentTransaction> payments,
  }) {
    return Invoice(
      id: id,
      supplier: const Supplier(name: 'My Biz', gstin: '27AAAAA0000A1Z5'),
      receiver: Receiver(name: clientName, gstin: clientGstin),
      invoiceNo: invoiceNo,
      invoiceDate: DateTime(2026, 5, 10),
      items: const [InvoiceItem(description: 'Consulting', amount: 10000)],
      payments: payments,
    );
  }

  group('indianFinancialYearLabel', () {
    test('maps Jan-Mar to previous start year', () {
      expect(indianFinancialYearLabel(DateTime(2026, 3, 31)), 'FY 2025-26');
    });

    test('maps Apr-Dec to current start year', () {
      expect(indianFinancialYearLabel(DateTime(2026, 4)), 'FY 2026-27');
    });
  });

  group('buildTdsReportState', () {
    test('aggregates TDS entries by client and filters by FY', () {
      final invoices = [
        makeInvoice(
          id: 'inv-1',
          invoiceNo: 'INV-001',
          clientName: 'Acme Corp',
          clientGstin: '27BBBBB1111B1Z5',
          payments: [
            PaymentTransaction(
              id: 'p-1',
              invoiceId: 'inv-1',
              date: DateTime(2026, 5, 15),
              amount: 10800,
              tdsDeducted: 1000,
              paymentMode: 'Bank Transfer',
            ),
          ],
        ),
        makeInvoice(
          id: 'inv-2',
          invoiceNo: 'INV-002',
          clientName: 'Beta Ltd',
          clientGstin: '29CCCCC2222C1Z5',
          payments: [
            PaymentTransaction(
              id: 'p-2',
              invoiceId: 'inv-2',
              date: DateTime(2026, 2, 10),
              amount: 11600,
              tdsDeducted: 200,
              paymentMode: 'UPI',
            ),
            PaymentTransaction(
              id: 'p-3',
              invoiceId: 'inv-2',
              date: DateTime(2026, 2, 12),
              amount: 500,
              paymentMode: 'Cash',
            ),
          ],
        ),
      ];

      final allState = buildTdsReportState(invoices, 'All');
      expect(allState.entries.length, 2);
      expect(allState.totalTdsDeducted, 1200.0);
      expect(allState.totalNetReceived, 22400.0);
      expect(allState.clientSummaries.length, 2);
      expect(allState.clientSummaries.first.clientName, 'Acme Corp');

      final fy2526 = buildTdsReportState(invoices, 'FY 2025-26');
      expect(fy2526.entries.length, 1);
      expect(fy2526.totalTdsDeducted, 200.0);
      expect(fy2526.clientSummaries.single.clientName, 'Beta Ltd');

      final csv = fy2526.toCsv();
      expect(csv, contains('INV-002'));
      expect(csv, contains('200.00'));
    });
  });
}
