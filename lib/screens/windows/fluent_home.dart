import 'package:fluent_ui/fluent_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:invobharat/screens/windows/fluent_dashboard.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'dart:async';
import 'package:invobharat/services/update_service.dart';

import 'package:invobharat/screens/windows/fluent_invoice_wizard.dart';
import 'package:invobharat/screens/windows/fluent_settings.dart';
import 'package:invobharat/screens/clients_screen.dart';
import 'package:invobharat/screens/windows/fluent_recurring_screen.dart';
import 'package:invobharat/screens/windows/fluent_estimates_screen.dart';
import 'package:invobharat/screens/windows/fluent_item_templates_screen.dart';
import 'package:invobharat/screens/windows/fluent_reports_screen.dart';
import 'package:invobharat/providers/app_config_provider.dart';
import 'package:invobharat/providers/bank_provider.dart';
import 'package:invobharat/providers/business_profile_provider.dart';
import 'package:invobharat/providers/client_provider.dart';
import 'package:invobharat/providers/estimate_provider.dart';
import 'package:invobharat/providers/invoice_repository_provider.dart';
import 'package:invobharat/providers/item_template_provider.dart';
import 'package:invobharat/providers/recurring_provider.dart';

class FluentHome extends ConsumerStatefulWidget {
  final int? initialTab;
  const FluentHome({super.key, this.initialTab});

  @override
  ConsumerState<FluentHome> createState() => _FluentHomeState();
}

class _FluentHomeState extends ConsumerState<FluentHome> {
  late int topIndex;
  final FlyoutController _profileFlyoutController = FlyoutController();

  @override
  void initState() {
    super.initState();
    topIndex = widget.initialTab ?? 0;
  }

  @override
  void dispose() {
    _profileFlyoutController.dispose();
    super.dispose();
  }

