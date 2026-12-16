import 'package:fluent_ui/fluent_ui.dart' show PaneDisplayMode;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import 'dart:async';
import 'package:gap/gap.dart';

import 'package:invobharat/providers/app_config_provider.dart';
import 'package:invobharat/providers/business_profile_provider.dart';
import 'package:invobharat/providers/invoice_series_provider.dart';
import 'package:invobharat/providers/theme_provider.dart';

import 'package:invobharat/widgets/about_tab.dart';
import 'package:go_router/go_router.dart';
import 'package:invobharat/utils/formatters.dart';
import 'package:invobharat/utils/validators.dart';
import 'package:invobharat/utils/gst_utils.dart';
import 'package:flutter/services.dart';

import 'package:invobharat/screens/settings/custom_color_picker_dialog.dart';
import 'package:invobharat/screens/settings/material_backup_tab.dart';
import 'package:invobharat/screens/settings/material_banks_tab.dart';
import 'package:invobharat/screens/settings/material_email_tab.dart';
import 'package:invobharat/screens/settings/material_profiles_tab.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  // General & Invoice Config Controllers
  late TextEditingController _nameController;
  late TextEditingController _addressController;
  late TextEditingController _gstinController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _stateController;
  late TextEditingController _seriesController;
  late TextEditingController _sequenceController;
  late TextEditingController _termsController;
  late TextEditingController _notesController;
  late TextEditingController _currencyController;
  // Bank Details
  late TextEditingController _bankNameController;
  late TextEditingController _accountNumberController;
  late TextEditingController _ifscCodeController;
  late TextEditingController _branchNameController;
  // UPI
  late TextEditingController _upiIdController;
  late TextEditingController _upiNameController;
  late TextEditingController _panController;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  bool _controllersInitialized = false;

  void _loadProfileData() {
    final profile = ref.read(businessProfileProvider);
    if (!_controllersInitialized) {
      _nameController = TextEditingController(text: profile.companyName);
      _addressController = TextEditingController(text: profile.address);
      _gstinController = TextEditingController(text: profile.gstin);
      _emailController = TextEditingController(text: profile.email);
      _phoneController = TextEditingController(text: profile.phone);
      _stateController = TextEditingController(text: profile.state);
      _seriesController = TextEditingController(text: profile.invoiceSeries);
      _sequenceController = TextEditingController(
        text: profile.invoiceSequence.toString(),
      );
      _termsController = TextEditingController(
        text: profile.termsAndConditions,
      );
      _notesController = TextEditingController(text: profile.defaultNotes);
      _currencyController = TextEditingController(text: profile.currency);
      _bankNameController = TextEditingController(text: profile.bankName);
      _accountNumberController = TextEditingController(text: profile.accountNo);
      _ifscCodeController = TextEditingController(text: profile.ifscCode);
      _branchNameController = TextEditingController(text: profile.branch);
      _upiIdController = TextEditingController(text: profile.upiId);
      _upiNameController = TextEditingController(text: profile.upiName);
      _panController = TextEditingController(text: profile.pan);
      _controllersInitialized = true;
    } else {
      _nameController.text = profile.companyName;
      _addressController.text = profile.address;
      _gstinController.text = profile.gstin;
      _emailController.text = profile.email;
      _phoneController.text = profile.phone;
      _stateController.text = profile.state;
      _seriesController.text = profile.invoiceSeries;
      _sequenceController.text = profile.invoiceSequence.toString();
      _termsController.text = profile.termsAndConditions;
      _notesController.text = profile.defaultNotes;
      _currencyController.text = profile.currency;
      _bankNameController.text = profile.bankName;
      _accountNumberController.text = profile.accountNo;
      _ifscCodeController.text = profile.ifscCode;
      _branchNameController.text = profile.branch;
      _upiIdController.text = profile.upiId;
      _upiNameController.text = profile.upiName;
      _panController.text = profile.pan;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _gstinController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _stateController.dispose();
    _seriesController.dispose();
    _sequenceController.dispose();
    _termsController.dispose();
    _notesController.dispose();
    _currencyController.dispose();
    _bankNameController.dispose();
    _accountNumberController.dispose();
    _ifscCodeController.dispose();
    _branchNameController.dispose();
    _upiIdController.dispose();
    _upiNameController.dispose();
    _panController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState!.validate()) {
      final currentProfile = ref.read(businessProfileProvider);
      final newProfile = currentProfile.copyWith(
        companyName: _nameController.text,
        address: _addressController.text,
        gstin: _gstinController.text,
        email: _emailController.text,
        phone: _phoneController.text,
        state: _stateController.text,
        invoiceSeries: _seriesController.text,
        invoiceSequence: int.tryParse(_sequenceController.text) ?? 1,
        termsAndConditions: _termsController.text,
        defaultNotes: _notesController.text,
        currency: _currencyController.text,
        bankName: _bankNameController.text,
        accountNo: _accountNumberController.text,
        ifscCode: _ifscCodeController.text,
        branch: _branchNameController.text,
        upiId: _upiIdController.text,
        upiName: _upiNameController.text,
        pan: _panController.text,
      );
      await ref
          .read(businessProfileListProvider.notifier)
          .updateProfile(newProfile);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Settings Saved')));
      }
    }
  }

  Future<void> _pickLogo() async {
    try {
      final result = await FilePicker.pickFile(type: FileType.image);

      if (result != null && result.path != null) {
        final currentProfile = ref.read(businessProfileProvider);
        final newProfile = currentProfile.copyWith(logoPath: result.path!);
        await ref
            .read(businessProfileListProvider.notifier)
            .updateProfile(newProfile);
        setState(() {});
      }
    } catch (e) {
      debugPrint("Error picking logo: $e");
    }
  }

  Future<void> _pickSignature() async {
    try {
      final result = await FilePicker.pickFile(type: FileType.image);

      if (result != null && result.path != null) {
        final currentProfile = ref.read(businessProfileProvider);
        final newProfile = currentProfile.copyWith(signaturePath: result.path!);
        await ref
            .read(businessProfileListProvider.notifier)
            .updateProfile(newProfile);
        setState(() {});
      }
    } catch (e) {
      debugPrint("Error picking signature: $e");
    }
  }

  @override
  Widget build(final BuildContext context) {
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Settings"),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: "General", icon: Icon(Icons.settings)),
              Tab(text: "Banks", icon: Icon(Icons.account_balance)),
              Tab(text: "Profiles", icon: Icon(Icons.business)),
              Tab(text: "Backup", icon: Icon(Icons.backup)),
              Tab(text: "Email", icon: Icon(Icons.email)),
              Tab(text: "About", icon: Icon(Icons.info_outline)),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildGeneralSettings(),
            const MaterialBanksTab(),
            MaterialProfilesTab(
              onProfileChanged: () {
                _loadProfileData();
                setState(() {});
              },
            ),
            MaterialBackupTab(
              onRestoreCompleted: () {
                _loadProfileData();
                setState(() {});
              },
            ),
            const MaterialEmailTab(),
            const AboutTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildGeneralSettings() {
    final profile = ref.watch(businessProfileProvider);
    final themeMode = ref.watch(themeProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader("Appearance"),
            ListTile(
              title: const Text("App Theme"),
              subtitle: Text(
                themeMode.toString().split('.').last.toUpperCase(),
              ),
              trailing: DropdownButton<ThemeMode>(
                value: themeMode,
                underline: const SizedBox(),
                items: const [
                  DropdownMenuItem(
                    value: ThemeMode.system,
                    child: Text("System"),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.light,
                    child: Text("Light"),
                  ),
                  DropdownMenuItem(value: ThemeMode.dark, child: Text("Dark")),
                ],
                onChanged: (final val) {
                  if (val != null) {
                    ref.read(themeProvider.notifier).setTheme(val);
                  }
                },
              ),
            ),
            const Gap(8),
            const Gap(16),
            const Text(
              "Sidebar Mode (Desktop)",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const Gap(8),
            DropdownButtonFormField<PaneDisplayMode>(
              initialValue: ref.watch(appConfigProvider).paneDisplayMode,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 12),
              ),
              items: const [
                DropdownMenuItem(
                  value: PaneDisplayMode.auto,
                  child: Text("Auto (Recommended)"),
                ),
                DropdownMenuItem(
                  value: PaneDisplayMode.expanded,
                  child: Text("Always Open"),
                ),
                DropdownMenuItem(
                  value: PaneDisplayMode.compact,
                  child: Text("Compact (Icons Only)"),
                ),
                DropdownMenuItem(
                  value: PaneDisplayMode.minimal,
                  child: Text("Minimal (Hamburger)"),
                ),
              ],
              onChanged: (final val) {
                if (val != null) {
                  ref.read(appConfigProvider.notifier).setPaneDisplayMode(val);
                }
              },
            ),
            const Gap(24),
            const Text(
              "Primary Accent Color",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const Gap(12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _buildColorOption(const Color(0xFF009688), 'Teal'),
                _buildColorOption(const Color(0xFF2196F3), 'Blue'),
                _buildColorOption(const Color(0xFF3F51B5), 'Indigo'),
                _buildColorOption(const Color(0xFF9C27B0), 'Purple'),
                _buildColorOption(const Color(0xFFE91E63), 'Pink'),
                _buildColorOption(const Color(0xFFF44336), 'Red'),
                _buildColorOption(const Color(0xFFFF9800), 'Orange'),
                _buildColorOption(const Color(0xFF4CAF50), 'Green'),
                _buildColorOption(const Color(0xFF607D8B), 'Slate'),
                _buildColorOption(const Color(0xFF00BCD4), 'Cyan'),
                _buildColorOption(const Color(0xFF673AB7), 'Deep Purple'),
                _buildColorOption(const Color(0xFFFFC107), 'Amber'),
                _buildColorOption(const Color(0xFF795548), 'Brown'),
                _buildCustomColorOption(),
              ],
            ),
            const Gap(12),
            const Text(
              "This color will be used as the primary theme for the current business profile.",
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const Gap(24),
            _buildSectionHeader("Invoice Configuration"),
            _buildTextField("Prefix (e.g. INV-)", _seriesController),
            const Gap(16),
            Row(
              children: [
                Expanded(
                  child: _buildTextField("Next Number", _sequenceController),
                ),
                const Gap(16),
                Expanded(
                  child: _buildTextField(
                    "Currency Symbol (e.g. ₹)",
                    _currencyController,
                  ),
                ),
              ],
            ),
            const Gap(8),
            const Text(
              "Invoice number format: Prefix + Number (e.g. INV-001)",
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const Gap(16),
            _buildTextField("Default Terms", _termsController, maxLines: 4),
            _buildTextField("Default Notes", _notesController, maxLines: 2),
            const Gap(16),
            SwitchListTile(
              title: const Text("Show HSN-wise tax summary in PDF footer"),
              value: ref.watch(appConfigProvider).showHsnSummaryInPdf,
              onChanged: (final v) {
                ref.read(appConfigProvider.notifier).setShowHsnSummaryInPdf(v);
              },
            ),
            const Gap(16),
            DropdownButtonFormField<String>(
              key: const ValueKey('default_invoice_template_dropdown'),
              initialValue: ref.watch(appConfigProvider).defaultInvoiceTemplate,
              decoration: const InputDecoration(
                labelText: "Default Invoice Template",
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              items: const [
                DropdownMenuItem(value: 'Modern', child: Text("Modern")),
                DropdownMenuItem(
                  value: 'Professional',
                  child: Text("Professional"),
                ),
                DropdownMenuItem(value: 'Minimal', child: Text("Minimal")),
                DropdownMenuItem(value: 'Classic', child: Text("Classic")),
                DropdownMenuItem(value: 'Corporate', child: Text("Corporate")),
                DropdownMenuItem(value: 'Creative', child: Text("Creative")),
              ],
              onChanged: (final val) {
                if (val != null) {
                  ref
                      .read(appConfigProvider.notifier)
                      .setDefaultInvoiceTemplate(val);
                }
              },
            ),
            const Gap(24),
            _buildSectionHeader("Invoice Series Prefixes"),
            ...ref
                .watch(invoiceSeriesProvider)
                .map(
                  (final s) => ListTile(
                    title: Text("Prefix: ${s.prefix}"),
                    subtitle: Text("Next sequence: ${s.sequence}"),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () async {
                            final controller = TextEditingController(
                              text: s.sequence.toString(),
                            );
                            final val = await showDialog<String>(
                              context: context,
                              builder: (final context) => AlertDialog(
                                title: Text("Update ${s.prefix} sequence"),
                                content: TextField(
                                  controller: controller,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: "Next sequence",
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text("Cancel"),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, controller.text),
                                    child: const Text("Update"),
                                  ),
                                ],
                              ),
                            );
                            if (val != null) {
                              final seq = int.tryParse(val) ?? s.sequence;
                              await ref
                                  .read(invoiceSeriesProvider.notifier)
                                  .updateSequence(s.prefix, seq);
                            }
                          },
                        ),
                        if (ref.watch(invoiceSeriesProvider).length > 1)
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () async => await ref
                                .read(invoiceSeriesProvider.notifier)
                                .removeSeries(s.prefix),
                          ),
                      ],
                    ),
                  ),
                ),
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text("Add Series Prefix"),
              onPressed: () async {
                final prefixCtrl = TextEditingController();
                final seqCtrl = TextEditingController(text: "1");
                final added = await showDialog<bool>(
                  context: context,
                  builder: (final context) => AlertDialog(
                    title: const Text("Add New Invoice Series"),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: prefixCtrl,
                          decoration: const InputDecoration(
                            labelText: "Prefix (e.g. SRV/)",
                          ),
                        ),
                        TextField(
                          controller: seqCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: "Starting sequence",
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text("Cancel"),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text("Add"),
                      ),
                    ],
                  ),
                );
                if (added == true && prefixCtrl.text.isNotEmpty) {
                  final seq = int.tryParse(seqCtrl.text) ?? 1;
                  await ref
                      .read(invoiceSeriesProvider.notifier)
                      .addSeries(prefixCtrl.text, seq);
                }
              },
            ),
            const Gap(24),
            _buildSectionHeader("UPI Details"),
            _buildTextField(
              "UPI ID (VPA)",
              _upiIdController,
              validator: Validators.vpa,
              autovalidateMode: AutovalidateMode.onUserInteraction,
            ),
            _buildTextField("UPI Name", _upiNameController),
            _buildTextField(
              "Business PAN",
              _panController,
              formatters: [PANNumberFormatter()],
            ),
            const Gap(24),
            _buildSectionHeader("Branding"),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                "Tip: Use PNG images with transparent backgrounds for your Logo and Signature for best results on invoices.",
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: Colors.blue,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.copy_all),
              title: const Text("Item Templates"),
              subtitle: const Text("Manage frequently used items"),
              onTap: () => context.push('/item-templates'),
            ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      const Text(
                        "Logo",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Gap(8),
                      GestureDetector(
                        onTap: _pickLogo,
                        child: CircleAvatar(
                          radius: 40,
                          backgroundImage:
                              profile.logoPath != null &&
                                  profile.logoPath!.isNotEmpty
                              ? FileImage(File(profile.logoPath!))
                              : null,
                          child:
                              profile.logoPath == null ||
                                  profile.logoPath!.isEmpty
                              ? const Icon(Icons.add_a_photo, size: 30)
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      const Text(
                        "Signature",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Gap(8),
                      GestureDetector(
                        onTap: _pickSignature,
                        child: CircleAvatar(
                          radius: 40,
                          backgroundColor: Colors.grey.shade200,
                          backgroundImage:
                              profile.signaturePath != null &&
                                  profile.signaturePath!.isNotEmpty
                              ? FileImage(File(profile.signaturePath!))
                              : null,
                          child:
                              profile.signaturePath == null ||
                                  profile.signaturePath!.isEmpty
                              ? const Icon(Icons.edit, size: 30)
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Gap(24),
            _buildSectionHeader("Business Profile"),
            _buildTextField("Company Name", _nameController),
            _buildTextField("Address", _addressController, maxLines: 3),
            _buildTextField(
              "GSTIN",
              _gstinController,
              formatters: [GSTNumberFormatter()],
              onChanged: (final val) {
                final state = GstUtils.getStateName(val);
                if (state != null) {
                  _stateController.text = state;
                }
              },
            ),
            _buildTextField("Email", _emailController),
            _buildTextField(
              "Phone",
              _phoneController,
              formatters: [MobileNumberFormatter()],
            ),
            _buildTextField("State", _stateController),
            const Gap(32),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save),
                label: const Text("Save Settings"),
              ),
            ),
            const Gap(20),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(final String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16, top: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  Widget _buildTextField(
    final String label,
    final TextEditingController controller, {
    final int maxLines = 1,
    final List<TextInputFormatter>? formatters,
    final Function(String)? onChanged,
    final String? Function(String?)? validator,
    final AutovalidateMode? autovalidateMode,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        inputFormatters: formatters,
        onChanged: onChanged,
        autovalidateMode: autovalidateMode,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator:
            validator ??
            (final value) =>
                label == "Company Name" && (value == null || value.isEmpty)
                ? 'Required'
                : null,
      ),
    );
  }

  Widget _buildColorOption(final Color color, final String name) {
    final profile = ref.watch(businessProfileProvider);
    final selectedColor = profile.colorValue;
    final isSelected = selectedColor == color.toARGB32();

    return Tooltip(
      message: name,
      child: GestureDetector(
        onTap: () {
          ref
              .read(businessProfileListProvider.notifier)
              .updateColor(profile.id, color.toARGB32());
        },
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: isSelected
                ? Border.all(
                    width: 3,
                    color: Theme.of(context).colorScheme.primary,
                  )
                : Border.all(color: Colors.grey.withValues(alpha: 0.3)),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.4),
                      blurRadius: 8,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          child: isSelected
              ? const Icon(Icons.check, color: Colors.white, size: 20)
              : null,
        ),
      ),
    );
  }

  Widget _buildCustomColorOption() {
    final profile = ref.watch(businessProfileProvider);
    final selectedColorVal = profile.colorValue;
    final presets = [
      const Color(0xFF009688),
      const Color(0xFF2196F3),
      const Color(0xFF3F51B5),
      const Color(0xFF9C27B0),
      const Color(0xFFE91E63),
      const Color(0xFFF44336),
      const Color(0xFFFF9800),
      const Color(0xFF4CAF50),
      const Color(0xFF607D8B),
      const Color(0xFF00BCD4),
      const Color(0xFF673AB7),
      const Color(0xFFFFC107),
      const Color(0xFF795548),
    ];
    final isCustomSelected = !presets.any(
      (final c) => c.toARGB32() == selectedColorVal,
    );
    final displayColor = isCustomSelected
        ? Color(selectedColorVal)
        : Colors.grey.shade300;

    return Tooltip(
      message: 'Custom Color',
      child: GestureDetector(
        onTap: _showCustomColorDialog,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: displayColor,
            shape: BoxShape.circle,
            border: isCustomSelected
                ? Border.all(
                    width: 3,
                    color: Theme.of(context).colorScheme.primary,
                  )
                : Border.all(color: Colors.grey.withValues(alpha: 0.3)),
            boxShadow: isCustomSelected
                ? [
                    BoxShadow(
                      color: displayColor.withValues(alpha: 0.4),
                      blurRadius: 8,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: Icon(
              isCustomSelected ? Icons.check : Icons.palette_outlined,
              color: isCustomSelected
                  ? (displayColor.computeLuminance() > 0.5
                        ? Colors.black
                        : Colors.white)
                  : Colors.grey.shade700,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showCustomColorDialog() async {
    final profile = ref.read(businessProfileProvider);
    final selectedColor = Color(profile.colorValue);
    final newColor = await showDialog<Color>(
      context: context,
      builder: (final context) =>
          CustomColorPickerDialog(initialColor: selectedColor),
    );

    if (newColor != null) {
      await ref
          .read(businessProfileListProvider.notifier)
          .updateColor(profile.id, newColor.toARGB32());
    }
  }
}
