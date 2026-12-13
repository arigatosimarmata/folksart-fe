import 'package:flutter/services.dart';

/// Non-browser platforms expose CSV via the clipboard.
Future<bool> exportCsv(String contents) async {
  await Clipboard.setData(ClipboardData(text: contents));
  return false;
}
