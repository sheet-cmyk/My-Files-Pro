import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;

enum ImageEditFilter { normal, scanner, bw }

class ImageEditorScreen extends StatefulWidget {
  final File imageFile;
  final Uint8List? existingBytes;

  const ImageEditorScreen({
    required this.imageFile,
    this.existingBytes,
    super.key,
  });

  static Future<Uint8List?> push(BuildContext ctx, File file,
          {Uint8List? existing}) =>
      Navigator.push<Uint8List>(
        ctx,
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) =>
              ImageEditorScreen(imageFile: file, existingBytes: existing),
        ),
      );

  @override
  State<ImageEditorScreen> createState() => _ImageEditorScreenState();
}

class _ImageEditorScreenState extends State<ImageEditorScreen> {
  ImageEditFilter _filter = ImageEditFilter.normal;
  double _cropTop = 0;
  double _cropBottom = 0;
  double _cropLeft = 0;
  double _cropRight = 0;
  int _rotation = 0; // 0-3, each = 90°
  bool _applying = false;
  List<double>? _origSize; // [width, height]

  @override
  void initState() {
    super.initState();
    _loadSize();
  }

  Future<void> _loadSize() async {
    final bytes =
        widget.existingBytes ?? await widget.imageFile.readAsBytes();
    final s = await compute(_decodeSizeIso, bytes);
    if (mounted && s != null) setState(() => _origSize = s);
  }

  List<double> get _effSize {
    if (_origSize == null) return [0, 0];
    final w = _origSize![0] * (1 - _cropLeft - _cropRight);
    final h = _origSize![1] * (1 - _cropTop - _cropBottom);
    return _rotation % 2 == 0 ? [w, h] : [h, w];
  }

