import 'package:flutter/material.dart';

import '../models/delivery_models.dart';
import '../theme/app_theme.dart';

/// Fast, zero-SDK vector map preview with subtle roads, curved route polyline,
/// pickup/dropoff pins, optional nearby drivers, and animated driver progress.
class RouteMapPreview extends StatefulWidget {
  const RouteMapPreview({
    super.key,
    required this.pickup,
    required this.dropoff,
    this.stops = const [],
    this.showNearbyDrivers = false,
    this.driverProgress,
    this.etaLabel,
    this.height = 240,
  });

  final LocationPoint pickup;
  final LocationPoint dropoff;
  final List<LocationPoint> stops;
  final bool showNearbyDrivers;
  final double? driverProgress;
  final String? etaLabel;
  final double height;

  @override
  State<RouteMapPreview> createState() => _RouteMapPreviewState();
}

class _RouteMapPreviewState extends State<RouteMapPreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, _) {
                return CustomPaint(
                  painter: _VectorMapPainter(
                    pulse: _pulseController.value,
                    stopCount: widget.stops.length,
                    showNearbyDrivers: widget.showNearbyDrivers,
                    driverProgress: widget.driverProgress,
                  ),
                );
              },
            ),
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: DropJetColors.card.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: DropJetColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: DropJetColors.success,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      widget.etaLabel ??
                          '${widget.pickup.name} → ${widget.dropoff.name}',
                      style: DropJetTextStyles.etaTabular.copyWith(
                        color: DropJetColors.deepSlate,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.showNearbyDrivers)
              Positioned(
                right: 12,
                bottom: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: DropJetColors.deepSlate.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bolt_rounded,
                        color: DropJetColors.accent,
                        size: 14,
                      ),
                      SizedBox(width: 4),
                      Text(
                        '4 drivers nearby',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _VectorMapPainter extends CustomPainter {
  _VectorMapPainter({
    required this.pulse,
    required this.stopCount,
    required this.showNearbyDrivers,
    required this.driverProgress,
  });

  final double pulse;
  final int stopCount;
  final bool showNearbyDrivers;
  final double? driverProgress;

  @override
  void paint(Canvas canvas, Size size) {
    // Map background canvas
    final bgPaint = Paint()..color = const Color(0xFFEEF2F7);
    canvas.drawRect(Offset.zero & size, bgPaint);

    // Subtle city blocks & road grid
    final blockPaint = Paint()..color = const Color(0xFFE5EAF2);
    for (var i = 0; i < 4; i++) {
      final left = size.width * (0.08 + i * 0.24);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, size.height * 0.16, size.width * 0.16, 44),
          const Radius.circular(6),
        ),
        blockPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, size.height * 0.58, size.width * 0.16, 48),
          const Radius.circular(6),
        ),
        blockPaint,
      );
    }

    final roadPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Horizontal & diagonal arterial roads
    canvas.drawLine(
      Offset(0, size.height * 0.42),
      Offset(size.width, size.height * 0.48),
      roadPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.28, 0),
      Offset(size.width * 0.36, size.height),
      roadPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.72, 0),
      Offset(size.width * 0.65, size.height),
      roadPaint,
    );

    final pickup = Offset(size.width * 0.22, size.height * 0.66);
    final dropoff = Offset(size.width * 0.78, size.height * 0.30);
    final control = Offset(size.width * 0.48, size.height * 0.18);

    // Curved route polyline
    final routePath = Path()
      ..moveTo(pickup.dx, pickup.dy)
      ..quadraticBezierTo(control.dx, control.dy, dropoff.dx, dropoff.dy);

    final routeShadow = Paint()
      ..color = DropJetColors.primary.withValues(alpha: 0.2)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(routePath, routeShadow);

    final routeLine = Paint()
      ..color = DropJetColors.primary
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(routePath, routeLine);

    // Optional intermediate waypoint pin
    if (stopCount > 0) {
      final mid = _quadraticPoint(pickup, control, dropoff, 0.5);
      canvas.drawCircle(mid, 6, Paint()..color = DropJetColors.primary);
      canvas.drawCircle(mid, 3, Paint()..color = Colors.white);
    }

    // Nearby live vehicle markers on HomeScreen
    if (showNearbyDrivers) {
      final nearby = [
        Offset(size.width * 0.18, size.height * 0.36),
        Offset(size.width * 0.46, size.height * 0.72),
        Offset(size.width * 0.62, size.height * 0.44),
        Offset(size.width * 0.84, size.height * 0.68),
      ];
      for (final pos in nearby) {
        canvas.drawCircle(
          pos,
          7,
          Paint()..color = DropJetColors.deepSlate,
        );
        canvas.drawCircle(
          pos,
          3.5,
          Paint()..color = DropJetColors.accent,
        );
      }
    }

    // Pulsing pickup & dropoff pins
    _drawPin(canvas, pickup, DropJetColors.success, pulse);
    _drawPin(canvas, dropoff, DropJetColors.accent, 1 - pulse);

    // Animated driver progress marker on TrackingScreen
    if (driverProgress != null) {
      final t = driverProgress!.clamp(0.0, 1.0).toDouble();
      final pos = _quadraticPoint(pickup, control, dropoff, t);
      canvas.drawCircle(
        pos,
        13,
        Paint()..color = DropJetColors.primary.withValues(alpha: 0.22),
      );
      canvas.drawCircle(
        pos,
        8,
        Paint()..color = DropJetColors.primary,
      );
      canvas.drawCircle(
        pos,
        3.5,
        Paint()..color = Colors.white,
      );
    }
  }

  void _drawPin(Canvas canvas, Offset center, Color color, double pulseVal) {
    canvas.drawCircle(
      center,
      10 + pulseVal * 6,
      Paint()..color = color.withValues(alpha: 0.22),
    );
    canvas.drawCircle(center, 8, Paint()..color = Colors.white);
    canvas.drawCircle(center, 5.5, Paint()..color = color);
  }

  Offset _quadraticPoint(Offset p0, Offset p1, Offset p2, double t) {
    final u = 1 - t;
    return Offset(
      u * u * p0.dx + 2 * u * t * p1.dx + t * t * p2.dx,
      u * u * p0.dy + 2 * u * t * p1.dy + t * t * p2.dy,
    );
  }

  @override
  bool shouldRepaint(covariant _VectorMapPainter oldDelegate) {
    return oldDelegate.pulse != pulse ||
        oldDelegate.stopCount != stopCount ||
        oldDelegate.showNearbyDrivers != showNearbyDrivers ||
        oldDelegate.driverProgress != driverProgress;
  }
}
