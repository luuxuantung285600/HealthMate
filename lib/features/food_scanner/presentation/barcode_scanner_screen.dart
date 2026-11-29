import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_icons.dart';
import '../data/barcode_product_service.dart';
import '../data/barcode_scanner_service.dart';
import '../models/barcode_product_models.dart';
import '../providers/food_scanner_providers.dart';
import 'barcode_product_detail_sheet.dart';

enum WaoScanMode { barcode, foodPhoto }

final barcodeMealScannerProvider =
    Provider<Future<BarcodeMealSelection?> Function(BuildContext)>(
      (ref) =>
          (context) => Navigator.push<BarcodeMealSelection>(
            context,
            MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
          ),
    );

/// Wao-style full-screen camera scanner supporting both Barcode and Food Photo
/// recognition with animated purple viewfinder brackets and gallery picker.
class BarcodeScannerScreen extends ConsumerStatefulWidget {
  const BarcodeScannerScreen({
    this.mode = WaoScanMode.barcode,
    this.directSave = false,
    this.initialTime,
    super.key,
  });

  final WaoScanMode mode;
  final bool directSave;
  final DateTime? initialTime;

  @override
  ConsumerState<BarcodeScannerScreen> createState() =>
      _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends ConsumerState<BarcodeScannerScreen>
    with SingleTickerProviderStateMixin {
  final _scannerService = BarcodeScannerService();
  final _productService = BarcodeProductService();
  final _imagePicker = ImagePicker();
  late final MobileScannerController _controller;
  late final AnimationController _laserController;
  bool _isProcessing = false;
  bool _torchOn = false;
  String? _lastScanned;
  String _statusMessage = 'Đang xử lý...';

  @override
  void initState() {
    super.initState();
    _controller = _scannerService.getController();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _laserController.dispose();
    _scannerService.dispose();
    _productService.dispose();
    super.dispose();
  }

  Future<void> _toggleTorch() async {
    try {
      await _scannerService.toggleTorch();
      if (mounted) setState(() => _torchOn = !_torchOn);
    } catch (_) {}
  }

  Future<void> _openResult(
    BarcodeProduct product, {
    Uint8List? photoBytes,
  }) async {
    final result = await Navigator.push<BarcodeMealSelection>(
      context,
      MaterialPageRoute(
        builder: (_) => BarcodeProductDetailSheet(
          product: product,
          photoBytes: photoBytes,
          directSave: widget.directSave,
          initialTime: widget.initialTime,
        ),
      ),
    );
    if (result != null && mounted) {
      Navigator.pop(context, result);
    }
  }

  Future<void> _handleBarcodeValue(String barcode) async {
    setState(() {
      _isProcessing = true;
      _lastScanned = barcode;
      _statusMessage = 'Đang tra cứu sản phẩm...';
    });

    try {
      await _controller.stop();
      final product = await _productService.lookupBarcode(barcode);
      if (!mounted) return;

      if (product != null) {
        await _openResult(product);
        if (!mounted) return;
      } else {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Không tìm thấy sản phẩm'),
            content: Text(
              'Mã vạch "$barcode" chưa có trong cơ sở dữ liệu. Bạn có thể quét lại hoặc thử chọn ảnh khác.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Quét lại'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Lỗi tra cứu'),
          content: Text(
            e is BarcodeLookupFailure
                ? e.message
                : 'Chưa thể tra cứu mã vạch. Hãy thử lại.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Thử lại'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) {
        try {
          await _controller.start();
        } catch (_) {}
        setState(() {
          _isProcessing = false;
          _lastScanned = null;
        });
      }
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (widget.mode != WaoScanMode.barcode || _isProcessing) return;
    final barcode = capture.barcodes.firstOrNull?.rawValue;
    if (barcode == null || barcode.isEmpty || _lastScanned == barcode) return;
    await _handleBarcodeValue(barcode);
  }

  Future<void> _pickFromGallery() async {
    if (_isProcessing) return;
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    if (widget.mode == WaoScanMode.barcode) {
      setState(() {
        _isProcessing = true;
        _statusMessage = 'Đang đọc mã vạch từ ảnh...';
      });
      StreamSubscription<BarcodeCapture>? sub;
      try {
        final completer = Completer<BarcodeCapture?>();
        sub = _controller.barcodes.listen(
          (capture) {
            if (!completer.isCompleted) completer.complete(capture);
          },
          onError: (Object err, StackTrace st) {
            if (!completer.isCompleted) completer.completeError(err, st);
          },
        );
        final found = await _controller.analyzeImage(picked.path);
        BarcodeCapture? capture;
        if (found) {
          capture = await completer.future.timeout(
            const Duration(seconds: 3),
            onTimeout: () => null,
          );
        }
        await sub.cancel();
        sub = null;
        final code = capture?.barcodes.firstOrNull?.rawValue;
        if (!mounted) return;
        if (code != null && code.isNotEmpty) {
          await _handleBarcodeValue(code);
          return;
        }
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không nhận diện được mã vạch trong ảnh này.'),
          ),
        );
      } catch (_) {
        if (!mounted) return;
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chưa đọc được mã vạch từ ảnh. Hãy thử ảnh rõ nét hơn.'),
          ),
        );
      } finally {
        await sub?.cancel();
      }
      return;
    }

    await _analyzeFoodImage(picked);
  }

  Future<void> _captureFoodPhoto() async {
    if (_isProcessing) return;
    final picked = await _imagePicker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    await _analyzeFoodImage(picked);
  }