  ColorFilter get _cf {
    switch (_filter) {
      case ImageEditFilter.bw:
        return const ColorFilter.matrix([
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      case ImageEditFilter.scanner:
        // high-contrast grayscale (paper look)
        return const ColorFilter.matrix([
          0.598, 1.174, 0.228, 0, -80,
          0.598, 1.174, 0.228, 0, -80,
          0.598, 1.174, 0.228, 0, -80,
          0, 0, 0, 1, 0,
        ]);
      default:
        return const ColorFilter.mode(Colors.transparent, BlendMode.dst);
    }
  }

  Future<void> _apply() async {
    setState(() => _applying = true);
    try {
      final src =
          widget.existingBytes ?? await widget.imageFile.readAsBytes();
      final result = await compute(_processImageIso, {
        'bytes': src,
        'filter': _filter.index,
        'cropTop': _cropTop,
        'cropBottom': _cropBottom,
        'cropLeft': _cropLeft,
        'cropRight': _cropRight,
        'rotation': _rotation,
      });
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (mounted) {
        setState(() => _applying = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('خطأ: $e', style: GoogleFonts.cairo()),
          backgroundColor: Colors.red,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF12121E),
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(child: _buildPreview()),
              _buildFilterBar(),
              _buildCropSection(),
              _buildInfoRow(),
              _buildApplyBtn(),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: const Color(0xFF1A1A2E),
      child: Row(children: [
        _hBtn(
            Icons.arrow_forward_ios_rounded, () => Navigator.pop(context)),
        const Spacer(),
        Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Text('تعديل الصورة',
              style: GoogleFonts.cairo(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Colors.white)),
          Text('فلتر • قص • تدوير',
              style: GoogleFonts.cairo(
                  fontSize: 11, color: Colors.white38)),
        ]),
        const Spacer(),
        _hBtn(Icons.rotate_right_rounded,
            () => setState(() => _rotation = (_rotation + 1) % 4),
            label: '${_rotation * 90}°'),
      ]),
    );
  }

  Widget _hBtn(IconData icon, VoidCallback onTap, {String? label}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: label != null
            ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
            : const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: label != null
            ? Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, color: Colors.white, size: 18),
                const SizedBox(width: 4),
                Text(label,
                    style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: Colors.white70,
                        fontWeight: FontWeight.w700)),
              ])
            : Icon(icon, color: Colors.white, size: 18),
      ),
    );
  }

  Widget _buildPreview() {
    final hasCrop = _cropTop > 0 || _cropBottom > 0 ||
        _cropLeft > 0 || _cropRight > 0;

    final imageWidget = ColorFiltered(
      colorFilter: _cf,
      child: widget.existingBytes != null
          ? Image.memory(widget.existingBytes!, fit: BoxFit.contain)
          : Image.file(widget.imageFile, fit: BoxFit.contain),
    );

    return Container(
      color: const Color(0xFF0A0A14),
      child: LayoutBuilder(builder: (_, constraints) {
        // Compute where the image actually renders inside the container
        // (BoxFit.contain + rotation)
        double? imgW, imgH;
        if (_origSize != null) {
          imgW = _rotation % 2 == 0 ? _origSize![0] : _origSize![1];
          imgH = _rotation % 2 == 0 ? _origSize![1] : _origSize![0];
        }
        Rect? imgRect;
        if (imgW != null && imgH != null) {
          final cW = constraints.maxWidth;
          final cH = constraints.maxHeight;
          final scale = math.min(cW / imgW, cH / imgH);
          final rW = imgW * scale;
          final rH = imgH * scale;
          imgRect = Rect.fromLTWH(
              (cW - rW) / 2, (cH - rH) / 2, rW, rH);
        }

        return Stack(fit: StackFit.expand, children: [
          Center(
            child: Transform.rotate(
              angle: _rotation * math.pi / 2,
              child: imageWidget,
            ),
          ),
          // Crop overlay — only over the actual image area
          if (hasCrop && imgRect != null)
            IgnorePointer(
              child: Stack(children: [
                // dark mask ONLY over image rect, not letterbox
                Positioned(
                  left: imgRect.left,
                  top: imgRect.top,
                  width: imgRect.width,
                  height: imgRect.height,
                  child: CustomPaint(
                    painter: _CropPainter(
                        top: _cropTop,
                        bottom: _cropBottom,
                        left: _cropLeft,
                        right: _cropRight),
                  ),
                ),
              ]),
            ),
          // hint when crop is active
          if (hasCrop)
            Positioned(
              bottom: 8,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'المنطقة الداخلة ستُحفظ',
                    style: GoogleFonts.cairo(
                        fontSize: 11, color: Colors.white70),
                  ),
                ),
              ),
            ),
        ]);
      }),
    );
  }

  Widget _buildFilterBar() {
    final options = [
      (ImageEditFilter.normal, 'عادي', Icons.image_rounded),
      (ImageEditFilter.scanner, 'سكنر', Icons.document_scanner_rounded),
      (ImageEditFilter.bw, 'أبيض وأسود', Icons.invert_colors_rounded),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      color: const Color(0xFF1A1A2E),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: options.map((o) {
          final sel = _filter == o.$1;
          return GestureDetector(
            onTap: () => setState(() => _filter = o.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 5),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: sel
                    ? Colors.blue.shade700
                    : Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(22),
                border: sel
                    ? null
                    : Border.all(color: Colors.white12, width: 1),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(o.$3,
                    size: 15,
                    color: sel ? Colors.white : Colors.white54),
                const SizedBox(width: 6),
                Text(o.$2,
                    style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: sel ? Colors.white : Colors.white54)),
              ]),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCropSection() {
    final hasCrop = _cropTop > 0 || _cropBottom > 0 ||
        _cropLeft > 0 || _cropRight > 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
      color: const Color(0xFF12121E),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          hasCrop
              ? GestureDetector(
                  onTap: () => setState(() {
                    _cropTop = _cropBottom = _cropLeft = _cropRight = 0;
                  }),
                  child: Text('إعادة ضبط',
                      style: GoogleFonts.cairo(
                          fontSize: 12, color: Colors.orange)),
                )
              : const SizedBox(),
          Text('القص',
              style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white60)),
        ]),
        _cropSlider('أعلى', _cropTop,
            (v) { if (v + _cropBottom < 0.85) setState(() => _cropTop = v); }),
        _cropSlider('أسفل', _cropBottom,
            (v) { if (v + _cropTop < 0.85) setState(() => _cropBottom = v); }),
        _cropSlider('يسار', _cropLeft,
            (v) { if (v + _cropRight < 0.85) setState(() => _cropLeft = v); }),
        _cropSlider('يمين', _cropRight,
            (v) { if (v + _cropLeft < 0.85) setState(() => _cropRight = v); }),
      ]),
    );
  }

  Widget _cropSlider(
      String label, double value, ValueChanged<double> onChange) {
    return SizedBox(
      height: 34,
      child: Row(children: [
        SizedBox(
          width: 36,
          child: Text('${(value * 100).round()}%',
              style: GoogleFonts.cairo(
                  fontSize: 11,
                  color: Colors.white38,
                  fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderThemeData(
              trackHeight: 2,
              activeTrackColor: Colors.blue.shade700,
              inactiveTrackColor: Colors.white12,
              thumbColor: Colors.white,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
                value: value, min: 0, max: 0.45, onChanged: onChange),
          ),
        ),
        SizedBox(
          width: 36,
          child: Text(label,
              style: GoogleFonts.cairo(
                  fontSize: 11,
                  color: Colors.white38,
                  fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }

  Widget _buildInfoRow() {
    final sz = _effSize;
    final filterName = _filter == ImageEditFilter.scanner
        ? 'سكنر'
        : _filter == ImageEditFilter.bw
            ? 'أبيض وأسود'
            : 'عادي';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            sz[0] > 0 ? '${sz[0].round()} × ${sz[1].round()} px' : '',
            style:
                GoogleFonts.cairo(fontSize: 11, color: Colors.white24),
          ),
          Text(
            '$filterName · تدوير ${_rotation * 90}°',
            style:
                GoogleFonts.cairo(fontSize: 11, color: Colors.white24),
          ),
        ],
      ),
    );
  }

  Widget _buildApplyBtn() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: ElevatedButton.icon(
        onPressed: _applying ? null : _apply,
        icon: _applying
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2))
            : const Icon(Icons.check_circle_rounded, color: Colors.white),
        label: Text(
            _applying ? 'جارٍ المعالجة...' : 'تطبيق التعديلات',
            style: GoogleFonts.cairo(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: Colors.white)),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.blue.shade700,
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }
}

