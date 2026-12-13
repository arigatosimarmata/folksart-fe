import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'local_file.dart';

Future<LocalFile?> pickLocalFile({
  required String accept,
  required int maxBytes,
  String? capture,
}) {
  final result = Completer<LocalFile?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = accept;
  if (capture != null && capture.isNotEmpty) {
    input.setAttribute('capture', capture);
  }
  input.style.display = 'none';
  void finish(LocalFile? file, [Object? error]) {
    if (result.isCompleted) return;
    input.remove();
    if (error != null) {
      result.completeError(error);
    } else {
      result.complete(file);
    }
  }

  input.addEventListener(
    'change',
    ((web.Event event) {
      unawaited(() async {
        try {
          final file = input.files?.item(0);
          if (file == null) {
            finish(null);
            return;
          }
          if (file.size > maxBytes) {
            throw FormatException(
              'File exceeds the ${maxBytes ~/ (1024 * 1024)} MB limit.',
            );
          }
          final buffer = await file.arrayBuffer().toDart;
          finish(LocalFile(file.name, buffer.toDart.asUint8List()));
        } catch (error) {
          finish(null, error);
        }
      }());
    }).toJS,
  );
  input.addEventListener('cancel', ((web.Event event) => finish(null)).toJS);
  web.document.body?.append(input);
  input.click();
  return result.future;
}
