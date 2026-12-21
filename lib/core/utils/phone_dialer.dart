import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const MethodChannel _dialerChannel = MethodChannel('momcareai/dialer');

/// Opens the native Android phone dialer pre-filled with [phoneNumber].
/// Falls back to copying the number to the clipboard when the dialer is unavailable.
Future<void> openPhoneDialer(
  BuildContext context,
  String phoneNumber, {
  bool isTamil = false,
}) async {
  final cleaned = phoneNumber.trim();
  if (cleaned.isEmpty) return;
  try {
    final launched = await _dialerChannel.invokeMethod<bool>(
      'dial',
      {'number': cleaned},
    );
    if (launched == true) return;
  } catch (_) {
    // Fall through to clipboard fallback on unsupported platforms/tests.
  }
  await Clipboard.setData(ClipboardData(text: cleaned));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        isTamil ? '$cleaned நகலெடுக்கப்பட்டது' : 'Copied $cleaned',
      ),
    ),
  );
}
