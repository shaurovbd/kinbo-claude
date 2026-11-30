import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../domain/app_user.dart';
import 'auth_providers.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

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

/// Shared scaffold so the three auth screens look the same.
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

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with _Submitting {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    final repo = ref.read(authRepositoryProvider);
    return _AuthScaffold(children: [
      const _LanguageToggle(),
      const SizedBox(height: 32),
      const _Brand(),
      const SizedBox(height: 36),
      Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(labelText: s.email),
            validator: (v) => _emailPattern.hasMatch(v?.trim() ?? '') ? null : s.invalidEmail,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(labelText: s.password),
            validator: (v) => (v ?? '').length >= 6 ? null : s.shortPassword,
          ),
        ]),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(onPressed: () => context.push('/forgot-password'), child: Text(s.forgotPassword)),
      ),
      FilledButton(
        onPressed: busy
            ? null
            : () {
                if (!_form.currentState!.validate()) return;
                run(() => repo.signInWithEmail(_email.text, _password.text));
              },
        child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.login),
      ),
      errorText(context),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Row(children: [
          const Expanded(child: Divider()),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(s.or)),
          const Expanded(child: Divider()),
        ]),
      ),
      OutlinedButton(
        onPressed: busy ? null : () => run(repo.signInWithGoogle),
        child: Text(s.continueWithGoogle),
      ),
      const SizedBox(height: 24),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(s.noAccount),
        TextButton(onPressed: () => context.push('/register'), child: Text(s.register)),
      ]),
    ]);
  }
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> with _Submitting {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    return _AuthScaffold(showBack: true, children: [
      const _Brand(),
      const SizedBox(height: 32),
      Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: InputDecoration(labelText: s.name),
            validator: (v) => (v?.trim().isNotEmpty ?? false) ? null : s.nameRequired,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(labelText: s.email),
            validator: (v) => _emailPattern.hasMatch(v?.trim() ?? '') ? null : s.invalidEmail,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            decoration: InputDecoration(labelText: s.password),
            validator: (v) => (v ?? '').length >= 6 ? null : s.shortPassword,
          ),
        ]),
      ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: busy
            ? null
            : () {
                if (!_form.currentState!.validate()) return;
                run(() => ref.read(authRepositoryProvider).registerWithEmail(_name.text, _email.text, _password.text));
              },
        child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.createAccount),
      ),
      errorText(context),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(s.haveAccount),
        TextButton(onPressed: () => context.pop(), child: Text(s.login)),
      ]),
    ]);
  }
}

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> with _Submitting {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    return _AuthScaffold(showBack: true, children: [
      Text(s.resetPassword, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 24),
      Form(
        key: _form,
        child: TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: s.email),
          validator: (v) => _emailPattern.hasMatch(v?.trim() ?? '') ? null : s.invalidEmail,
        ),
      ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: busy
            ? null
            : () {
                if (!_form.currentState!.validate()) return;
                run(() async {
                  await ref.read(authRepositoryProvider).sendPasswordReset(_email.text);
                  if (mounted) setState(() => _sent = true);
                });
              },
        child: Text(s.sendResetLink),
      ),
      if (_sent)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(s.resetSent, textAlign: TextAlign.center),
        ),
      errorText(context),
    ]);
  }
}
