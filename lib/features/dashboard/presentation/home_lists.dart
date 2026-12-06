import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/theme/home_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/state_views.dart';
import '../../shopping_lists/domain/models.dart';
import '../../shopping_lists/presentation/list_widgets.dart';

/// The current lists as picture cards: one fills the width, two share it, more
/// scroll sideways and end with "see all".
class HomeLists extends ConsumerWidget {
  const HomeLists({super.key, required this.lists});

  final List<ShoppingList> lists;

  static const _max = 6;
  static const _gap = SizedBox(width: 12);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    // Two cards side by side need room for the member avatars.
    final sideBySide = lists.length == 1 ||
        (lists.length == 2 && MediaQuery.sizeOf(context).width >= 360 && MediaQuery.textScalerOf(context).scale(14) <= 18);
    if (sideBySide) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(flex: 14, child: HomeListCard(list: lists.first)),
            if (lists.length == 2) ...[_gap, Expanded(flex: 11, child: HomeListCard(list: lists.last))],
          ]),
        ),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final l in lists.take(_max)) ...[SizedBox(width: 196, child: HomeListCard(list: l)), _gap],
          Center(child: TextButton(onPressed: () => context.go('/lists'), child: Text(s.seeAll))),
        ]),
      ),
    );
  }
}

class HomeListCard extends ConsumerWidget {
  const HomeListCard({super.key, required this.list});

  final ShoppingList list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final c = HomeColors.of(context);
    final text = Theme.of(context).textTheme;
    final names = [for (final id in list.memberIds) list.memberNames[id] ?? '?'];
    final photos = [for (final id in list.memberIds) list.photoOf(id)];
    String n(num v) => formatNumber(v, bengaliDigits: bn);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: c.shadow, blurRadius: 24, offset: const Offset(0, 8))],
      ),
      child: Material(
        color: c.card,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/lists/${list.id}'),
          onLongPress: () => showListActions(context, ref, list),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(9, 9, 9, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Picture(seed: list.id),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        list.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: c.ink),
                      ),
                    ),
                    if (list.hasPendingWrites)
                      Icon(Icons.cloud_upload_outlined, size: 16, color: c.inkSoft, semanticLabel: s.offlineSaved),
                  ]),
                  // Wraps to two lines on narrow cards and with large text.
                  Wrap(spacing: 8, children: [
                    Text(
                      s.boughtOf(n(list.purchasedCount), n(list.itemCount)),
                      style: text.bodySmall?.copyWith(color: c.inkSoft),
                    ),
                    Text(
                      s.listSpent(list.isShared, formatTaka(list.actualTotal, bengaliDigits: bn)),
                      style: text.bodySmall?.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  ExcludeSemantics(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: list.progress,
                        minHeight: 6,
                        color: c.done,
                        backgroundColor: c.track,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _Members(names: names, photos: photos, moreText: names.length > 3 ? '+${n(names.length - 3)}' : null),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Part of the splash basket. The same list always gets the same part.
class _Picture extends StatelessWidget {
  const _Picture({required this.seed});

  final String seed;

  static const _views = [
    (Alignment(-0.5, -1), [Color(0xFF1C8DF2), Color(0xFF5DDCF5)]),
    (Alignment(0.85, -1), [Color(0xFF25B9E8), Color(0xFF7BE8E2)]),
    (Alignment(0.1, -1), [Color(0xFF3F7DF5), Color(0xFF86D3FF)]),
  ];

  @override
  Widget build(BuildContext context) {
    final view = _views[seed.codeUnits.fold<int>(0, (sum, u) => sum + u) % _views.length];
    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: SizedBox(
        height: 124,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: view.$2),
          ),
          child: Transform.scale(
            // Zoomed in, because the bottom of the artwork is cut out.
            scale: 1.34,
            alignment: view.$1,
            child: Image.asset(
              'assets/splash/scene.webp',
              fit: BoxFit.cover,
              alignment: view.$1,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }
}

class _Members extends StatelessWidget {
  const _Members({required this.names, required this.photos, this.moreText});

  final List<String> names;
  final List<String?> photos;
  final String? moreText;

  static const _size = 30.0;
  static const _step = 23.0;

  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    final shown = names.take(3).toList();
    final count = shown.length + (moreText == null ? 0 : 1);
    Widget ring(Widget child) => Container(
          width: _size,
          height: _size,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
          child: child,
        );
    return Semantics(
      label: names.join(', '),
      excludeSemantics: true,
      child: SizedBox(
        height: _size,
        width: count == 0 ? 0 : _size + _step * (count - 1),
        child: Stack(children: [
          for (final (i, name) in shown.indexed)
            Positioned(left: i * _step, child: ring(InitialAvatar(name: name, photoUrl: photos[i], size: _size - 4))),
          if (moreText != null)
            Positioned(
              left: shown.length * _step,
              child: ring(
                DecoratedBox(
                  decoration: BoxDecoration(color: c.track, shape: BoxShape.circle),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(moreText!, style: TextStyle(color: c.ink, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
