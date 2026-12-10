import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/state_views.dart';
import '../../authentication/domain/app_user.dart';
import '../../authentication/presentation/auth_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final user = ref.watch(currentUserProvider);
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final theme = Theme.of(context);
    final repo = ref.read(authRepositoryProvider);

    String themeLabel(ThemeMode m) => switch (m) {
          ThemeMode.light => s.themeLight,
          ThemeMode.dark => s.themeDark,
          ThemeMode.system => s.themeSystem,
        };

    return Scaffold(
      appBar: AppBar(title: Text(s.navProfile)),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              InitialAvatar(name: user?.displayName ?? '?', size: 60, photoUrl: user?.photoUrl),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(user?.displayName ?? '', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  Text(user?.email ?? '', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ]),
              ),
              IconButton(
                tooltip: s.editName,
                icon: const Icon(Icons.edit_outlined),
                onPressed: () async {
                  final name = await askText(context,
                      title: s.editName, label: s.name, initial: user?.displayName ?? '', confirmLabel: s.save, cancelLabel: s.cancel);
                  if (name == null || !context.mounted) return;
                  try {
                    await repo.updateDisplayName(name);
                  } catch (e) {
                    if (context.mounted) showMessage(context, withErrorCode(s.somethingWrong, e));
                  }
                },
              ),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            ListTile(
              title: Text(s.language),
              trailing: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'bn', label: Text('বাংলা')),
                  ButtonSegment(value: 'en', label: Text('English')),
                ],
                selected: {settings.languageCode},
                onSelectionChanged: (v) => controller.setLanguage(v.first),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              title: Text(s.theme),
              trailing: DropdownButton<ThemeMode>(
                value: settings.themeMode,
                underline: const SizedBox.shrink(),
                items: [for (final m in ThemeMode.values) DropdownMenuItem(value: m, child: Text(themeLabel(m)))],
                onChanged: (m) {
                  if (m != null) controller.setThemeMode(m);
                },
              ),
            ),
            const Divider(height: 1),
            SwitchListTile(
              title: Text(s.bengaliDigits),
              value: settings.bengaliDigits,
              onChanged: controller.setBengaliDigits,
            ),
            const Divider(height: 1),
            SwitchListTile(
              title: Text(s.smartSuggestions),
              subtitle: Text(s.smartSuggestionsHelp),
              value: settings.smartSuggestions,
              onChanged: controller.setSmartSuggestions,
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.workspace_premium_outlined),
              title: Text(s.adFree),
              subtitle: Text(s.adFreeHelp),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showAdFree(context, s),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: Text(s.privacy),
              subtitle: Text(s.privacyHelp),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/privacy'),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            ListTile(leading: const Icon(Icons.logout), title: Text(s.logout), onTap: repo.signOut),
            const Divider(height: 1),
            ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: theme.colorScheme.error),
              title: Text(s.deleteAccount, style: TextStyle(color: theme.colorScheme.error, fontWeight: FontWeight.w600)),
              onTap: () async {
                final ok = await confirm(context,
                    title: s.deleteAccount, body: s.deleteAccountConfirm, confirmLabel: s.delete, cancelLabel: s.cancel, destructive: true);
                if (!ok || !context.mounted) return;
                try {
                  await repo.deleteAccount();
                } on AuthFailure catch (e) {
                  if (!context.mounted) return;
                  showMessage(context, s.authError(e.code));
                  if (e.code == 'requires-recent-login') await repo.signOut();
                } catch (_) {
                  if (context.mounted) showMessage(context, s.somethingWrong);
                }
              },
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Center(child: Text(s.version, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
      ]),
    );
  }

  /// No ads and no payments exist yet, so this only explains the plan.
  /// Nothing is stored: a client-written "paid" flag could be faked.
  void _showAdFree(BuildContext context, AppStrings s) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.workspace_premium, color: theme.colorScheme.primary, size: 28),
                const SizedBox(width: 10),
                Expanded(child: Text(s.adFree, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
                Chip(label: Text(s.adFreeHelp), visualDensity: VisualDensity.compact),
              ]),
              const SizedBox(height: 12),
              Text(s.adFreeBody, style: theme.textTheme.bodyMedium?.copyWith(height: 1.5)),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(s.ok)),
              ),
            ]),
          ),
        );
      },
    );
  }
}
