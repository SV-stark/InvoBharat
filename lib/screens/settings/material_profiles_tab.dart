import 'package:gap/gap.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'package:invobharat/models/business_profile.dart';
import 'package:invobharat/providers/business_profile_provider.dart';

class MaterialProfilesTab extends ConsumerWidget {
  final VoidCallback onProfileChanged;

  const MaterialProfilesTab({super.key, required this.onProfileChanged});

  @override
  Widget build(final BuildContext context, final WidgetRef ref) {
    final profiles = ref.watch(businessProfileListProvider);
    final activeId = ref.watch(activeProfileIdProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            "Manage Profiles",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        ...profiles.map((final p) {
          final isActive = p.id == activeId;
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Color(p.colorValue),
                child: Text(
                  p.companyName.isNotEmpty
                      ? p.companyName[0].toUpperCase()
                      : "?",
                ),
              ),
              title: Text(p.companyName),
              subtitle: Text(isActive ? "Active Profile" : "Tap to Switch"),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isActive)
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _confirmDeleteProfile(context, ref, p),
                    ),
                  if (!isActive)
                    TextButton(
                      child: const Text("Switch"),
                      onPressed: () {
                        ref
                            .read(activeProfileIdProvider.notifier)
                            .selectProfile(p.id);
                        Future.delayed(Duration.zero, () {
                          if (context.mounted) {
                            onProfileChanged();
                          }
                        });
                      },
                    ),
                ],
              ),
              onTap: () {
                if (!isActive) {
                  ref
                      .read(activeProfileIdProvider.notifier)
                      .selectProfile(p.id);
                  Future.delayed(Duration.zero, () {
                    if (context.mounted) {
                      onProfileChanged();
                    }
                  });
                }
              },
            ),
          );
        }),
        const Gap(16),
        FilledButton.icon(
          onPressed: () => _createNewProfile(context, ref),
          icon: const Icon(Icons.add),
          label: const Text("Create New Profile"),
        ),
      ],
    );
  }

  Future<void> _createNewProfile(
    final BuildContext context,
    final WidgetRef ref,
  ) async {
    final nameCtrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (final context) => AlertDialog(
        title: const Text("New Business Profile"),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(
            labelText: "Company Name",
            hintText: "Enter company name",
            border: OutlineInputBorder(),
          ),
          autofocus: true,
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, nameCtrl.text),
            child: const Text("Create"),
          ),
        ],
      ),
    );
    nameCtrl.dispose();

    if (name != null && name.trim().isNotEmpty) {
      final newProfile = BusinessProfile.defaults().copyWith(
        id: const Uuid().v4(),
        companyName: name.trim(),
      );
      await ref
          .read(businessProfileListProvider.notifier)
          .addProfile(newProfile);

      await ref
          .read(activeProfileIdProvider.notifier)
          .selectProfile(newProfile.id);

      onProfileChanged();

      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Profile '$name' created")));
      }
    }
  }

  Future<void> _confirmDeleteProfile(
    final BuildContext context,
    final WidgetRef ref,
    final BusinessProfile profile,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (final context) => AlertDialog(
        title: const Text("Delete Profile?"),
        content: Text(
          "Are you sure you want to delete '${profile.companyName}'? This will delete all associated invoices and cannot be undone.",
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
      await ref
          .read(businessProfileListProvider.notifier)
          .deleteProfile(profile.id);
    }
  }
}
