import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kinbo/core/l10n/locale_controller.dart';
import 'package:kinbo/core/theme/app_theme.dart';
import 'package:kinbo/features/authentication/domain/app_user.dart';
import 'package:kinbo/features/authentication/presentation/auth_providers.dart';
import 'package:kinbo/features/dashboard/presentation/home_lists.dart';
import 'package:kinbo/features/dashboard/presentation/home_screen.dart';
import 'package:kinbo/features/insights/domain/insights_repository.dart';
import 'package:kinbo/features/insights/presentation/insights_providers.dart';
import 'package:kinbo/features/shopping_lists/domain/models.dart';
import 'package:kinbo/features/shopping_lists/domain/item_memory.dart';
import 'package:kinbo/features/shopping_lists/presentation/list_providers.dart';
import 'package:kinbo/features/profile/presentation/privacy_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

ShoppingList _list(int i, {String? name, int members = 2}) {
  final ids = ['me', for (var m = 1; m < members; m++) 'm$m'];
  return ShoppingList(
    id: 'list$i',
    name: name ?? 'বাজার $i',
    ownerId: 'me',
    memberIds: ids,
    roles: {for (final id in ids) id: ListRole.owner},
    memberNames: {for (final id in ids) id: 'নাম $id'},
    archived: false,
    estimatedTotal: 2000,
    actualTotal: 1850,
    itemCount: 15,
    purchasedCount: 12,
  );
}

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    await initializeDateFormatting();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Widget app(
    List<ShoppingList> lists, {
    bool dark = false,
    double textScale = 1,
    Budget budget = const Budget(amount: 12000),
    MonthlyStats stats = const MonthlyStats(
      totalSpent: 8450,
      byCategory: {'grocery': 3380, 'fish_meat': 2535, 'vegetables': 1690, 'other': 845},
      purchaseCount: 20,
    ),
  }) =>
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          currentUserProvider.overrideWithValue(const AppUser(uid: 'me', displayName: 'নাবিলা', email: 'n@example.com')),
          myListsProvider.overrideWith((ref) => Stream.value(lists)),
          monthStatsProvider.overrideWith((ref, month) => Stream.value(stats)),
          budgetProvider.overrideWith((ref, month) => Stream.value(budget)),
          expensesProvider.overrideWith((ref, month) => Stream.value(const <Expense>[])),
          itemMemoryProvider.overrideWith((ref) => Stream.value(const <String, RememberedItem>{})),
          hiddenListsProvider.overrideWith((ref) => Stream.value(const <String>{})),
          hidePhotoProvider.overrideWith((ref) => Stream.value(false)),
        ],
        child: MaterialApp(
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const HomeScreen(),
        ),
      );

  void screen(WidgetTester tester, Size size) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('shows the greeting, lists, budget and categories', (tester) async {
    screen(tester, const Size(412, 1400));
    await tester.pumpWidget(app([_list(1), _list(2)]));
    await tester.pumpAndSettle();
    expect(find.textContaining('নাবিলা'), findsOneWidget);
    expect(find.byType(HomeListCard), findsNWidgets(2));
    expect(find.text('১২/১৫ কেনা'), findsNWidgets(2));
    expect(find.text('৭০%'), findsOneWidget);
    expect(find.text('৳৩,৫৫০'), findsOneWidget);
    expect(find.text('সবাই মিলে খরচ ৳১,৮৫০'), findsNWidgets(2));
    expect(find.text('মুদি'), findsOneWidget);
    expect(find.text('৪০%'), findsOneWidget);
  });

  testWidgets('without lists and budget it says what to do', (tester) async {
    screen(tester, const Size(412, 1400));
    await tester.pumpWidget(app(const [], budget: const Budget(), stats: MonthlyStats.empty));
    await tester.pumpAndSettle();
    expect(find.text('এখনো কোনো লিস্ট নেই'), findsOneWidget);
    expect(find.text('বাজেট ঠিক করুন'), findsOneWidget);
    expect(find.text('এই মাসে এখনো কোনো খরচ নেই।'), findsOneWidget);
  });

  testWidgets('the mic turns into send while typing', (tester) async {
    screen(tester, const Size(412, 1400));
    await tester.pumpWidget(app([_list(1)]));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.mic_none), findsOneWidget);
    await tester.enterText(find.byType(TextField), '২ কেজি চাল');
    await tester.pump();
    expect(find.byIcon(Icons.send_rounded), findsOneWidget);
    expect(find.byIcon(Icons.mic_none), findsNothing);
  });

  for (final width in const [320.0, 360.0, 412.0, 800.0]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('no overflow at ${width.toInt()} wide, text x$scale', (tester) async {
        screen(tester, Size(width, 2400));
        for (final count in const [1, 2, 8]) {
          await tester.pumpWidget(app(
            [for (var i = 0; i < count; i++) _list(i, name: 'অনেক লম্বা নামের সাপ্তাহিক বাজারের লিস্ট', members: 5)],
            dark: count == 2,
            textScale: scale,
          ));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  }
}