  void _refreshAllData() {
    ref.invalidate(invoiceListProvider);
    ref.invalidate(clientListProvider);
    ref.invalidate(estimateListProvider);
    ref.invalidate(recurringListProvider);
    ref.invalidate(bankListProvider);
    ref.invalidate(itemTemplateListProvider);
    displayInfoBar(
      context,
      builder: (final ctx, final close) => InfoBar(
        title: const Text('Refreshed'),
        content: const Text('All invoices, clients, and reports synced.'),
        onClose: close,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant final FluentHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != null &&
        widget.initialTab != oldWidget.initialTab) {
      setState(() {
        topIndex = widget.initialTab!;
      });
    }
  }

  @override
  Widget build(final BuildContext context) {
    final activeProfile = ref.watch(businessProfileProvider);
    final profiles = ref.watch(businessProfileListProvider);
    final paneDisplayMode = ref.watch(
      appConfigProvider.select((final c) => c.paneDisplayMode),
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (Navigator.canPop(context)) {
            Navigator.maybePop(context);
          }
        },
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
            setState(() => topIndex = 1),
        const SingleActivator(LogicalKeyboardKey.keyR, control: true):
            _refreshAllData,
        const SingleActivator(LogicalKeyboardKey.f5): _refreshAllData,
        const SingleActivator(LogicalKeyboardKey.comma, control: true): () =>
            setState(() => topIndex = 7),
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
            setState(() => topIndex = 0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
            setState(() => topIndex = 1),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
            setState(() => topIndex = 2),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
            setState(() => topIndex = 3),
        const SingleActivator(LogicalKeyboardKey.digit5, control: true): () =>
            setState(() => topIndex = 4),
        const SingleActivator(LogicalKeyboardKey.digit6, control: true): () =>
            setState(() => topIndex = 5),
        const SingleActivator(LogicalKeyboardKey.digit7, control: true): () =>
            setState(() => topIndex = 6),
        const SingleActivator(LogicalKeyboardKey.digit8, control: true): () =>
            setState(() => topIndex = 7),
      },
      child: NavigationView(
        titleBar: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            children: [
              Image.asset('logo.png', width: 24, height: 24),
              const SizedBox(width: 10),
              const Text(
                'InvoBharat',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              const SizedBox(width: 16),
              FlyoutTarget(
                controller: _profileFlyoutController,
                child: Tooltip(
                  message: 'Switch Business Profile',
                  child: Button(
                    onPressed: () {
                      _profileFlyoutController.showFlyout(
                        builder: (final flyoutCtx) => MenuFlyout(
                          items: [
                            for (final p in profiles)
                              MenuFlyoutItem(
                                leading: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: Color(p.colorValue),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                text: Text(
                                  p.companyName.isEmpty
                                      ? 'Unnamed Profile'
                                      : p.companyName,
                                  style: TextStyle(
                                    fontWeight: p.id == activeProfile.id
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                                trailing: p.id == activeProfile.id
                                    ? const Icon(
                                        FluentIcons.check_mark,
                                        size: 12,
                                      )
                                    : null,
                                onPressed: () {
                                  ref
                                      .read(activeProfileIdProvider.notifier)
                                      .selectProfile(p.id);
                                  Flyout.of(flyoutCtx).close();
                                },
                              ),
                          ],
                        ),
                      );
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: Color(activeProfile.colorValue),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: Text(
                            activeProfile.companyName.isEmpty
                                ? 'Select Profile'
                                : activeProfile.companyName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(FluentIcons.chevron_down, size: 10),
                      ],
                    ),
                  ),
                ),
              ),
              const Spacer(),
              Tooltip(
                message: 'New Invoice (Ctrl+N)',
                child: IconButton(
                  icon: const Icon(FluentIcons.add),
                  onPressed: () => setState(() => topIndex = 1),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Clients (Ctrl+6)',
                child: IconButton(
                  icon: const Icon(FluentIcons.contact),
                  onPressed: () => setState(() => topIndex = 5),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Refresh (Ctrl+R / F5)',
                child: IconButton(
                  icon: const Icon(FluentIcons.refresh),
                  onPressed: _refreshAllData,
                ),
              ),
            ],
          ),
        ),
        pane: NavigationPane(
          selected: topIndex,
          onChanged: (final index) => setState(() => topIndex = index),
          displayMode: paneDisplayMode,
          items: [
            PaneItem(
              icon: const Icon(FluentIcons.home),
              title: const Text('Dashboard'),
              body: const FluentDashboard(),
            ),
            PaneItem(
              icon: const Icon(FluentIcons.add),
              title: const Text('New Invoice'),
              body: const FluentInvoiceWizard(),
            ),
            PaneItem(
              icon: const Icon(FluentIcons.document_set),
              title: const Text('Estimates'),
              body: const FluentEstimatesScreen(),
            ),
            PaneItem(
              icon: const Icon(FluentIcons.repeat_all),
              title: const Text('Recurring'),
              body: const FluentRecurringScreen(),
            ),
            PaneItem(
              icon: const Icon(FluentIcons.page_list),
              title: const Text('Templates'),
              body: const FluentItemTemplatesScreen(),
            ),
            PaneItemSeparator(),
            PaneItem(
              icon: const Icon(FluentIcons.contact),
              title: const Text('Clients'),
              body: const ClientsScreen(),
            ),
            PaneItem(
              icon: const Icon(FluentIcons.report_document),
              title: const Text('Reports'),
              body: const FluentReportsScreen(),
            ),
            PaneItem(
              icon: const Icon(FluentIcons.settings),
              title: const Text('Settings'),
              body: const FluentSettings(),
            ),
          ],
          footerItems: [
            PaneItemAction(
              icon: const Icon(FluentIcons.info),
              title: const Text('About'),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (final context) => ContentDialog(
                    title: const Text("About InvoBharat"),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                color: FluentTheme.of(
                                  context,
                                ).accentColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                child: Image.asset(
                                  'logo.png',
                                  width: 60,
                                  height: 60,
                                  errorBuilder:
                                      (
                                        final context,
                                        final error,
                                        final stackTrace,
                                      ) {
                                        return Icon(
                                          FluentIcons.invoice,
                                          size: 40,
                                          color: FluentTheme.of(
                                            context,
                                          ).accentColor,
                                        );
                                      },
                                ),
                              ),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "InvoBharat",
                                    style: FluentTheme.of(context)
                                        .typography
                                        .titleLarge!
                                        .copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  FutureBuilder<PackageInfo>(
                                    future: PackageInfo.fromPlatform(),
                                    builder: (final context, final snapshot) {
                                      final version =
                                          snapshot.data?.version ?? '...';
                                      return Text(
                                        "Version $version",
                                        style: FluentTheme.of(
                                          context,
                                        ).typography.caption,
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    "A modern, high-performance invoicing solution tailored for Indian businesses. Built with Flutter & Riverpod.",
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    "Made with ❤️ in India",
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  const Text(
                                    "Developed by SV-stark",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          "Links & Resources",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        HyperlinkButton(
                          child: const Text("github.com/SV-stark/InvoBharat"),
                          onPressed: () => launchUrl(
                            Uri.parse("https://github.com/SV-stark/InvoBharat"),
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          "Update Settings",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Text("Update Channel:"),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 150,
                              child: ComboBox<UpdateChannel>(
                                value: ref
                                    .watch(appConfigProvider)
                                    .updateChannel,
                                items: const [
                                  ComboBoxItem(
                                    value: UpdateChannel.stable,
                                    child: Text("Stable"),
                                  ),
                                  ComboBoxItem(
                                    value: UpdateChannel.nightly,
                                    child: Text("Nightly"),
                                  ),
                                ],
                                onChanged: (final val) {
                                  if (val != null) {
                                    ref
                                        .read(appConfigProvider.notifier)
                                        .setUpdateChannel(val);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    actions: [
                      Button(
                        onPressed: () async {
                          final config = ref.read(appConfigProvider);
                          final packageInfo = await PackageInfo.fromPlatform();
                          final currentVersion = packageInfo.version;

                          final updates = await UpdateService.checkForUpdates();
                          final Release? latest =
                              config.updateChannel == UpdateChannel.stable
                              ? updates['stable']
                              : updates['nightly'];

                          if (latest == null) {
                            if (context.mounted) {
                              unawaited(
                                displayInfoBar(
                                  context,
                                  builder: (final context, final close) {
                                    return const InfoBar(
                                      title: Text("Update Check"),
                                      content: Text(
                                        "No updates found for this channel.",
                                      ),
                                    );
                                  },
                                ),
                              );
                            }
                            return;
                          }

                          bool updateAvailable = false;
                          if (config.updateChannel == UpdateChannel.stable) {
                            updateAvailable = UpdateService.isNewerVersion(
                              latest.tagName,
                              currentVersion,
                            );
                          } else {
                            updateAvailable = latest.tagName != currentVersion;
                          }

                          if (!updateAvailable) {
                            if (context.mounted) {
                              unawaited(
                                displayInfoBar(
                                  context,
                                  builder: (final context, final close) {
                                    return const InfoBar(
                                      title: Text("Update Check"),
                                      content: Text(
                                        "You are on the latest version.",
                                      ),
                                      severity: InfoBarSeverity.success,
                                    );
                                  },
                                ),
                              );
                            }
                            return;
                          }

                          if (context.mounted) {
                            unawaited(
                              showDialog(
                                context: context,
                                builder: (final context) {
                                  bool isDownloading = false;
                                  return StatefulBuilder(
                                    builder: (final context, final setDialogState) {
                                      return ContentDialog(
                                        title: Text(
                                          config.updateChannel ==
                                                  UpdateChannel.stable
                                              ? 'New Version Available'
                                              : 'New Nightly Build Available',
                                        ),
                                        content: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text('Current: $currentVersion'),
                                            Text('Latest: ${latest.tagName}'),
                                            const SizedBox(height: 10),
                                            Text(
                                              'Published: ${latest.publishedAt}',
                                            ),
                                            if (latest.body != null) ...[
                                              const SizedBox(height: 10),
                                              const Text(
                                                'Changelog:',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              Text(
                                                latest.body!,
                                                maxLines: 5,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                            if (isDownloading) ...[
                                              const SizedBox(height: 20),
                                              const ProgressBar(),
                                              const SizedBox(height: 10),
                                              const Text(
                                                "Downloading and preparing update...",
                                              ),
                                            ],
                                          ],
                                        ),
                                        actions: [
                                          Button(
                                            onPressed: isDownloading
                                                ? null
                                                : () => Navigator.pop(context),
                                            child: const Text('Later'),
                                          ),
                                          FilledButton(
                                            onPressed: isDownloading
                                                ? null
                                                : () async {
                                                    setDialogState(
                                                      () =>
                                                          isDownloading = true,
                                                    );
                                                    try {
                                                      await UpdateService.downloadAndInstallUpdate(
                                                        latest,
                                                      );
                                                    } catch (e) {
                                                      if (context.mounted) {
                                                        unawaited(
                                                          displayInfoBar(
                                                            context,
                                                            builder:
                                                                (
                                                                  final context,
                                                                  final close,
                                                                ) {
                                                                  return InfoBar(
                                                                    title: const Text(
                                                                      "Update Failed",
                                                                    ),
                                                                    content: Text(
                                                                      e.toString(),
                                                                    ),
                                                                    severity:
                                                                        InfoBarSeverity
                                                                            .error,
                                                                  );
                                                                },
                                                          ),
                                                        );
                                                        Navigator.pop(context);
                                                      }
                                                    } finally {
                                                      if (context.mounted) {
                                                        setDialogState(
                                                          () => isDownloading =
                                                              false,
                                                        );
                                                      }
                                                    }
                                                  },
                                            child: const Text('Update Now'),
                                          ),
                                        ],
                                      );
                                    },
                                  );
                                },
                              ),
                            );
                          }
                        },
                        child: const Text("Check for Updates"),
                      ),
                      Button(
                        child: const Text("Close"),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
