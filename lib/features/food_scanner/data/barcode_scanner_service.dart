import 'dart:ui';

import 'package:mobile_scanner/mobile_scanner.dart';

/// Service quản lý barcode scanner (chỉ quét mã vạch sản phẩm 1D, bỏ qua QR quảng cáo).
class BarcodeScannerService {
  static const productFormats = <BarcodeFormat>[
    BarcodeFormat.ean13,
    BarcodeFormat.ean8,
    BarcodeFormat.upcA,
    BarcodeFormat.upcE,
    BarcodeFormat.code128,
    BarcodeFormat.code39,
    BarcodeFormat.itf,
  ];

  MobileScannerController? _controller;

  MobileScannerController getController() {
    _controller ??= MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      torchEnabled: false,
      formats: productFormats,
      cameraResolution: const Size(1280, 720),
    );
    return _controller!;
  }

  void dispose() {
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      // mobile_scanner 4.x exposes a synchronous dispose() API.
      controller.dispose();
    }
  }

  Future<void> toggleTorch() async {
    final controller = _controller;
    if (controller != null) {
      await controller.toggleTorch();
    }
  }

  Future<void> switchCamera() async {
    final controller = _controller;
    if (controller != null) {
      await controller.switchCamera();
    }
  }

  bool get hasTorch {
    final controller = _controller;
    return controller != null && controller.torchState.value == TorchState.on;
  }
}
