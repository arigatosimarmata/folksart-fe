import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../platform/camera_capture.dart';
import '../platform/file_picker.dart';
import '../theme/app_colors.dart';

class ProfilePhotoResult {
  const ProfilePhotoResult.updated(this.bytes) : removed = false;
  const ProfilePhotoResult.removed() : bytes = null, removed = true;

  final Uint8List? bytes;
  final bool removed;
}

Future<ProfilePhotoResult?> showProfilePhotoEditor(
  BuildContext context, {
  Uint8List? initialBytes,
  String avatarUrl = '',
  Future<LocalFile?> Function({String? capture})? pickFileOverride,
}) => showDialog<ProfilePhotoResult>(
  context: context,
  barrierDismissible: false,
  builder: (_) => ProfilePhotoEditorDialog(
    initialBytes: initialBytes,
    avatarUrl: avatarUrl,
    pickFileOverride: pickFileOverride,
  ),
);

enum _PhotoStudioMode { crop, camera }

class ProfilePhotoEditorDialog extends StatefulWidget {
  const ProfilePhotoEditorDialog({
    super.key,
    this.initialBytes,
    this.avatarUrl = '',
    this.pickFileOverride,
  });

  final Uint8List? initialBytes;
  final String avatarUrl;
  final Future<LocalFile?> Function({String? capture})? pickFileOverride;

  /// Test-only hooks for exercising browser camera capture without hardware.
  static bool? cameraSupportedOverride;
  static Future<List<CameraDeviceOption>> Function()? listCamerasOverride;
  static Future<CameraPreviewSession> Function({
    String? deviceId,
    bool preferFront,
  })?
  openCameraOverride;
  static Future<Uint8List> Function(
    ui.Image image,
    Rect srcRect,
    Rect dstRect,
    int outSize,
  )?
  encodePngOverride;

  @override
  State<ProfilePhotoEditorDialog> createState() =>
      _ProfilePhotoEditorDialogState();
}

class _ProfilePhotoEditorDialogState extends State<ProfilePhotoEditorDialog> {
  static const double _viewportSize = 276;
  static const double _circleDiameter = 228;
  static const int _exportSize = 512;

  _PhotoStudioMode _mode = _PhotoStudioMode.crop;
  ui.Image? _decodedImage;
  bool _decoding = false;
  bool _saving = false;
  String? _error;

  double _zoom = 1.0;
  Offset _offset = Offset.zero;
  double _gestureStartZoom = 1.0;
  Offset _gestureLastFocal = Offset.zero;
  bool _dragging = false;

  List<CameraDeviceOption> _cameras = const [];
  String? _selectedDeviceId;
  bool _preferFront = true;
  CameraPreviewSession? _cameraSession;
  bool _cameraLoading = false;
  bool _capturing = false;
  String? _cameraError;

