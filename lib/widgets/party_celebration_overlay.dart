import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PartyCelebrationOverlay {
  static void show(BuildContext context) {
    HapticFeedback.mediumImpact();

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _PartyCelebrationLayer(
        onFinished: () {
          if (entry.mounted) {
            entry.remove();
          }
        },
      ),
    );
    overlay.insert(entry);
  }
}

class _PartyCelebrationLayer extends StatefulWidget {
  final VoidCallback onFinished;

  const _PartyCelebrationLayer({required this.onFinished});

  @override
  State<_PartyCelebrationLayer> createState() => _PartyCelebrationLayerState();
}

class _PartyCelebrationLayerState extends State<_PartyCelebrationLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_ConfettiParticle> _particles;

  static const List<Color> _fillColors = [
    Color(0xFFF472B6), // Pink
    Color(0xFFA78BFA), // Lavender
    Color(0xFF60A5FA), // Sky Blue
    Color(0xFF4ADE80), // Mint Green
    Color(0xFFFACC15), // Gold
  ];

  static const List<Color> _strokeColors = [
    Color(0xFFDB2777),
    Color(0xFF7C3AED),
    Color(0xFF2563EB),
    Color(0xFF16A34A),
    Color(0xFFEAB308),
  ];

  @override
  void initState() {
    super.initState();
    final rng = math.Random();
    _particles = List.generate(90, (i) {
      final colorIdx = i % _fillColors.length;
      final shapeRoll = rng.nextDouble();
      final _ConfettiShape shape;
      if (shapeRoll < 0.24) {
        shape = _ConfettiShape.star;
      } else if (shapeRoll < 0.44) {
        shape = _ConfettiShape.ribbon;
      } else {
        shape = _ConfettiShape.diamond;
      }

      // Fan out wide from bottom across the entire screen
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * 1.85;
      final speed = 1.05 + rng.nextDouble() * 1.15;

      return _ConfettiParticle(
        startXFraction: 0.5 + (rng.nextDouble() - 0.5) * 0.35,
        vx: math.cos(angle) * speed * (1.15 + rng.nextDouble() * 0.65),
        vy: math.sin(angle) * speed,
        gravity: 0.36 + rng.nextDouble() * 0.28,
        size: shape == _ConfettiShape.ribbon
            ? 24.0 + rng.nextDouble() * 14.0
            : (shape == _ConfettiShape.star
                ? 14.0 + rng.nextDouble() * 10.0
                : 9.0 + rng.nextDouble() * 6.0),
        rotation: rng.nextDouble() * math.pi * 2,
        angularVelocity: (rng.nextDouble() - 0.5) * 8.0,
        swayPhase: rng.nextDouble() * math.pi * 2,
        swayAmp: 16.0 + rng.nextDouble() * 24.0,
        fillColor: shape == _ConfettiShape.star ? _fillColors[4] : _fillColors[colorIdx],
        strokeColor: shape == _ConfettiShape.star ? _strokeColors[4] : _strokeColors[colorIdx],
        shape: shape,
      );
    });

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onFinished();
        }
      });

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              size: Size.infinite,
              painter: _ConfettiPainter(
                progress: _controller.value,
                particles: _particles,
              ),
            );
          },
        ),
      ),
    );
  }
}

enum _ConfettiShape { diamond, star, ribbon }

class _ConfettiParticle {
  final double startXFraction;
  final double vx;
  final double vy;
  final double gravity;
  final double size;
  final double rotation;
  final double angularVelocity;
  final double swayPhase;
  final double swayAmp;
  final Color fillColor;
  final Color strokeColor;
  final _ConfettiShape shape;

  const _ConfettiParticle({
    required this.startXFraction,
    required this.vx,
    required this.vy,
    required this.gravity,
    required this.size,
    required this.rotation,
    required this.angularVelocity,
    required this.swayPhase,
    required this.swayAmp,
    required this.fillColor,
    required this.strokeColor,
    required this.shape,
  });
}

class _ConfettiPainter extends CustomPainter {
  final double progress;
  final List<_ConfettiParticle> particles;

  const _ConfettiPainter({
    required this.progress,
    required this.particles,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Elapsed time in seconds (1.9s total)
    final t = progress * 1.9;
    final opacity = progress < 0.72 ? 1.0 : ((1.0 - progress) / 0.28).clamp(0.0, 1.0);
    if (opacity <= 0) return;

    final fillPaint = Paint()..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeJoin = StrokeJoin.round;

    for (final p in particles) {
      // Exponential air drag slows horizontal & vertical burst naturally
      final drag = (1.0 - math.exp(-1.45 * t)) / 1.45;
      final x = p.startXFraction * size.width +
          p.vx * size.width * drag +
          math.sin(t * 4.5 + p.swayPhase) * p.swayAmp * progress;
      final y = size.height +
          16 +
          p.vy * size.height * drag +
          0.5 * p.gravity * size.height * t * t;

      if (y > size.height + 40 || y < -50 || x < -50 || x > size.width + 50) {
        continue;
      }

      fillPaint.color = p.fillColor.withValues(alpha: opacity);
      strokePaint.color = p.strokeColor.withValues(alpha: opacity);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotation + p.angularVelocity * t);

      switch (p.shape) {
        case _ConfettiShape.diamond:
          final w = p.size * 0.55;
          final h = p.size * 0.42;
          final path = Path()
            ..moveTo(-w * 0.6, -h)
            ..lineTo(w, -h * 0.65)
            ..lineTo(w * 0.6, h)
            ..lineTo(-w, h * 0.65)
            ..close();
          canvas.drawPath(path, fillPaint);
          canvas.drawPath(path, strokePaint);
          break;

        case _ConfettiShape.star:
          final outer = p.size * 0.55;
          final inner = outer * 0.46;
          final path = Path();
          for (int i = 0; i < 10; i++) {
            final r = i.isEven ? outer : inner;
            final a = -math.pi / 2 + i * math.pi / 5;
            final px = math.cos(a) * r;
            final py = math.sin(a) * r;
            if (i == 0) {
              path.moveTo(px, py);
            } else {
              path.lineTo(px, py);
            }
          }
          path.close();
          canvas.drawPath(path, fillPaint);
          canvas.drawPath(path, strokePaint);
          break;

        case _ConfettiShape.ribbon:
          final len = p.size;
          final thick = 5.5;
          final path = Path()
            ..moveTo(-len * 0.5, 0)
            ..quadraticBezierTo(0, -len * 0.38, len * 0.5, -len * 0.08)
            ..lineTo(len * 0.5, -len * 0.08 + thick)
            ..quadraticBezierTo(0, -len * 0.38 + thick, -len * 0.5, thick)
            ..close();
          canvas.drawPath(path, fillPaint);
          canvas.drawPath(path, strokePaint);
          break;
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
