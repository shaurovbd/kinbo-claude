import 'package:flutter/material.dart';

/// Colors of the home page that are not part of the Material scheme.
class HomeColors {
  const HomeColors._(this.dark);

  factory HomeColors.of(BuildContext context) => HomeColors._(Theme.of(context).brightness == Brightness.dark);

  final bool dark;

  /// Buttons and today's bar. White on it has a contrast of 5.5:1.
  static const action = Color(0xFF0B5CF0);
  static const onAction = Colors.white;

  Color get ink => dark ? const Color(0xFFEAF1FF) : const Color(0xFF0C1F4A);
  Color get inkSoft => dark ? const Color(0xFFB4C1DE) : const Color(0xFF4A5B86);
  Color get link => dark ? const Color(0xFF8DB8FF) : const Color(0xFF0A4FD8);
  Color get wordmark => dark ? Colors.white : const Color(0xFF0A3FD6);
  Color get card => dark ? const Color(0xFF16203A) : Colors.white;
  Color get track => dark ? const Color(0xFF2A3759) : const Color(0xFFDFE9FB);
  Color get done => dark ? const Color(0xFF1FC2A0) : const Color(0xFF00A58A);
  Color get today => dark ? const Color(0xFF5C9BFF) : action;
  Color get otherDay => dark ? const Color(0xFF3A5A94) : const Color(0xFF9FC3FB);
  Color get shadow => dark ? Colors.transparent : const Color(0x1C1B57B5);

  List<Color> get sky => dark
      ? const [Color(0xFF0C2350), Color(0xFF0C3A55), Color(0xFF0B1224)]
      : const [Color(0xFF7CB8FF), Color(0xFFB6F1EC), Color(0xFFF5F9FF)];

  /// Category colors: one fixed color each, in an order whose neighbours stay
  /// apart for color-blind readers. Categories not listed share [rest].
  static const categoryOrder = [
    'grocery',
    'fruits',
    'fish_meat',
    'dairy_eggs',
    'personal_care',
    'vegetables',
    'household',
    'spices',
  ];

  static const _light = [
    Color(0xFF2A78D6),
    Color(0xFFEB6834),
    Color(0xFF1BAF7A),
    Color(0xFFEDA100),
    Color(0xFFE87BA4),
    Color(0xFF008300),
    Color(0xFF6250D6),
    Color(0xFFE34948),
  ];

  static const _dark = [
    Color(0xFF3987E5),
    Color(0xFFD95926),
    Color(0xFF199E70),
    Color(0xFFC98500),
    Color(0xFFD55181),
    Color(0xFF0CA30C),
    Color(0xFF9085E9),
    Color(0xFFE66767),
  ];

  Color get rest => dark ? const Color(0xFF6B7794) : const Color(0xFFB3BED6);

  Color category(String? id) {
    final i = id == null ? -1 : categoryOrder.indexOf(id);
    return i < 0 ? rest : (dark ? _dark : _light)[i];
  }
}
