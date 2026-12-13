import 'camera_capture_types.dart';

bool get isCameraCaptureSupported => false;

Future<List<CameraDeviceOption>> listCameraDevices() async => const [];

Future<CameraPreviewSession> openCameraPreview({
  String? deviceId,
  bool preferFront = true,
}) async {
  throw UnsupportedError('Live browser camera capture is only supported on web.');
}
