import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

Future<bool> exportCsv(String contents) async {
  final blob = web.Blob(
    ['\uFEFF$contents'.toJS].toJS,
    web.BlobPropertyBag(type: 'text/csv;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = 'folksart-identities.csv';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Timer(const Duration(seconds: 1), () => web.URL.revokeObjectURL(url));
  return true;
}
