import 'dart:typed_data';
import 'package:camera/camera.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Camera screen ported from ai_mascot/lib/pages/camera_page.dart
/// Supports front/back camera switching and gallery fallback, returning Uint8List bytes.
class SelfieCameraPage extends StatefulWidget {
  final bool preferFrontCamera;
  final String title;

  const SelfieCameraPage({
    super.key,
    this.preferFrontCamera = true,
    this.title = 'Snap Selfie for Mascot',
  });

  @override
  State<SelfieCameraPage> createState() => _SelfieCameraPageState();
}

class _SelfieCameraPageState extends State<SelfieCameraPage> {
  CameraController? _controller;
  Future<void>? _initializeControllerFuture;
  CameraDescription? _backCamera;
  CameraDescription? _frontCamera;
  late bool _isUsingFrontCamera;
  String? _cameraError;

  @override
  void initState() {
    super.initState();
    _isUsingFrontCamera = widget.preferFrontCamera;
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      for (final camera in cameras) {
        if (camera.lensDirection == CameraLensDirection.back) {
          _backCamera = camera;
        } else if (camera.lensDirection == CameraLensDirection.front) {
          _frontCamera = camera;
        }
      }

      final initialCamera = widget.preferFrontCamera
          ? (_frontCamera ?? _backCamera)
          : (_backCamera ?? _frontCamera);

      if (initialCamera != null) {
        _isUsingFrontCamera =
            initialCamera.lensDirection == CameraLensDirection.front;
        final controller = CameraController(
          initialCamera,
          ResolutionPreset.medium,
          enableAudio: false,
        );
        _controller = controller;
        _initializeControllerFuture = controller.initialize();
        if (mounted) setState(() {});
      } else {
        if (mounted) {
          setState(() {
            _cameraError = 'No camera detected on this device.';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _cameraError = 'Camera initialization failed: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _switchCamera() async {
    if (_backCamera != null && _frontCamera != null) {
      await _controller?.dispose();
      _isUsingFrontCamera = !_isUsingFrontCamera;
      final newCamera = _isUsingFrontCamera ? _frontCamera! : _backCamera!;
      final controller = CameraController(
        newCamera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      _controller = controller;
      _initializeControllerFuture = controller.initialize();
      if (mounted) setState(() {});
    }
  }

  Future<void> _takePicture() async {
    try {
      if (_controller == null || _initializeControllerFuture == null) return;
      await _initializeControllerFuture;
      final XFile image = await _controller!.takePicture();
      final Uint8List bytes = await image.readAsBytes();
      if (!mounted) return;
      Navigator.pop(context, bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error taking picture: $e')),
      );
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final picker = ImagePicker();
      final XFile? picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked == null) return;
      final Uint8List bytes = await picked.readAsBytes();
      if (!mounted) return;
      Navigator.pop(context, bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking image: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF1D4ED8);
    const deepNavy = Color(0xFF0F172A);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: deepNavy,
        title: Text(
          widget.title,
          style: const TextStyle(
            color: deepNavy,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.photo_library_outlined, color: primaryBlue),
            onPressed: _pickFromGallery,
            tooltip: 'Pick from Gallery',
          ),
          if (_backCamera != null && _frontCamera != null)
            IconButton(
              icon: const Icon(
                Icons.flip_camera_ios_outlined,
                color: primaryBlue,
              ),
              onPressed: _switchCamera,
              tooltip: 'Switch Camera',
            ),
        ],
      ),
      body: _cameraError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.camera_enhance_rounded,
                        color: primaryBlue,
                        size: 52,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _cameraError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: _pickFromGallery,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Choose Photo from Gallery'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : (_controller == null || _initializeControllerFuture == null)
              ? const Center(
                  child: CircularProgressIndicator(color: primaryBlue),
                )
              : FutureBuilder<void>(
                  future: _initializeControllerFuture,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.camera_enhance_rounded,
                                  color: primaryBlue,
                                  size: 52,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Camera unavailable: ${snapshot.error}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                ElevatedButton.icon(
                                  onPressed: _pickFromGallery,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryBlue,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  icon: const Icon(Icons.photo_library_outlined),
                                  label: const Text('Choose Photo from Gallery'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }
                    if (snapshot.connectionState == ConnectionState.done &&
                        _controller!.value.isInitialized) {
                      final previewSize = _controller!.value.previewSize;
                      final isLandscape = MediaQuery.orientationOf(context) ==
                          Orientation.landscape;
                      final rawW = previewSize?.width ?? 640;
                      final rawH = previewSize?.height ?? 480;
                      final boxWidth = isLandscape ? rawW : rawH;
                      final boxHeight = isLandscape ? rawH : rawW;
                      return Column(
                        children: [
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x140F172A),
                                    blurRadius: 20,
                                    offset: Offset(0, 8),
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              width: double.infinity,
                              child: FittedBox(
                                fit: BoxFit.cover,
                                child: SizedBox(
                                  width: boxWidth,
                                  height: boxHeight,
                                  child: CameraPreview(_controller!),
                                ),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 20,
                              horizontal: 32,
                            ),
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              border: Border(
                                top: BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                            ),
                            child: SafeArea(
                              top: false,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _pickFromGallery,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: primaryBlue,
                                      side: const BorderSide(
                                        color: Color(0xFFE2E8F0),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.photo_library_outlined,
                                    ),
                                    label: const Text(
                                      'Gallery',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  FloatingActionButton.large(
                                    onPressed: _takePicture,
                                    backgroundColor: primaryBlue,
                                    foregroundColor: Colors.white,
                                    elevation: 2,
                                    heroTag: 'take_picture',
                                    child: const Icon(
                                      Icons.camera_alt_rounded,
                                      size: 34,
                                    ),
                                  ),
                                  if (_backCamera != null &&
                                      _frontCamera != null)
                                    IconButton(
                                      icon: const Icon(
                                        Icons.flip_camera_ios_outlined,
                                        color: deepNavy,
                                        size: 28,
                                      ),
                                      onPressed: _switchCamera,
                                    )
                                  else
                                    const SizedBox(width: 48),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    }
                    return const Center(
                      child: CircularProgressIndicator(
                        color: primaryBlue,
                      ),
                    );
                  },
                ),
    );
  }
}