  Future<void> _analyzeFoodImage(XFile file) async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'Đang nhận diện món ăn...';
    });
    try {
      final bytes = await file.readAsBytes();
      final mime = file.mimeType ?? 'image/jpeg';
      final suggestion = await ref
          .read(foodScannerServiceProvider)
          .analyze(bytes: bytes, mimeType: mime);
      if (!mounted) return;

      if (!suggestion.isFood) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Ảnh này không phải món ăn. Hãy chụp hoặc chọn ảnh món ăn rõ nét hơn.',
            ),
          ),
        );
        return;
      }

      final nutrition = suggestion.estimatedNutritionPer100g?.totals;
      if (nutrition == null) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Chưa đủ dữ liệu calo cho món này. Hãy thử ảnh rõ hơn hoặc nhập món thủ công.',
            ),
          ),
        );
        return;
      }

      final product = BarcodeProduct(
        barcode: 'photo_${DateTime.now().millisecondsSinceEpoch}',
        name: suggestion.dishName,
        nutrition: nutrition,
        servingSizeG: suggestion.estimatedServingGrams ?? 100,
        basis: BarcodeNutritionBasis.per100g,
        source: 'Nhận diện món ăn · HealthMate',
      );
      setState(() => _isProcessing = false);
      await _openResult(product, photoBytes: bytes);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBarcode = widget.mode == WaoScanMode.barcode;
    final title = isBarcode ? 'Quét mã barcode' : 'Nhận diện món ăn';
    final hint = isBarcode
        ? 'Di chuyển camera vào mã vạch để quét.'
        : 'Chụp ảnh hoặc chọn ảnh món ăn để nhận diện.';

    return Scaffold(
      backgroundColor: const Color(0xFF0A0910),
      appBar: AppBar(
        backgroundColor: const Color(0xFF12111D),
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(AppIcons.chevronLeft),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _isProcessing ? null : _toggleTorch,
            icon: Icon(
              _torchOn ? AppIcons.zap : AppIcons.zapOff,
              color: _torchOn ? const Color(0xFFFACC15) : Colors.white,
            ),
            tooltip: 'Đèn flash',
          ),
        ],
      ),
      body: Stack(
        children: [
          // Live camera feed
          Positioned.fill(
            child: MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (context, error, child) => const ColoredBox(
                color: Color(0xFF0A0910),
              ),
            ),
          ),
          // Subtle dark vignette for legibility
          Positioned.fill(
            child: IgnorePointer(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.32),
              ),
            ),
          ),
          // Top Premium quota banner (matching Image 2)
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
              decoration: BoxDecoration(
                color: const Color(0xFF191826).withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      isBarcode
                          ? 'Quét mã vạch tự động cập nhật dinh dưỡng'
                          : 'Nhận diện nhanh món ăn & khẩu phần',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: () => context.push(AppRoutes.premium),
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6C65B),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Text(
                        'Premium',
                        style: TextStyle(
                          color: Color(0xFF14121E),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Centered purple viewfinder + laser sweep + gallery picker (Image 2)
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 20),
                SizedBox(
                  width: 264,
                  height: isBarcode ? 176 : 230,
                  child: AnimatedBuilder(
                    animation: _laserController,
                    builder: (context, _) => CustomPaint(
                      painter: _WaoViewfinderPainter(
                        progress: _laserController.value,
                        color: const Color(0xFF9C72FF),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                // "Chọn ảnh từ thư viện" button (exact Image 2)
                TextButton.icon(
                  key: const ValueKey('scanner-pick-gallery'),
                  onPressed: _isProcessing ? null : _pickFromGallery,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                  ),
                  icon: const Icon(AppIcons.images, size: 22),
                  label: const Text(
                    'Chọn ảnh từ thư viện',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (!isBarcode) ...[
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    key: const ValueKey('scanner-capture-photo'),
                    onPressed: _isProcessing ? null : _captureFoodPhoto,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF9C72FF),
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 26,
                        vertical: 14,
                      ),
                    ),
                    icon: const Icon(AppIcons.camera, size: 20),
                    label: const Text(
                      'Chụp ảnh món ăn',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Loading overlay
          if (_isProcessing)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.68),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(
                        color: Color(0xFF9C72FF),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _statusMessage,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WaoViewfinderPainter extends CustomPainter {
  const _WaoViewfinderPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const corner = 28.0;
    const radius = 16.0;

    // Animated sweeping purple glow band (exact Image 2)
    final beamY = 14 + (h - 28) * progress;
    final beamRect = Rect.fromLTWH(4, (beamY - 26).clamp(4, h - 8), w - 8, 28);
    final beamPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.0),
          color.withValues(alpha: 0.55),
          color.withValues(alpha: 0.92),
        ],
      ).createShader(beamRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(beamRect, const Radius.circular(8)),
      beamPaint,
    );

    // 4 crisp purple rounded-corner brackets
    final bracketPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, corner)
        ..lineTo(0, radius)
        ..quadraticBezierTo(0, 0, radius, 0)
        ..lineTo(corner + 18, 0),
      bracketPaint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(w - corner - 18, 0)
        ..lineTo(w - radius, 0)
        ..quadraticBezierTo(w, 0, w, radius)
        ..lineTo(w, corner),
      bracketPaint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, h - corner)
        ..lineTo(0, h - radius)
        ..quadraticBezierTo(0, h, radius, h)
        ..lineTo(corner + 18, h),
      bracketPaint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(w - corner - 18, h)
        ..lineTo(w - radius, h)
        ..quadraticBezierTo(w, h, w, h - radius)
        ..lineTo(w, h - corner),
      bracketPaint,
    );
  }

  @override
  bool shouldRepaint(_WaoViewfinderPainter old) => old.progress != progress;
}
