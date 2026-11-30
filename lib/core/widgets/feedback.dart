import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

/// Shows a short message at the bottom of the screen.
void showMessage(BuildContext context, String text, {SnackBarAction? action}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.hideCurrentSnackBar();
  messenger?.showSnackBar(SnackBar(content: Text(text), action: action, behavior: SnackBarBehavior.floating));
}

/// Runs a Firestore write without blocking the UI (it may be offline), and
/// shows [errorText] if the server later rejects it.
void fireAndReport(BuildContext context, Future<void> write, String errorText) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  write.catchError((Object e) {
    // Include the Firebase error code so a screenshot tells us what failed.
    final code = e is FirebaseException ? ' (${e.code})' : '';
    debugPrint('Kinbo write failed: $e');
    messenger?.showSnackBar(SnackBar(content: Text('$errorText$code'), behavior: SnackBarBehavior.floating));
  });
}

/// Simple yes/no confirmation. Returns true when confirmed.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  required String cancelLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelLabel)),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: destructive ? TextButton.styleFrom(foregroundColor: Theme.of(ctx).colorScheme.error) : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Single text field dialog (list name, rename). Returns trimmed text or null.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  required String confirmLabel,
  required String cancelLabel,
  String initial = '',
  String? hint,
}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: label, hintText: hint),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim().isEmpty ? null : v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(cancelLabel)),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
          onPressed: () => Navigator.pop(ctx, controller.text.trim().isEmpty ? null : controller.text.trim()),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

/// "<message> (<firebase code>)" so screenshots show what failed.
String withErrorCode(String message, Object error) =>
    error is FirebaseException ? '$message (${error.code})' : message;