// ── Crop overlay painter ──────────────────────────────────────────────────────

class _CropPainter extends CustomPainter {
  final double top, bottom, left, right;
  const _CropPainter(
      {required this.top,
      required this.bottom,
      required this.left,
      required this.right});

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()
      ..color = Colors.black.withValues(alpha: 0.55)
      ..style = PaintingStyle.fill;
    final w = size.width;
    final h = size.height;
    if (top > 0) canvas.drawRect(Rect.fromLTWH(0, 0, w, h * top), dim);
    if (bottom > 0)
      canvas.drawRect(
          Rect.fromLTWH(0, h * (1 - bottom), w, h * bottom), dim);
    if (left > 0)
      canvas.drawRect(
          Rect.fromLTWH(0, h * top, w * left, h * (1 - top - bottom)),
          dim);
    if (right > 0)
      canvas.drawRect(
          Rect.fromLTWH(w * (1 - right), h * top, w * right,
              h * (1 - top - bottom)),
          dim);

    // white crop border
    canvas.drawRect(
      Rect.fromLTWH(w * left, h * top, w * (1 - left - right),
          h * (1 - top - bottom)),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // corner squares
    final cp = Paint()..color = Colors.white..style = PaintingStyle.fill;
    const cs = 8.0;
    final x0 = w * left;
    final y0 = h * top;
    final x1 = w * (1 - right);
    final y1 = h * (1 - bottom);
    for (final c in [
      Offset(x0 - cs / 2, y0 - cs / 2),
      Offset(x1 - cs / 2, y0 - cs / 2),
      Offset(x0 - cs / 2, y1 - cs / 2),
      Offset(x1 - cs / 2, y1 - cs / 2),
    ]) {
      canvas.drawRect(Rect.fromLTWH(c.dx, c.dy, cs, cs), cp);
    }
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.top != top ||
      old.bottom != bottom ||
      old.left != left ||
      old.right != right;
}

// ── Isolate functions ─────────────────────────────────────────────────────────

List<double>? _decodeSizeIso(Uint8List bytes) {
  final d = img.decodeImage(bytes);
  if (d == null) return null;
  return [d.width.toDouble(), d.height.toDouble()];
}

Uint8List _processImageIso(Map<String, dynamic> p) {
  var image = img.decodeImage(p['bytes'] as Uint8List)!;

  // Rotate
  final rot = (p['rotation'] as int) % 4;
  if (rot == 1) image = img.copyRotate(image, angle: 90);
  else if (rot == 2) image = img.copyRotate(image, angle: 180);
  else if (rot == 3) image = img.copyRotate(image, angle: 270);

  // Crop
  final cT = p['cropTop'] as double;
  final cB = p['cropBottom'] as double;
  final cL = p['cropLeft'] as double;
  final cR = p['cropRight'] as double;
  if (cT > 0 || cB > 0 || cL > 0 || cR > 0) {
    final x = (image.width * cL).round().clamp(0, image.width - 2);
    final y = (image.height * cT).round().clamp(0, image.height - 2);
    final w = (image.width * (1 - cL - cR))
        .round()
        .clamp(1, image.width - x);
    final h = (image.height * (1 - cT - cB))
        .round()
        .clamp(1, image.height - y);
    image = img.copyCrop(image, x: x, y: y, width: w, height: h);
  }

  // Filter
  final fi = p['filter'] as int;
  if (fi == ImageEditFilter.bw.index) {
    image = img.grayscale(image);
  } else if (fi == ImageEditFilter.scanner.index) {
    image = img.grayscale(image);
    image = img.adjustColor(image, contrast: 2.2, brightness: 1.1);
  }

  return Uint8List.fromList(img.encodeJpg(image, quality: 92));
}
