// ignore_for_file: deprecated_member_use
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invobharat/providers/business_profile_provider.dart';
import 'package:invobharat/providers/app_config_provider.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'dart:io'; // NEW
import 'package:path_provider/path_provider.dart'; // NEW
import 'dart:async';

import 'package:invobharat/models/invoice.dart';
import 'package:invobharat/models/payment_transaction.dart';
import 'package:invobharat/models/recurring_profile.dart'; // New
import 'package:invobharat/providers/invoice_repository_provider.dart';
import 'package:invobharat/utils/tds_utils.dart';
import 'package:invobharat/utils/formatters.dart';
import 'package:invobharat/providers/recurring_provider.dart'; // New

import 'package:printing/printing.dart';
import 'package:invobharat/services/email_service.dart'; // NEW
// For settings navigation

import 'package:invobharat/utils/pdf_generator.dart';
import 'package:go_router/go_router.dart';
import 'package:invobharat/services/invoice_actions.dart';
import 'package:invobharat/utils/einvoice_exporter.dart';
import 'package:invobharat/widgets/dialogs/invoice_pdf_preview_dialog.dart';

class InvoiceDetailScreen extends ConsumerStatefulWidget {
  final Invoice invoice;

  const InvoiceDetailScreen({super.key, required this.invoice});

  @override
  ConsumerState<InvoiceDetailScreen> createState() =>
      _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends ConsumerState<InvoiceDetailScreen> {
  late Invoice _invoice;

  @override
  void initState() {
    super.initState();
    _invoice = widget.invoice;
  }

  void _refreshInvoice() async {
    // Reload invoice from repo to get latest state
    final inv = await ref
        .read(invoiceRepositoryProvider)
        .getInvoice(_invoice.id!);
    if (inv != null && mounted) {
      setState(() {
        _invoice = inv;
      });
    }
  }

  void _recordPayment() async {
    final payment = await showDialog<PaymentTransaction>(
      context: context,
      builder: (final ctx) => _PaymentDialog(
        invoiceId: _invoice.id!,
        balanceDue: _invoice.balanceDue,
        taxableValue: _invoice.totalTaxableValue,
      ),
    );

    if (payment != null) {
      final updatedInvoice = _invoice.copyWith(
        payments: [..._invoice.payments, payment],
      );
      await ref.read(invoiceRepositoryProvider).saveInvoice(updatedInvoice);
      _refreshInvoice();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Payment Recorded")));
      }
    }
  }