  bool get _cameraSupported =>
      ProfilePhotoEditorDialog.cameraSupportedOverride ??
      isCameraCaptureSupported;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialBytes;
    if (initial != null && initial.isNotEmpty) {
      unawaited(_loadSourceBytes(initial));
    }
  }

  @override
  void dispose() {
    unawaited(_disposeCamera());
    _decodedImage?.dispose();
    super.dispose();
  }

  Future<void> _disposeCamera() async {
    final session = _cameraSession;
    _cameraSession = null;
    if (session != null) {
      try {
        await session.dispose();
      } catch (_) {
        // Ignore errors during cleanup.
      }
    }
  }

  Future<void> _loadSourceBytes(Uint8List bytes) async {
    setState(() {
      _decoding = true;
      _error = null;
    });
    try {
      final completer = Completer<ui.Image>();
      ui.decodeImageFromList(bytes, completer.complete);
      final img = await completer.future;
      if (!mounted) {
        img.dispose();
        return;
      }
      _decodedImage?.dispose();
      setState(() {
        _decodedImage = img;
        _decoding = false;
        _zoom = 1.0;
        _offset = Offset.zero;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _decoding = false;
        _error = 'Unable to decode image: $err';
      });
    }
  }

  double _baseScaleFor(ui.Image img) => math.max(
    _circleDiameter / img.width.toDouble(),
    _circleDiameter / img.height.toDouble(),
  );

  Offset _clampOffset(Offset candidate, double zoom) {
    final img = _decodedImage;
    if (img == null) return Offset.zero;
    final scale = _baseScaleFor(img) * zoom;
    final renderW = img.width * scale;
    final renderH = img.height * scale;
    final maxDx = math.max(0.0, (renderW - _circleDiameter) / 2);
    final maxDy = math.max(0.0, (renderH - _circleDiameter) / 2);
    return Offset(
      candidate.dx.clamp(-maxDx, maxDx),
      candidate.dy.clamp(-maxDy, maxDy),
    );
  }

  void _setZoom(double nextZoom) {
    final clampedZoom = nextZoom.clamp(1.0, 3.0);
    setState(() {
      _zoom = clampedZoom;
      _offset = _clampOffset(_offset, clampedZoom);
    });
  }

  Future<void> _pickFile({String? capture}) async {
    setState(() => _error = null);
    try {
      final file = widget.pickFileOverride != null
          ? await widget.pickFileOverride!(capture: capture)
          : await pickLocalFile(
              accept: 'image/png,image/jpeg,image/webp',
              maxBytes: 2 * 1024 * 1024,
              capture: capture,
            );
      if (file == null || !mounted) return;
      await _disposeCamera();
      setState(() => _mode = _PhotoStudioMode.crop);
      await _loadSourceBytes(file.bytes);
    } catch (err) {
      if (!mounted) return;
      setState(() => _error = 'Unable to load photo: $err');
    }
  }

  Future<void> _switchMode(_PhotoStudioMode next) async {
    if (_mode == next) return;
    setState(() {
      _mode = next;
      _error = null;
    });
    if (next == _PhotoStudioMode.camera) {
      await _startCamera();
    } else {
      await _disposeCamera();
    }
  }

  Future<void> _startCamera({String? deviceId, bool? preferFront}) async {
    if (preferFront != null) _preferFront = preferFront;
    if (!_cameraSupported) {
      setState(() {
        _cameraLoading = false;
        _cameraError =
            'Live browser camera is unavailable here. Use the device camera upload fallback below.';
      });
      return;
    }

    setState(() {
      _cameraLoading = true;
      _cameraError = null;
    });
    await _disposeCamera();

    try {
      final listFn =
          ProfilePhotoEditorDialog.listCamerasOverride ?? listCameraDevices;
      final openFn =
          ProfilePhotoEditorDialog.openCameraOverride ?? openCameraPreview;

      final detectedBefore = await listFn();
      final chosenId =
          deviceId ??
          _selectedDeviceId ??
          (detectedBefore.length == 1 && detectedBefore.first.deviceId.isNotEmpty
              ? detectedBefore.first.deviceId
              : null);

      final session = await openFn(
        deviceId: chosenId,
        preferFront: _preferFront,
      );
      if (!mounted) {
        await session.dispose();
        return;
      }

      // Re-enumerate after permission grant so device labels are populated.
      final detectedAfter = await listFn();
      if (!mounted) {
        await session.dispose();
        return;
      }

      final activeId =
          chosenId ??
          (detectedAfter.isNotEmpty && detectedAfter.first.deviceId.isNotEmpty
              ? detectedAfter.first.deviceId
              : null);

      setState(() {
        _cameraSession = session;
        _cameras = detectedAfter;
        _selectedDeviceId = activeId;
        _cameraLoading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _cameraLoading = false;
        _cameraError =
            'Could not access camera (${err.toString().replaceFirst('Exception: ', '')}). Check browser permissions or use the device picker fallback.';
      });
    }
  }

  Future<void> _flipCamera() async {
    if (_cameras.length > 1) {
      final currentIndex = _cameras.indexWhere(
        (c) => c.deviceId == _selectedDeviceId,
      );
      final nextIndex = currentIndex < 0
          ? 0
          : (currentIndex + 1) % _cameras.length;
      final nextDevice = _cameras[nextIndex];
      setState(() => _selectedDeviceId = nextDevice.deviceId);
      await _startCamera(deviceId: nextDevice.deviceId);
      return;
    }
    _selectedDeviceId = null;
    await _startCamera(preferFront: !_preferFront);
  }

  Future<void> _captureFromCamera() async {
    final session = _cameraSession;
    if (session == null || _capturing) return;
    setState(() {
      _capturing = true;
      _cameraError = null;
    });
    try {
      final pngBytes = await session.capturePng();
      await _disposeCamera();
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _mode = _PhotoStudioMode.crop;
      });
      await _loadSourceBytes(pngBytes);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _cameraError = 'Failed to capture photo: $err';
      });
    }
  }

  Future<void> _saveCroppedPhoto() async {
    final img = _decodedImage;
    if (img == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final scale = _baseScaleFor(img) * _zoom;
      final renderW = img.width * scale;
      final renderH = img.height * scale;
      final factor = _exportSize / _circleDiameter;
      final outCenter = Offset(
        _exportSize / 2 + _offset.dx * factor,
        _exportSize / 2 + _offset.dy * factor,
      );
      final srcRect = Rect.fromLTWH(
        0,
        0,
        img.width.toDouble(),
        img.height.toDouble(),
      );
      final dstRect = Rect.fromCenter(
        center: outCenter,
        width: renderW * factor,
        height: renderH * factor,
      );

      final Uint8List outBytes;
      if (ProfilePhotoEditorDialog.encodePngOverride != null) {
        outBytes = await ProfilePhotoEditorDialog.encodePngOverride!(
          img,
          srcRect,
          dstRect,
          _exportSize,
        );
      } else {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(
          recorder,
          Rect.fromLTWH(0, 0, _exportSize.toDouble(), _exportSize.toDouble()),
        );
        canvas.drawImageRect(
          img,
          srcRect,
          dstRect,
          Paint()..filterQuality = FilterQuality.high,
        );
        final picture = recorder.endRecording();
        final outImage = await picture.toImage(_exportSize, _exportSize);
        picture.dispose();
        final byteData = await outImage.toByteData(
          format: ui.ImageByteFormat.png,
        );
        outImage.dispose();
        if (byteData == null) {
          throw StateError('Failed to encode cropped profile photo.');
        }
        outBytes = byteData.buffer.asUint8List();
      }

      await _disposeCamera();
      if (!mounted) return;
      Navigator.of(context).pop(ProfilePhotoResult.updated(outBytes));
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Failed to save cropped photo: $err';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
      contentPadding: const EdgeInsets.fromLTRB(22, 8, 22, 12),
      actionsPadding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
      title: const Row(
        children: [
          Icon(Icons.face_retouching_natural, color: AppColors.primary, size: 22),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Edit Profile Photo',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<_PhotoStudioMode>(
                segments: const [
                  ButtonSegment(
                    value: _PhotoStudioMode.crop,
                    icon: Icon(Icons.crop_free_rounded, size: 17),
                    label: Text('Upload & Focus'),
                  ),
                  ButtonSegment(
                    value: _PhotoStudioMode.camera,
                    icon: Icon(Icons.videocam_outlined, size: 17),
                    label: Text('Use Camera'),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: _saving || _capturing
                    ? null
                    : (selection) => unawaited(_switchMode(selection.first)),
              ),
              const SizedBox(height: 14),
              if (_mode == _PhotoStudioMode.crop)
                _buildCropSection()
              else
                _buildCameraSection(),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              const Text(
                'Updates apply to this browser session until the IAM backend exposes a profile avatar upload API.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: AppColors.secondary),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.initialBytes != null)
          OutlinedButton.icon(
            onPressed: _saving || _capturing
                ? null
                : () async {
                    await _disposeCamera();
                    if (context.mounted) {
                      Navigator.of(context).pop(const ProfilePhotoResult.removed());
                    }
                  },
            icon: const Icon(Icons.delete_outline, size: 16),
            label: const Text('Remove Photo'),
          ),
        TextButton(
          onPressed: _saving
              ? null
              : () async {
                  await _disposeCamera();
                  if (context.mounted) Navigator.of(context).pop();
                },
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed:
              (_mode == _PhotoStudioMode.crop &&
                  _decodedImage != null &&
                  !_decoding &&
                  !_saving)
              ? _saveCroppedPhoto
              : null,
          icon: _saving
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_rounded, size: 17),
          label: const Text('Save Photo'),
        ),
      ],
    );
  }

  Widget _buildCropSection() {
    final img = _decodedImage;
    if (_decoding) {
      return SizedBox(
        width: _viewportSize,
        height: _viewportSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            _CircularPlaceholderFrame(avatarUrl: widget.avatarUrl),
            const CircularProgressIndicator(),
          ],
        ),
      );
    }

    if (img == null) {
      return Column(
        children: [
          _CircularPlaceholderFrame(avatarUrl: widget.avatarUrl),
          const SizedBox(height: 12),
          const Text(
            'Choose an image or take a live photo, then drag and zoom to center your face inside the circle.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: AppColors.secondary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () => unawaited(_pickFile()),
                icon: const Icon(Icons.upload_file_outlined, size: 17),
                label: const Text('Choose from Device'),
              ),
              OutlinedButton.icon(
                onPressed: () => unawaited(_switchMode(_PhotoStudioMode.camera)),
                icon: const Icon(Icons.photo_camera_outlined, size: 17),
                label: const Text('Open Camera'),
              ),
            ],
          ),
        ],
      );
    }

    final scale = _baseScaleFor(img) * _zoom;
    final renderW = img.width * scale;
    final renderH = img.height * scale;
    final dstRect = Rect.fromCenter(
      center: Offset(_viewportSize / 2 + _offset.dx, _viewportSize / 2 + _offset.dy),
      width: renderW,
      height: renderH,
    );

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: _viewportSize,
            height: _viewportSize,
            child: MouseRegion(
              cursor: _dragging
                  ? SystemMouseCursors.grabbing
                  : SystemMouseCursors.grab,
              child: GestureDetector(
                key: const Key('profile-photo-crop-area'),
                behavior: HitTestBehavior.opaque,
                onScaleStart: (details) {
                  setState(() {
                    _dragging = true;
                    _gestureStartZoom = _zoom;
                    _gestureLastFocal = details.focalPoint;
                  });
                },
                onScaleUpdate: (details) {
                  final nextZoom = (details.scale - 1.0).abs() > 0.01
                      ? (_gestureStartZoom * details.scale).clamp(1.0, 3.0)
                      : _zoom;
                  final delta = details.focalPoint - _gestureLastFocal;
                  _gestureLastFocal = details.focalPoint;
                  setState(() {
                    _zoom = nextZoom;
                    _offset = _clampOffset(_offset + delta, nextZoom);
                  });
                },
                onScaleEnd: (_) => setState(() => _dragging = false),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _CropImagePainter(image: img, dstRect: dstRect),
                    ),
                    CustomPaint(
                      painter: _CircularFocusMaskPainter(
                        diameter: _circleDiameter,
                        showGrid: _dragging,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Drag image to adjust focus area · Use zoom slider to frame',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppColors.secondary),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            IconButton(
              tooltip: 'Zoom out',
              visualDensity: VisualDensity.compact,
              onPressed: _zoom > 1.0 ? () => _setZoom(_zoom - 0.15) : null,
              icon: const Icon(Icons.zoom_out_rounded, size: 19),
            ),
            Expanded(
              child: Slider(
                value: _zoom,
                min: 1.0,
                max: 3.0,
                onChanged: _setZoom,
              ),
            ),
            IconButton(
              tooltip: 'Zoom in',
              visualDensity: VisualDensity.compact,
              onPressed: _zoom < 3.0 ? () => _setZoom(_zoom + 0.15) : null,
              icon: const Icon(Icons.zoom_in_rounded, size: 19),
            ),
            SizedBox(
              width: 42,
              child: Text(
                '${(_zoom * 100).round()}%',
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              onPressed: () => setState(() {
                _zoom = 1.0;
                _offset = Offset.zero;
              }),
              icon: const Icon(Icons.center_focus_strong_outlined, size: 16),
              label: const Text('Reset Focus'),
            ),
            OutlinedButton.icon(
              onPressed: () => unawaited(_pickFile()),
              icon: const Icon(Icons.image_outlined, size: 16),
              label: const Text('Change Photo'),
            ),
            OutlinedButton.icon(
              onPressed: () => unawaited(_switchMode(_PhotoStudioMode.camera)),
              icon: const Icon(Icons.photo_camera_outlined, size: 16),
              label: const Text('Retake'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCameraSection() {
    final session = _cameraSession;
    final hasMultiple = _cameras.length > 1;
    final selectedInList =
        _cameras.any((c) => c.deviceId == _selectedDeviceId)
        ? _selectedDeviceId
        : null;

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: _viewportSize,
            height: _viewportSize,
            color: const Color(0xFF0F172A),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (session != null && _cameraError == null)
                  session.buildPreview(),
                CustomPaint(
                  painter: _CircularFocusMaskPainter(
                    diameter: _circleDiameter,
                    showGrid: false,
                    showSilhouette: session == null || _cameraLoading,
                  ),
                ),
                if (_cameraLoading)
                  const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: Colors.white),
                        SizedBox(height: 10),
                        Text(
                          'Starting camera...',
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ],
                    ),
                  )
                else if (_cameraError != null)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.videocam_off_outlined,
                            color: Colors.white70,
                            size: 36,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _cameraError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Positioned(
                    bottom: 8,
                    left: 16,
                    right: 16,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: const Text(
                          'Position face inside circle',
                          style: TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (hasMultiple) ...[
          DropdownButtonFormField<String>(
            initialValue: selectedInList,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Detected camera device',
              prefixIcon: Icon(Icons.videocam_outlined, size: 18),
              isDense: true,
            ),
            items: [
              for (final cam in _cameras)
                DropdownMenuItem(
                  value: cam.deviceId,
                  child: Text(cam.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _cameraLoading || _capturing
                ? null
                : (id) {
                    if (id == null) return;
                    setState(() => _selectedDeviceId = id);
                    unawaited(_startCamera(deviceId: id));
                  },
          ),
          const SizedBox(height: 10),
        ] else if (_cameras.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.outlineSubtle),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.videocam_outlined,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    _cameras.first.label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            if (session != null && _cameraError == null) ...[
              FilledButton.icon(
                onPressed: _cameraLoading || _capturing
                    ? null
                    : () => unawaited(_captureFromCamera()),
                icon: _capturing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.camera_alt_rounded, size: 17),
                label: const Text('Capture Photo'),
              ),
              OutlinedButton.icon(
                onPressed: _cameraLoading || _capturing
                    ? null
                    : () => unawaited(_flipCamera()),
                icon: const Icon(Icons.cameraswitch_outlined, size: 17),
                label: Text(_cameras.length > 1 ? 'Switch Camera' : 'Flip Camera'),
              ),
            ] else ...[
              OutlinedButton.icon(
                onPressed: _cameraLoading
                    ? null
                    : () => unawaited(_startCamera()),
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Retry Camera'),
              ),
              FilledButton.icon(
                onPressed: () => unawaited(_pickFile(capture: 'user')),
                icon: const Icon(Icons.photo_camera_outlined, size: 17),
                label: const Text('Device Camera Picker'),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _CircularPlaceholderFrame extends StatelessWidget {
  const _CircularPlaceholderFrame({required this.avatarUrl});

  final String avatarUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      height: 240,
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.35),
          width: 2.5,
        ),
      ),
      child: avatarUrl.isNotEmpty
          ? ClipOval(
              child: Image.network(
                avatarUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const _EmptyCircleContent(),
              ),
            )
          : const _EmptyCircleContent(),
    );
  }
}

class _EmptyCircleContent extends StatelessWidget {
  const _EmptyCircleContent();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.add_a_photo_outlined,
          size: 46,
          color: AppColors.primary,
        ),
        SizedBox(height: 8),
        Text(
          'Circular Avatar Preview',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _CropImagePainter extends CustomPainter {
  const _CropImagePainter({required this.image, required this.dstRect});

  final ui.Image image;
  final Rect dstRect;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0F172A),
    );
    final srcRect = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    canvas.drawImageRect(
      image,
      srcRect,
      dstRect,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(covariant _CropImagePainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.dstRect != dstRect;
}

class _CircularFocusMaskPainter extends CustomPainter {
  const _CircularFocusMaskPainter({
    required this.diameter,
    required this.showGrid,
    this.showSilhouette = false,
  });

  final double diameter;
  final bool showGrid;
  final bool showSilhouette;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = diameter / 2;
    final circleRect = Rect.fromCircle(center: center, radius: radius);

    // Darken outside the circular focus boundary.
    final overlayPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(circleRect);
    canvas.drawPath(
      overlayPath,
      Paint()..color = Colors.black.withValues(alpha: 0.56),
    );

    if (showSilhouette) {
      final guidePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;
      canvas.drawCircle(
        Offset(center.dx, center.dy - radius * 0.22),
        radius * 0.28,
        guidePaint,
      );
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + radius * 0.52),
          width: radius * 1.15,
          height: radius * 0.9,
        ),
        math.pi * 1.1,
        math.pi * 0.8,
        false,
        guidePaint,
      );
    }

    if (showGrid) {
      final gridPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..strokeWidth = 1;
      canvas.save();
      canvas.clipPath(Path()..addOval(circleRect));
      final thirdW = diameter / 3;
      canvas.drawLine(
        Offset(circleRect.left + thirdW, circleRect.top),
        Offset(circleRect.left + thirdW, circleRect.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(circleRect.left + thirdW * 2, circleRect.top),
        Offset(circleRect.left + thirdW * 2, circleRect.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(circleRect.left, circleRect.top + thirdW),
        Offset(circleRect.right, circleRect.top + thirdW),
        gridPaint,
      );
      canvas.drawLine(
        Offset(circleRect.left, circleRect.top + thirdW * 2),
        Offset(circleRect.right, circleRect.top + thirdW * 2),
        gridPaint,
      );
      canvas.restore();
    }

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  @override
  bool shouldRepaint(covariant _CircularFocusMaskPainter oldDelegate) =>
      oldDelegate.diameter != diameter ||
      oldDelegate.showGrid != showGrid ||
      oldDelegate.showSilhouette != showSilhouette;
}
