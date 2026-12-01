import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kinbo/core/l10n/locale_controller.dart';
import 'package:kinbo/core/theme/app_theme.dart';
import 'package:kinbo/features/authentication/domain/app_user.dart';
import 'package:kinbo/features/authentication/presentation/auth_providers.dart';
import 'package:kinbo/features/authentication/presentation/auth_screens.dart';
import 'package:kinbo/features/authentication/presentation/google_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth implements AuthRepository {
  int googleCalls = 0;
  String? failWith;

  @override
  Future<void> signInWithGoogle() async {
    googleCalls++;
    final code = failWith;
    if (code != null) throw AuthFailure(code);
  }

  @override
  Stream<AppUser?> authStateChanges() => const Stream.empty();

  @override
  AppUser? get currentUser => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late SharedPreferences prefs;
  late _FakeAuth auth;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    auth = _FakeAuth();
  });

  Widget app({bool dark = false}) => ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(auth),
        ],
        child: MaterialApp.router(
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          routerConfig: GoRouter(initialLocation: '/login', routes: [
            GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
            GoRoute(path: '/email-login', builder: (_, __) => const EmailLoginScreen()),
          ]),
        ),
      );

  testWidgets('login offers Google with its icon and no fields', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Google দিয়ে চালিয়ে যান'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is GoogleGPainter), findsOneWidget);
    await tester.tap(find.byType(GoogleButton));
    await tester.pumpAndSettle();
    expect(auth.googleCalls, 1);
  });

  testWidgets('a Google error is shown with its code', (tester) async {
    auth.failWith = 'google-clientConfigurationError';
    await tester.pumpWidget(app(dark: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(GoogleButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('clientConfigurationError'), findsOneWidget);
  });

  testWidgets('existing email accounts can still get in', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('আগের ইমেইল অ্যাকাউন্ট দিয়ে লগইন'));
    await tester.pumpAndSettle();
    expect(find.byType(EmailLoginScreen), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });
}
