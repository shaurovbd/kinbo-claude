import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/theme/home_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/state_views.dart';
import '../../ai_assistant/domain/suggestion_engine.dart';
import '../../ai_assistant/presentation/assistant_providers.dart';
import '../../authentication/domain/app_user.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../barcode_scanner/presentation/scan_screen.dart';
import '../../quick_input/presentation/voice_input_sheet.dart';
import '../../shopping_lists/domain/models.dart';
import '../../shopping_lists/presentation/list_providers.dart';
import '../../shopping_lists/presentation/list_widgets.dart';
import '../../shopping_lists/presentation/name_suggestions.dart';
import 'home_lists.dart';
import 'home_spending.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final c = HomeColors.of(context);
    final lists = ref.watch(activeListsProvider);

    Future<void> newList() async {
      final id = await createListFlow(context, ref);
      if (id != null && context.mounted) context.push('/lists/$id');
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: c.dark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: const Alignment(0.5, 0.35),
              colors: c.sky,
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(myListsProvider),
              child: ListView(
                padding: const EdgeInsets.only(top: 8, bottom: 28),
                children: [
                  const _Header(),
                  const SizedBox(height: 16),
                  const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: _QuickAdd()),
                  _SectionTitle(
                    title: s.homeLists,
                    trailing: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: HomeColors.action,
                        foregroundColor: HomeColors.onAction,
                        minimumSize: const Size(48, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: const StadiumBorder(),
                        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      onPressed: newList,
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(s.newList),
                    ),
                  ),
                  lists.when(
                    loading: () => const Padding(padding: EdgeInsets.all(24), child: LoadingView()),
                    error: (e, _) => ErrorView(
                      message: s.somethingWrong,
                      error: e,
                      retryLabel: s.retry,
                      onRetry: () => ref.invalidate(myListsProvider),
                    ),
                    data: (items) => items.isEmpty
                        ? EmptyState(icon: Icons.checklist_rounded, title: s.noLists, body: s.noListsBody)
                        : HomeLists(lists: items),
                  ),
                  _SectionTitle(
                    title: s.spendingNews,
                    trailing: TextButton(
                      style: TextButton.styleFrom(foregroundColor: c.link),
                      onPressed: () => context.go('/insights'),
                      child: Text(s.details),
                    ),
                  ),
                  const HomeSpending(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.trailing});

  final String title;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      // The button moves below the title when large text leaves no room.
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(
              title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: HomeColors.of(context).ink),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}

/// Kinbo's name and bag, the date and a greeting.
class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final user = ref.watch(currentUserProvider);
    ref.watch(photoSyncProvider);
    final lang = ref.watch(settingsProvider).languageCode;
    final bn = ref.watch(bnDigitsProvider);
    final c = HomeColors.of(context);
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final date = DateFormat('EEEE, d MMMM', lang).format(now);
    final name = user?.displayName ?? '';
    final shortName = firstName(name);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Image.asset(
              'assets/splash/wordmark.webp',
              height: 30,
              color: c.wordmark,
              filterQuality: FilterQuality.medium,
              semanticLabel: 'Kinbo',
            ),
            const SizedBox(height: 16),
            Row(children: [
              Semantics(
                button: true,
                label: s.navProfile,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => context.go('/profile'),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
                    child: ExcludeSemantics(
                      child: InitialAvatar(name: name.isEmpty ? '?' : name, size: 48, photoUrl: user?.photoUrl),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(bn ? toBnDigits(date) : date, style: text.bodySmall?.copyWith(color: c.inkSoft)),
                  Text(
                    shortName.isEmpty ? s.greeting(now.hour) : '${s.greeting(now.hour)}, $shortName',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: c.ink, height: 1.3),
                  ),
                ]),
              ),
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        Image.asset(
          'assets/splash/bag.webp',
          width: MediaQuery.sizeOf(context).width < 360 ? 84 : 108,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
        ),
      ]),
    );
  }
}

/// Type, say or scan items; they go to the most recently used list.
class _QuickAdd extends ConsumerStatefulWidget {
  const _QuickAdd();

  @override
  ConsumerState<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends ConsumerState<_QuickAdd> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The signed-in user and the list to add to; explains itself when none.
  (AppUser, ShoppingList)? _target() {
    final user = ref.read(currentUserProvider);
    if (user == null) return null;
    for (final l in ref.read(activeListsProvider).valueOrNull ?? const <ShoppingList>[]) {
      if (l.canEdit(user.uid)) return (user, l);
    }
    showMessage(context, ref.read(stringsProvider).quickAddNoList);
    return null;
  }

  void _addAll(List<ProductDraft> drafts, AppUser user, ShoppingList list) {
    final s = ref.read(stringsProvider);
    final bn = ref.read(bnDigitsProvider);
    final history = ref.read(purchaseHistoryProvider).valueOrNull ?? const <PurchaseRecord>[];
    for (final draft in drafts) {
      fireAndReport(
        context,
        ref.read(listRepositoryProvider).addProduct(list, SuggestionEngine.withLearnedCategory(draft, history), user),
        s.somethingWrong,
      );
    }
    showMessage(
      context,
      drafts.length == 1 ? s.addedTo(list.name) : s.addedCount(formatNumber(drafts.length, bengaliDigits: bn), list.name),
    );
  }

  void _submit() {
    final drafts = rememberedDrafts(ref, _controller.text);
    if (drafts.isEmpty) return;
    final target = _target();
    if (target == null) return;
    _addAll(drafts, target.$1, target.$2);
    _controller.clear();
  }

  Future<void> _voice() async {
    final target = _target();
    if (target == null) return;
    final items = await showVoiceInput(context);
    if (items == null || items.isEmpty || !mounted) return;
    _addAll([for (final d in items) rememberedDraft(ref, d)], target.$1, target.$2);
  }

  Future<void> _scan() async {
    final target = _target();
    if (target == null) return;
    await scanAndAdd(context, ref, target.$2, target.$1);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    final c = HomeColors.of(context);
    const round = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(28)),
      borderSide: BorderSide.none,
    );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [BoxShadow(color: c.shadow, blurRadius: 22, offset: const Offset(0, 8))],
        ),
        child: TextField(
          controller: _controller,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          style: TextStyle(color: c.ink),
          decoration: InputDecoration(
            hintText: s.quickAddHint,
            hintStyle: TextStyle(color: c.inkSoft),
            filled: true,
            fillColor: c.card,
            border: round,
            enabledBorder: round,
            focusedBorder: round.copyWith(borderSide: BorderSide(color: c.link, width: 2)),
            prefixIcon: Icon(Icons.add, color: c.link),
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _controller,
              builder: (context, value, _) {
                final typing = value.text.trim().isNotEmpty;
                return Row(mainAxisSize: MainAxisSize.min, children: [
                  if (!typing)
                    IconButton(icon: Icon(Icons.qr_code_scanner, color: c.ink), tooltip: s.scanBarcode, onPressed: _scan),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: HomeColors.action, foregroundColor: HomeColors.onAction),
                      icon: Icon(typing ? Icons.send_rounded : Icons.mic_none),
                      tooltip: typing ? s.create : s.voiceInput,
                      onPressed: typing ? _submit : _voice,
                    ),
                  ),
                ]);
              },
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: NameSuggestions(
          controller: _controller,
          onPicked: (text) {
            _controller.text = text;
            _submit();
          },
        ),
      ),
    ]);
  }
}
