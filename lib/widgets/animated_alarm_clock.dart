import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ── Image assets for each style ───────────────────────────────────────────────

const List<String> kAlarmClockImages = [
  'assets/alarm_icons/clock1.png', // red   classic
  'assets/alarm_icons/clock2.png', // yellow cute
  'assets/alarm_icons/clock3.png', // black  classic
  'assets/alarm_icons/clock4.png', // pink   pig
  'assets/alarm_icons/clock5.png', // pink   rabbit
];

// ── Animated alarm clock icon ─────────────────────────────────────────────────

class AnimatedAlarmClock extends StatefulWidget {
  final int    style;     // 0–4
  final int    count;
  final int    maxCount;
  final double size;

  const AnimatedAlarmClock({
    super.key,
    required this.style,
    required this.count,
    required this.maxCount,
    this.size = 62,
  });

  @override
  State<AnimatedAlarmClock> createState() => _AnimatedAlarmClockState();
}

class _AnimatedAlarmClockState extends State<AnimatedAlarmClock>
    with SingleTickerProviderStateMixin {
  late AnimationController _shakeCtrl;
  late Animation<double>   _shakeAnim;
  late Timer               _clockTimer;
  DateTime                 _now = DateTime.now();

  @override
  void initState() {
    super.initState();

    // Shake: two rapid swings then pause (like a ringing alarm)
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat();

    _shakeAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0,   end:  0.08), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 0.08,  end: -0.08), weight: 25),
      TweenSequenceItem(tween: Tween(begin: -0.08, end:  0.08), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 0.08,  end: -0.08), weight: 25),
      TweenSequenceItem(tween: Tween(begin: -0.08, end:  0.0),  weight: 13),
    ]).animate(CurvedAnimation(parent: _shakeCtrl, curve: Curves.easeInOut));

    // Update clock hands every second
    _clockTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) { if (mounted) setState(() => _now = DateTime.now()); },
    );
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _clockTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final imgPath = kAlarmClockImages[widget.style.clamp(0, 4)];

    return AnimatedBuilder(
      animation: _shakeAnim,
      builder: (_, child) => Transform.rotate(
        angle: _shakeAnim.value,
        child: child,
      ),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // ── Clock image ──────────────────────────────────────────────────
          SizedBox(
            width:  widget.size,
            height: widget.size,
            child: Image.asset(
              imgPath,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Icon(
                Icons.alarm_rounded,
                size: widget.size * 0.6,
                color: const Color(0xFFE8904A),
              ),
            ),
          ),

          // ── Animated clock hands overlay (centered on the clock face) ────
          Align(
            alignment: const Alignment(0, 0.12),
            child: SizedBox(
              width:  widget.size * 0.46,
              height: widget.size * 0.46,
              child: CustomPaint(
                painter: _ClockHandsPainter(now: _now),
              ),
            ),
          ),

        ],
      ),
    );
  }
}

// ── Clock hands painter ────────────────────────────────────────────────────────

class _ClockHandsPainter extends CustomPainter {
  final DateTime now;
  const _ClockHandsPainter({required this.now});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;

    // Subtle transparent background to make hands readable
    canvas.drawCircle(
      c,
      r,
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );

    final hourAngle = _toRadians(
        (now.hour % 12) * 30.0 + now.minute * 0.5 - 90);
    final minAngle  = _toRadians(now.minute * 6.0  + now.second * 0.1 - 90);
    final secAngle  = _toRadians(now.second * 6.0  - 90);

    _drawHand(canvas, c, hourAngle, r * 0.52, 2.8,
        Colors.black.withValues(alpha: 0.85));
    _drawHand(canvas, c, minAngle,  r * 0.72, 2.0,
        Colors.black.withValues(alpha: 0.85));
    _drawHand(canvas, c, secAngle,  r * 0.82, 1.2,
        Colors.red.shade600);

    // Centre cap
    canvas.drawCircle(c, 2.8,
        Paint()..color = Colors.black.withValues(alpha: 0.9));
    canvas.drawCircle(c, 1.4,
        Paint()..color = Colors.red.shade600);
  }

  void _drawHand(Canvas canvas, Offset c, double angle,
      double length, double width, Color color) {
    final paint = Paint()
      ..color       = color
      ..strokeWidth = width
      ..strokeCap   = StrokeCap.round;
    canvas.drawLine(
      c,
      Offset(c.dx + math.cos(angle) * length,
             c.dy + math.sin(angle) * length),
      paint,
    );
  }

  double _toRadians(double deg) => deg * math.pi / 180;

  @override
  bool shouldRepaint(covariant _ClockHandsPainter old) => old.now != now;
}

// ── Style picker sheet ────────────────────────────────────────────────────────

class AlarmClockStylePicker extends StatefulWidget {
  final int current;
  const AlarmClockStylePicker({super.key, required this.current});

  @override
  State<AlarmClockStylePicker> createState() => _AlarmClockStylePickerState();
}

class _AlarmClockStylePickerState extends State<AlarmClockStylePicker> {
  late int _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.current;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 40, height: 4,
          decoration: BoxDecoration(
            color: Colors.grey.shade300,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'شكل المنبه',
          style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(kAlarmClockImages.length, (i) {
            final selected = _selected == i;
            return GestureDetector(
              onTap: () => setState(() => _selected = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 56, height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: selected
                        ? const Color(0xFFE8904A)
                        : Colors.grey.shade200,
                    width: selected ? 2.5 : 1.5,
                  ),
                  color: selected
                      ? const Color(0xFFE8904A).withValues(alpha: 0.08)
                      : Colors.grey.shade50,
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: const Color(0xFFE8904A).withValues(alpha: 0.25),
                            blurRadius: 8, spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Image.asset(
                    kAlarmClockImages[i],
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.alarm_rounded, color: Color(0xFFE8904A)),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 20),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFE8904A),
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: () => Navigator.pop(context, _selected),
          child: Text(
            'تأكيد',
            style: GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ),
      ]),
    );
  }
}
