import 'dart:typed_data';
import 'package:flutter/widgets.dart';

class CameraDeviceOption {
  const CameraDeviceOption({required this.deviceId, required this.label});

  final String deviceId;
  final String label;
}

abstract class CameraPreviewSession {
  Widget buildPreview();
  Future<Uint8List> capturePng();
  Future<void> dispose();
}
