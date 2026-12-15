import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:provider/provider.dart';

import '../viewmodels/auth_viewmodel.dart';

class FaceCheckView extends StatefulWidget {
  const FaceCheckView({super.key});

  @override
  State<FaceCheckView> createState() => _FaceCheckViewState();
}

class _FaceCheckViewState extends State<FaceCheckView> {
  static const int _framesNeeded = 6;
  static const Duration _timeout = Duration(seconds: 25);

  final _detector = FaceDetector(
    options: FaceDetectorOptions(performanceMode: FaceDetectorMode.fast),
  );

  CameraController? _camera;
  Timer? _timeoutTimer;
  bool _processing = false;
  bool _finished = false;
  int _goodFrames = 0;
  String _hint = 'Iniciando cámara…';

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _startCamera();
  }

  Future<void> _startCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        _fail('No se encontró ninguna cámara en el dispositivo.');
        return;
      }
      final front = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _camera = controller;
        _hint = 'Coloca tu rostro frente a la cámara';
      });
      await controller.startImageStream(_onFrame);
      _timeoutTimer = Timer(_timeout, () {
        if (!_finished) _reject('No se detectó tu rostro a tiempo.');
      });
    } on CameraException catch (e) {
      if (e.code == 'CameraAccessDenied' ||
          e.code == 'CameraAccessDeniedWithoutPrompt' ||
          e.code == 'CameraAccessRestricted') {
        _fail('Permiso de cámara denegado. Actívalo en los ajustes de la app.');
      } else {
        _fail('No se pudo abrir la cámara (${e.code}).');
      }
    }
  }

  InputImage? _toInputImage(CameraImage image) {
    final camera = _camera;
    if (camera == null) return null;
    final rotation = InputImageRotationValue.fromRawValue(
      camera.description.sensorOrientation,
    );
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (rotation == null || format == null) return null;
    if (format != InputImageFormat.nv21) return null;
    if (image.planes.length != 1) return null;
    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_processing || _finished) return;
    _processing = true;
    try {
      final input = _toInputImage(image);
      if (input == null) return;
      final faces = await _detector.processImage(input);
      if (!mounted || _finished) return;

      if (faces.length == 1) {
        _goodFrames++;
        setState(() => _hint = 'Rostro detectado, mantén la posición…');
        if (_goodFrames >= _framesNeeded) await _success();
      } else {
        _goodFrames = 0;
        setState(() {
          _hint = faces.isEmpty
              ? 'No se ve ningún rostro'
              : 'Debe aparecer una sola persona';
        });
      }
    } finally {
      _processing = false;
    }
  }

  Future<void> _stopCamera() async {
    _timeoutTimer?.cancel();
    final camera = _camera;
    if (camera != null && camera.value.isStreamingImages) {
      await camera.stopImageStream();
    }
  }

  Future<void> _success() async {
    _finished = true;
    await _stopCamera();
    if (!mounted) return;
    final vm = context.read<AuthViewModel>();
    await vm.faceVerified();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
  }

  Future<void> _reject(String reason) async {
    _finished = true;
    await _stopCamera();
    if (!mounted) return;
    context.read<AuthViewModel>().faceRejected(reason);
    Navigator.of(context).pop();
  }

  void _fail(String reason) {
    if (_finished || !mounted) return;
    _finished = true;
    context.read<AuthViewModel>().faceUnavailable(reason);
    Navigator.of(context).pop();
  }

  Future<void> _cancel() async {
    _finished = true;
    await _stopCamera();
    if (!mounted) return;
    context.read<AuthViewModel>().faceCanceled();
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    _camera?.dispose();
    _detector.close();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_finished) _cancel();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: const Text('Verificación facial'),
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
        ),
        body: Column(
          children: [
            Expanded(
              child: Center(
                child: camera != null && camera.value.isInitialized
                    ? ClipOval(
                        child: SizedBox(
                          width: 300,
                          height: 380,
                          child: FittedBox(
                            fit: BoxFit.cover,
                            child: SizedBox(
                              width: camera.value.previewSize!.height,
                              height: camera.value.previewSize!.width,
                              child: CameraPreview(camera),
                            ),
                          ),
                        ),
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Text(
                    _hint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 18),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: _cancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
