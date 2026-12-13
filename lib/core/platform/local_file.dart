import 'dart:typed_data';

class LocalFile {
  final String name;
  final Uint8List bytes;
  const LocalFile(this.name, this.bytes);
}
