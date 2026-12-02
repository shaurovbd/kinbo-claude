import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../domain/app_user.dart' show AuthFailure;
import 'auth_providers.dart';
import 'google_button.dart';

/// Logo, app name and tagline shown on every auth screen.
class _Brand extends ConsumerWidget {
  const _Brand();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(color: AppColors.brand, borderRadius: BorderRadius.circular(22)),
          child: const Icon(Icons.shopping_cart_outlined, size: 38, color: AppColors.onBrand),
        ),
        const SizedBox(height: 12),
        const Text('Kinbo', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: AppColors.onBrand)),
        const SizedBox(height: 4),
        Text(s.tagline, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

class _LanguageToggle extends ConsumerWidget {
  const _LanguageToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBn = ref.watch(settingsProvider).languageCode == 'bn';
    return Align(
      alignment: Alignment.centerRight,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)),
        onPressed: () => ref.read(settingsProvider.notifier).setLanguage(isBn ? 'en' : 'bn'),
        child: Text(isBn ? 'English' : 'বাংলা'),
      ),
    );
  }
}

/// Page frame of the sign-in screen.
class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({required this.children, this.showBack = false});

  final List<Widget> children;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: showBack ? AppBar(backgroundColor: Colors.transparent) : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ),
        ),
      ),
    );
  }
}

mixin _Submitting<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool busy = false;
  String? error;

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } on AuthFailure catch (e) {
      if (mounted) setState(() => error = ref.read(stringsProvider).authError(e.code));
    } catch (_) {
      if (mounted) setState(() => error = ref.read(stringsProvider).somethingWrong);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget errorText(BuildContext context) => error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error), textAlign: TextAlign.center),
        );
}

/// Sign-in: Google only.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with _Submitting {
  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    return _AuthScaffold(children: [
      const _LanguageToggle(),
      const SizedBox(height: 48),
      const _Brand(),
      const SizedBox(height: 48),
      GoogleButton(
        label: s.continueWithGoogle,
        busy: busy,
        onPressed: () => run(ref.read(authRepositoryProvider).signInWithGoogle),
      ),
      errorText(context),
    ]);
  }
}
