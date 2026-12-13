import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'camera_capture_types.dart';

int _nextViewId = 0;

bool get isCameraCaptureSupported {
  try {
    return web.window.navigator.hasProperty('mediaDevices'.toJS).toDart;
  } catch (_) {
    return false;
  }
}

Future<List<CameraDeviceOption>> listCameraDevices() async {
  if (!isCameraCaptureSupported) return const [];
  final devices =
      (await web.window.navigator.mediaDevices.enumerateDevices().toDart)
          .toDart;
  final result = <CameraDeviceOption>[];
  var index = 0;
  for (final device in devices) {
    if (device.kind != 'videoinput') continue;
    index++;
    final label = device.label.trim();
    result.add(
      CameraDeviceOption(
        deviceId: device.deviceId,
        label: label.isNotEmpty ? label : 'Camera $index',
      ),
    );
  }
  return result;
}

Future<CameraPreviewSession> openCameraPreview({
  String? deviceId,
  bool preferFront = true,
}) async {
  if (!isCameraCaptureSupported) {
    throw StateError('Browser camera access is unavailable on this context.');
  }

  final hasExplicitDevice = deviceId != null && deviceId.trim().isNotEmpty;
  final videoConstraints = <String, Object>{
    if (hasExplicitDevice)
      'deviceId': {'exact': deviceId.trim()}
    else
      'facingMode': preferFront ? 'user' : 'environment',
    'width': {'ideal': 1280},
    'height': {'ideal': 1280},
  };

  final stream = await web.window.navigator.mediaDevices
      .getUserMedia(
        web.MediaStreamConstraints(
          video: videoConstraints.jsify()!,
          audio: false.toJS,
        ),
      )
      .toDart;

  final mirrored = preferFront && !hasExplicitDevice;
  final video = web.HTMLVideoElement()
    ..srcObject = stream
    ..autoplay = true
    ..muted = true
    ..playsInline = true;
  video.style
    ..width = '100%'
    ..height = '100%'
    ..objectFit = 'cover';
  if (mirrored) {
    video.style.transform = 'scaleX(-1)';
  }

  final viewType = 'folksart-camera-${_nextViewId++}';
  ui_web.platformViewRegistry.registerViewFactory(
    viewType,
    (int _) => video,
  );

  try {
    await video.play().toDart;
  } catch (_) {
    // Autoplay attribute + muted/playsInline still starts playback cleanly.
  }

  return _WebCameraPreviewSession(
    viewType: viewType,
    video: video,
    stream: stream,
    mirrored: mirrored,
  );
}

class _WebCameraPreviewSession implements CameraPreviewSession {
  _WebCameraPreviewSession({
    required this.viewType,
    required this.video,
    required this.stream,
    required this.mirrored,
  });

  final String viewType;
  final web.HTMLVideoElement video;
  final web.MediaStream stream;
  final bool mirrored;
  bool _disposed = false;

  @override
  Widget buildPreview() => IgnorePointer(child: HtmlElementView(viewType: viewType));

  @override
  Future<Uint8List> capturePng() async {
    if (_disposed) {
      throw StateError('Camera preview session is already closed.');
    }
    var attempts = 0;
    while ((video.videoWidth == 0 || video.videoHeight == 0) && attempts < 20) {
      attempts++;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final width = video.videoWidth;
    final height = video.videoHeight;
    if (width <= 0 || height <= 0) {
      throw StateError('Camera stream has not produced a video frame yet.');
    }

    final canvas = web.HTMLCanvasElement()
      ..width = width
      ..height = height;
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
    if (ctx == null) {
      throw StateError('2D canvas context is unavailable.');
    }
    if (mirrored) {
      ctx.save();
      ctx.translate(width.toDouble(), 0);
      ctx.scale(-1, 1);
      ctx.drawImage(video, 0, 0, width, height);
      ctx.restore();
    } else {
      ctx.drawImage(video, 0, 0, width, height);
    }

    final dataUrl = canvas.toDataURL('image/png');
    final comma = dataUrl.indexOf(',');
    if (comma < 0) {
      throw StateError('Failed to encode captured camera frame.');
    }
    return base64Decode(dataUrl.substring(comma + 1));
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      for (final track in stream.getTracks().toDart) {
        track.stop();
      }
    } catch (_) {
      // Ignore already stopped tracks.
    }
    video.srcObject = null;
  }
}