  @override
  Widget build(final BuildContext context) {
    final profile = ref.watch(businessProfileProvider);
    final currency = profile.currency;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _invoice.invoiceNo.isEmpty ? "Invoice Details" : _invoice.invoiceNo,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: "Preview PDF",
            onPressed: () {
              final profile = ref.read(businessProfileProvider);
              InvoicePdfPreviewDialog.show(
                context,
                invoice: _invoice,
                profile: profile,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.email),
            tooltip: "Send Email",
            onPressed: _sendEmail,
          ),
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () async {
              await context.push('/invoice-form', extra: _invoice);
              _refreshInvoice();
            },
          ),
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: "Share",
            onPressed: () async {
              try {
                final profile = ref.read(businessProfileProvider);
                final showHsn = ref.read(appConfigProvider).showHsnSummaryInPdf;
                final bytes = await generateInvoicePdf(
                  _invoice,
                  profile,
                  showHsnSummary: showHsn,
                );
                await Printing.sharePdf(
                  bytes: bytes,
                  filename: 'invoice_${_invoice.invoiceNo}.pdf',
                );
              } catch (e) {
                debugPrint("Error sharing invoice: $e");
              }
            },
          ),
          PopupMenuButton<String>(
            onSelected: (final val) {
              if (val == 'recurring') _setupRecurring();
              if (val == 'duplicate') _duplicateInvoice();
              if (val == 'archive') _toggleArchive();
              if (val == 'mark_sent') _markAsSent();
              if (val == 'delete') _deleteInvoice();
              if (val == 'export_einvoice') _exportEInvoice();
            },
            itemBuilder: (final context) => [
              const PopupMenuItem(
                value: 'recurring',
                child: Text("Make Recurring"),
              ),
              const PopupMenuItem(
                value: 'duplicate',
                child: Row(
                  children: [
                    Icon(Icons.copy, size: 20),
                    SizedBox(width: 8),
                    Text("Duplicate Invoice"),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'archive',
                child: Text(
                  _invoice.isArchived ? "Unarchive" : "Archive Invoice",
                ),
              ),
              const PopupMenuItem(
                value: 'mark_sent',
                child: Text("Mark as Sent"),
              ),
              const PopupMenuItem(
                value: 'export_einvoice',
                child: Row(
                  children: [
                    Icon(Icons.file_download, size: 20),
                    SizedBox(width: 8),
                    Text("Export E-Invoice JSON"),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Text(
                  "Delete Invoice",
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Total Amount", style: theme.textTheme.bodyMedium),
                    Text(
                      _invoice.grandTotal.toIndianFormat(
                        includeSymbol: true,
                        symbol: currency,
                      ),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                _buildStatusBadge(
                  _invoice.paymentStatus == 'Unpaid'
                      ? _invoice.status
                      : _invoice.paymentStatus,
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Client Info
            Text(
              "Billed To",
              style: theme.textTheme.titleMedium?.copyWith(color: Colors.grey),
            ),
            const SizedBox(height: 4),
            Text(_invoice.receiver.name, style: theme.textTheme.titleLarge),
            Text(_invoice.receiver.address),
            if (_invoice.receiver.gstin.isNotEmpty)
              Text("GSTIN: ${_invoice.receiver.gstin}"),
            if (_invoice.poNumber != null && _invoice.poNumber!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Text(
                  "PO Number: ${_invoice.poNumber}",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),

            const SizedBox(height: 24),

            // Items
            Text(
              "Items",
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _invoice.items.length,
                separatorBuilder: (_, final _) => const Divider(height: 1),
                itemBuilder: (final context, final index) {
                  final item = _invoice.items[index];
                  return ListTile(
                    title: Text(item.description),
                    subtitle: Text(
                      "${item.quantity} x ${item.amount.toIndianFormat(includeSymbol: true, symbol: currency)}",
                    ),
                    trailing: Text(
                      item.totalAmount.toIndianFormat(
                        includeSymbol: true,
                        symbol: currency,
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 24),

            // Payments Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Payments",
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (_invoice.balanceDue > 0.1)
                  Row(
                    children: [
                      TextButton(
                        onPressed: _markAsPaid,
                        child: const Text(
                          "Mark Paid",
                          style: TextStyle(color: Colors.green),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _recordPayment,
                        icon: const Icon(Icons.add),
                        label: const Text("Record Payment"),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _invoice.payments.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: Text("No payments recorded yet")),
                  )
                : Card(
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _invoice.payments.length,
                      separatorBuilder: (_, final _) =>
                          const Divider(height: 1),
                      itemBuilder: (final context, final index) {
                        final p = _invoice.payments[index];
                        final tdsText = p.tdsDeducted > 0
                            ? " (TDS: ${p.tdsDeducted.toIndianFormat(includeSymbol: true, symbol: currency)})"
                            : "";
                        return ListTile(
                          leading: const Icon(
                            Icons.payment,
                            color: Colors.green,
                          ),
                          title: Text(
                            "${p.amount.toIndianFormat(includeSymbol: true, symbol: currency)}$tdsText",
                          ),
                          subtitle: Text(
                            "${DateFormat('dd MMM yyyy').format(p.date)} • ${p.paymentMode}",
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            tooltip: "Delete Payment",
                            onPressed: () async {
                              final updated = _invoice.copyWith(
                                payments: _invoice.payments
                                    .where((final item) => item.id != p.id)
                                    .toList(),
                              );
                              await ref
                                  .read(invoiceRepositoryProvider)
                                  .saveInvoice(updated);
                              _refreshInvoice();
                              ref.invalidate(invoiceListProvider);
                            },
                          ),
                        );
                      },
                    ),
                  ),

            const SizedBox(height: 16),
            // Balance Due
            if (_invoice.balanceDue > 0)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Balance Due",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.red,
                      ),
                    ),
                    Text(
                      _invoice.balanceDue.toIndianFormat(
                        includeSymbol: true,
                        symbol: currency,
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.red,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(final String status) {
    Color color;
    switch (status) {
      case 'Paid':
        color = Colors.green;
        break;
      case 'Partial':
        color = Colors.orange;
        break;
      case 'Overdue':
        color = Colors.red;
        break;
      case 'Sent':
        color = Colors.blue;
        break;
      case 'Draft':
      default:
        color = Colors.grey;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Text(
        status,
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }

  void _duplicateInvoice() async {
    try {
      final newInv = await InvoiceActions.duplicateInvoice(ref, _invoice);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Invoice duplicated as ${newInv.invoiceNo}")),
        );
        await context.push('/invoice-form', extra: newInv);
        _refreshInvoice();
        ref.invalidate(invoiceListProvider);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to duplicate invoice: $e")),
        );
      }
    }
  }

  void _setupRecurring() async {
    final activeProfileId = ref.read(activeProfileIdProvider);
    if (activeProfileId.isEmpty) return;

    RecurringInterval interval = RecurringInterval.monthly;
    DateTime startDate = DateTime.now().add(const Duration(days: 30));

    final result = await showDialog<bool>(
      context: context,
      builder: (final ctx) => StatefulBuilder(
        builder: (final context, final setState) => AlertDialog(
          title: const Text("Setup Recurring Invoice"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<RecurringInterval>(
                key: ValueKey(interval),
                initialValue: interval,
                decoration: const InputDecoration(labelText: "Interval"),
                items: RecurringInterval.values
                    .map(
                      (final e) => DropdownMenuItem(
                        value: e,
                        child: Text(e.name.toUpperCase()),
                      ),
                    )
                    .toList(),
                onChanged: (final val) => setState(() => interval = val!),
              ),
              const SizedBox(height: 16),
              InputDecorator(
                decoration: const InputDecoration(labelText: "Next Run Date"),
                child: InkWell(
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: startDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(
                        const Duration(days: 365 * 2),
                      ),
                    );
                    if (d != null) setState(() => startDate = d);
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('dd MMM yyyy').format(startDate),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        "Defaults to 30 days from now",
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("Save"),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      final base = _invoice.copyWith(
        payments: [],
        id: null,
        invoiceNo: '',
        invoiceDate: DateTime.now(),
      ); // Template
      final profile = RecurringProfile(
        id: const Uuid().v4(),
        profileId: activeProfileId,
        interval: interval,
        nextRunDate: startDate,
        baseInvoice: base,
      );

      await ref.read(recurringListProvider.notifier).addProfile(profile);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Recurring Profile Created")),
        );
      }
    }
  }

  void _toggleArchive() async {
    final updated = _invoice.copyWith(isArchived: !_invoice.isArchived);
    await ref.read(invoiceRepositoryProvider).saveInvoice(updated);
    _refreshInvoice();
    ref.invalidate(invoiceListProvider); // Refresh list
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            updated
                    .isArchived // Fixed: Use updated state
                ? "Invoice Archived"
                : "Invoice Unarchived",
          ),
        ),
      );
    }
  }

  void _markAsSent() async {
    await InvoiceActions.markAsSent(ref, _invoice);
    _refreshInvoice();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Invoice marked as Sent")));
    }
  }

  void _markAsPaid() async {
    // Show dialog instead of hardcoding Cash
    _recordPayment();
  }

  void _deleteInvoice() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (final ctx) => AlertDialog(
        title: const Text("Delete Invoice?"),
        content: Text("Are you sure you want to delete ${_invoice.invoiceNo}?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(invoiceRepositoryProvider).deleteInvoice(_invoice.id!);
      ref.invalidate(invoiceListProvider);
      if (mounted) {
        Navigator.pop(context); // Go back to list
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Invoice deleted")));
      }
    }
  }

  void _exportEInvoice() async {
    try {
      final profile = ref.read(businessProfileProvider);
      final path = await EInvoiceExporter.exportEInvoice(_invoice, profile);
      if (mounted && path != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("E-Invoice exported successfully to $path")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to export E-Invoice: $e")),
        );
      }
    }
  }

  Future<void> _sendEmail() async {
    // Check settings first
    final settings = await EmailService.getSettingsStatic();

    if (settings == null) {
      if (!mounted) return;
      final configNow = await showDialog<bool>(
        context: context,
        builder: (final ctx) => AlertDialog(
          title: const Text("Email Configuration Missing"),
          content: const Text(
            "You need to configure SMTP settings to send emails.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Cancel"),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("Configure Now"),
            ),
          ],
        ),
      );

      if (configNow == true && mounted) {
        await context.push('/settings');
        if (mounted) await _sendEmail();
      }
      return;
    }

    // Guard: Check if receiver has an email
    if (_invoice.receiver.email.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Recipient email is missing. Please add an email address to the client.",
          ),
        ),
      );
      return;
    }

    if (!mounted) return;

    // Show sending dialog
    unawaited(
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (final ctx) =>
            const Center(child: CircularProgressIndicator()),
      ),
    );

    try {
      final profile = ref.read(businessProfileProvider);
      final showHsn = ref.read(appConfigProvider).showHsnSummaryInPdf;
      final pdfBytes = await generateInvoicePdf(
        _invoice,
        profile,
        showHsnSummary: showHsn,
      );

      // Save temp file and send email
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/invoice_${_invoice.invoiceNo}.pdf');
      await file.writeAsBytes(pdfBytes);
      await EmailService.sendInvoiceEmail(
        settings: settings,
        invoice: _invoice,
        pdfFile: file,
        subject: 'Invoice ${_invoice.invoiceNo} from ${profile.companyName}',
        body: 'Please find attached invoice ${_invoice.invoiceNo}.',
        recipientEmail: _invoice.receiver.email.isNotEmpty
            ? _invoice.receiver.email
            : "",
      );

      if (mounted) {
        Navigator.pop(context); // Close loading
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Email Sent Successfully!")),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Close loading
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Failed: $e")));
      }
    }
  }
}

class _PaymentDialog extends ConsumerStatefulWidget {
  final String invoiceId;
  final double balanceDue;
  final double? taxableValue;

  const _PaymentDialog({
    required this.invoiceId,
    required this.balanceDue,
    this.taxableValue,
  });

  @override
  ConsumerState<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends ConsumerState<_PaymentDialog> {
  final _amountCtrl = TextEditingController();
  final _tdsCtrl = TextEditingController(text: '0.00');
  final _notesCtrl = TextEditingController();
  String _mode = 'Cash';
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    _amountCtrl.text = widget.balanceDue.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _tdsCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) {
    final currency = ref.watch(
      businessProfileProvider.select((final p) => p.currency),
    );
    return AlertDialog(
      title: const Text("Record Payment"),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _amountCtrl,
              decoration: InputDecoration(
                labelText: "Amount Received",
                prefixText: currency,
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _tdsCtrl,
              decoration: InputDecoration(
                labelText: "TDS Deducted (Optional)",
                prefixText: currency,
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final preset in TdsUtils.defaultPresets)
                  ActionChip(
                    label: Text(
                      preset.label,
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () {
                      final calc = TdsUtils.calculate(
                        balanceDue: widget.balanceDue,
                        ratePercent: preset.ratePercent,
                        taxableBase: widget.taxableValue,
                      );
                      setState(() {
                        _tdsCtrl.text = calc.tdsAmount.toStringAsFixed(2);
                        _amountCtrl.text = calc.netCashAmount.toStringAsFixed(
                          2,
                        );
                      });
                    },
                  ),
                ActionChip(
                  label: const Text('Clear', style: TextStyle(fontSize: 11)),
                  onPressed: () {
                    setState(() {
                      _tdsCtrl.text = '0.00';
                      _amountCtrl.text = widget.balanceDue.toStringAsFixed(2);
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              key: ValueKey(_mode),
              initialValue: _mode, // Reverted
              decoration: const InputDecoration(labelText: "Payment Mode"),
              items: ['Cash', 'UPI', 'Bank Transfer', 'Cheque']
                  .map((final e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (final val) => setState(() => _mode = val!),
            ),
            const SizedBox(height: 16),
            InputDecorator(
              decoration: const InputDecoration(labelText: "Date"),
              child: InkWell(
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) setState(() => _date = d);
                },
                child: Text(DateFormat('dd/MM/yyyy').format(_date)),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(labelText: "Notes (Optional)"),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        ElevatedButton(
          onPressed: () {
            final amt = double.tryParse(_amountCtrl.text) ?? 0.0;
            final tds = double.tryParse(_tdsCtrl.text) ?? 0.0;
            if (amt <= 0 && tds <= 0) return;

            final payment = PaymentTransaction(
              id: const Uuid().v4(),
              invoiceId: widget.invoiceId,
              date: _date,
              amount: amt < 0 ? 0.0 : amt,
              tdsDeducted: tds < 0 ? 0.0 : tds,
              paymentMode: _mode,
              notes: _notesCtrl.text,
            );
            Navigator.pop(context, payment);
          },
          child: const Text("Save"),
        ),
      ],
    );
  }
}
