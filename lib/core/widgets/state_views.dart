import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

/// Empty state: an icon, one line of title, one line of body, optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(icon, size: 36, color: theme.colorScheme.onSecondaryContainer),
            ),
            const SizedBox(height: 16),
            Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
            if (body != null) ...[
              const SizedBox(height: 6),
              Text(body!, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant), textAlign: TextAlign.center),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// Friendly error with a retry button.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry, this.retryLabel, this.error});

  final String message;
  final VoidCallback? onRetry;
  final String? retryLabel;

  /// The underlying error; a short form is shown so screenshots are useful.
  final Object? error;

  static String describe(Object error) {
    final text = error is FirebaseException ? '${error.code}: ${error.message ?? ''}' : '$error';
    return text.length > 160 ? '${text.substring(0, 160)}…' : text;
  }

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.cloud_off_outlined,
      title: message,
      body: error == null ? null : describe(error!),
      action: onRetry == null
          ? null
          : OutlinedButton(onPressed: onRetry, child: Text(retryLabel ?? 'Retry')),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator());
}

/// Round avatar with an initial, used for members.
class InitialAvatar extends StatelessWidget {
  const InitialAvatar({super.key, required this.name, this.size = 36, this.photoUrl});

  final String name;
  final double size;

  /// Shown instead of the initial when set (e.g. the Google profile photo).
  final String? photoUrl;

  static const _palette = [
    (Color(0xFFD6EEFE), Color(0xFF00344F)),
    (Color(0xFFFFE3C7), Color(0xFF6B3200)),
    (Color(0xFFE5DEFF), Color(0xFF2F1C6A)),
    (Color(0xFFD9F2E3), Color(0xFF0B3D22)),
  ];

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : String.fromCharCode(trimmed.runes.first);
    final colors = _palette[trimmed.hashCode.abs() % _palette.length];
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: colors.$1, shape: BoxShape.circle),
      child: Text(
        initial,
        style: TextStyle(color: colors.$2, fontWeight: FontWeight.w700, fontSize: size * 0.42),
      ),
    );
    if (photoUrl == null || photoUrl!.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        photoUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        semanticLabel: name,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}
