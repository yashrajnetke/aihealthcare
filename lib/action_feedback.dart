import 'package:flutter/material.dart';

/// Foreground-only action result. Call only after completion or a known error.
/// Never use this for background refreshes or unconfirmed delivery.
void showActionFeedback(BuildContext context, String message) {
  if (!context.mounted || message.trim().isEmpty ||
      ModalRoute.of(context)?.isCurrent == false) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text('Status: $message'),
    duration: const Duration(seconds: 5),
    showCloseIcon: true,
  ));
}
