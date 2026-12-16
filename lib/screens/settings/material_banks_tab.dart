import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:indian_formatters/indian_formatters.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'package:invobharat/models/bank_account.dart' as bank_model;
import 'package:invobharat/providers/bank_provider.dart';
import 'package:invobharat/providers/business_profile_provider.dart';

class MaterialBanksTab extends ConsumerWidget {
  const MaterialBanksTab({super.key});

  @override
  Widget build(final BuildContext context, final WidgetRef ref) {
    final banksAsync = ref.watch(bankListProvider);
    return banksAsync.when(
      data: (final banks) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  "Bank Accounts",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _showAddEditBankDialog(context, ref),
                icon: const Icon(Icons.add),
                label: const Text("Add Bank"),
              ),
            ],
          ),
          if (banks.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32.0),
                child: Text("No bank accounts found. Add one to get started."),
              ),
            )
          else
            ...banks.map(
              (final bank) => Card(
                child: ListTile(
                  leading: const Icon(Icons.account_balance),
                  title: Text(bank.bankName),
                  subtitle: Text("${bank.accountNo} (${bank.ifscCode})"),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (bank.isDefault)
                        const Tooltip(
                          message: "Default Bank",
                          child: Icon(Icons.star, color: Colors.amber),
                        ),
                      IconButton(
                        icon: const Icon(Icons.edit),
                        onPressed: () =>
                            _showAddEditBankDialog(context, ref, bank: bank),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _confirmDeleteBank(context, ref, bank),
                      ),
                    ],
                  ),
                  onTap: () {
                    if (!bank.isDefault) {
                      ref
                          .read(bankListProvider.notifier)
                          .setDefaultBank(bank.id);
                    }
                  },
                ),
              ),
            ),
        ],
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (final err, final stack) => Center(child: Text("Error: $err")),
    );
  }

  Future<void> _showAddEditBankDialog(
    final BuildContext context,
    final WidgetRef ref, {
    final bank_model.BankAccount? bank,
  }) async {
    final nameCtrl = TextEditingController(text: bank?.bankName);
    final accCtrl = TextEditingController(text: bank?.accountNo);
    final ifscCtrl = TextEditingController(text: bank?.ifscCode);
    final branchCtrl = TextEditingController(text: bank?.branch);

    final result = await showDialog<bool>(
      context: context,
      builder: (final context) => AlertDialog(
        title: Text(bank == null ? "Add Bank Account" : "Edit Bank Account"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: "Bank Name"),
                textCapitalization: TextCapitalization.words,
              ),
              TextField(
                controller: accCtrl,
                decoration: const InputDecoration(labelText: "Account Number"),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: ifscCtrl,
                decoration: const InputDecoration(labelText: "IFSC Code"),
                textCapitalization: TextCapitalization.characters,
                onChanged: (final val) {
                  if (val.length >= 4) {
                    final b = IndianValidators.getBankFromIFSC(val);
                    if (b != null) nameCtrl.text = b;
                  }
                },
              ),
              TextField(
                controller: branchCtrl,
                decoration: const InputDecoration(labelText: "Branch Name"),
                textCapitalization: TextCapitalization.words,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(bank == null ? "Add" : "Save"),
          ),
        ],
      ),
    );

    if (result == true) {
      final profile = ref.read(businessProfileProvider);
      final newBank = bank_model.BankAccount(
        id: bank?.id ?? const Uuid().v4(),
        profileId: profile.id,
        bankName: nameCtrl.text.trim(),
        accountNo: accCtrl.text.trim(),
        ifscCode: ifscCtrl.text.trim(),
        branch: branchCtrl.text.trim(),
        isDefault: bank?.isDefault ?? false,
      );
      await ref.read(bankListProvider.notifier).saveBank(newBank);
    }

    nameCtrl.dispose();
    accCtrl.dispose();
    ifscCtrl.dispose();
    branchCtrl.dispose();
  }

  Future<void> _confirmDeleteBank(
    final BuildContext context,
    final WidgetRef ref,
    final bank_model.BankAccount bank,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (final context) => AlertDialog(
        title: const Text("Delete Bank?"),
        content: Text(
          "Are you sure you want to delete '${bank.bankName} - ${bank.accountNo}'?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(bankListProvider.notifier).deleteBank(bank.id);
    }
  }
}
