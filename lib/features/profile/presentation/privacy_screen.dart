import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/feedback.dart';
import '../../authentication/presentation/auth_providers.dart';
import 'privacy_providers.dart';

/// What others can see, the photo choice, clearing remembered items and the
/// privacy policy.
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final user = ref.watch(currentUserProvider);
    final hidePhoto = ref.watch(hidePhotoProvider).valueOrNull;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.5);

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Text(text, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        );

    return Scaffold(
      appBar: AppBar(title: Text(s.privacy)),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        heading(s.privacyWhoSees),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(s.privacyWhoSeesBody, style: muted))),
        Card(
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
            secondary: const Icon(Icons.account_circle_outlined),
            title: Text(s.showPhotoOnLists),
            subtitle: Text(s.showPhotoOnListsHelp),
            value: !(hidePhoto ?? false),
            onChanged: user == null || hidePhoto == null
                ? null
                : (show) => fireAndReport(
                      context,
                      ref.read(privacyRepositoryProvider).setHidePhoto(user.uid, !show),
                      s.somethingWrong,
                    ),
          ),
        ),
        heading(s.yourData),
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: const Icon(Icons.history_toggle_off),
            title: Text(s.clearItemMemory),
            subtitle: Text(s.clearItemMemoryHelp),
            onTap: user == null
                ? null
                : () async {
                    final ok = await confirm(context,
                        title: s.clearItemMemory,
                        body: s.clearItemMemoryConfirm,
                        confirmLabel: s.clear,
                        cancelLabel: s.cancel,
                        destructive: true);
                    if (!ok || !context.mounted) return;
                    try {
                      final n = await ref.read(privacyRepositoryProvider).clearItemMemory(user.uid);
                      if (context.mounted) showMessage(context, s.itemMemoryCleared(n));
                    } catch (e) {
                      if (context.mounted) showMessage(context, withErrorCode(s.somethingWrong, e));
                    }
                  },
          ),
        ),
        heading(s.privacyPolicy),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text(s.privacyPolicyBody, style: muted)),
            ListTile(
              leading: const Icon(Icons.link),
              title: Text(s.privacyPolicyUrl, style: TextStyle(color: theme.colorScheme.primary)),
              trailing: const Icon(Icons.copy, size: 18),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: s.privacyPolicyUrl));
                if (context.mounted) showMessage(context, s.linkCopied);
              },
            ),
          ]),
        ),
      ]),
    );
  }
}
