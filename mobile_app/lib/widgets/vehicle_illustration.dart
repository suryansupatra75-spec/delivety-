import 'package:flutter/material.dart';

import '../models/delivery_models.dart';
import '../theme/app_theme.dart';

/// Custom-painted vehicle tier badge for DropJet fleet tiers.
class VehicleIllustration extends StatelessWidget {
  const VehicleIllustration({
    super.key,
    required this.tier,
    this.size = 52,
    this.isSelected = false,
  });

  final VehicleTier tier;
  final double size;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isSelected ? Colors.white : DropJetColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected ? DropJetColors.primaryLight : DropJetColors.border,
        ),
      ),
      child: CustomPaint(
        painter: _VehicleTierPainter(tier: tier),
      ),
    );
  }
}

class _VehicleTierPainter extends CustomPainter {
  _VehicleTierPainter({required this.tier});

  final VehicleTier tier;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bodyPaint = Paint()..color = DropJetColors.primary;
    final cargoPaint = Paint()..color = DropJetColors.accent;
    final wheelPaint = Paint()..color = DropJetColors.deepSlate;
    final cabinPaint = Paint()..color = DropJetColors.primaryDark;

    switch (tier) {
      case VehicleTier.bike:
        // Delivery box on rear + sleek bike frame + 2 wheels
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.16, h * 0.30, w * 0.28, h * 0.22),
            const Radius.circular(4),
          ),
          cargoPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.34, h * 0.44, w * 0.36, h * 0.14),
            const Radius.circular(6),
          ),
          bodyPaint,
        );
        canvas.drawCircle(Offset(w * 0.28, h * 0.68), w * 0.11, wheelPaint);
        canvas.drawCircle(Offset(w * 0.72, h * 0.68), w * 0.11, wheelPaint);

      case VehicleTier.threeWheeler:
        // Covered cargo hood + auto cabin + 3-wheeler stance
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.14, h * 0.28, w * 0.42, h * 0.34),
            const Radius.circular(5),
          ),
          cargoPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.56, h * 0.34, w * 0.26, h * 0.28),
            const Radius.circular(6),
          ),
          bodyPaint,
        );
        canvas.drawCircle(Offset(w * 0.26, h * 0.69), w * 0.10, wheelPaint);
        canvas.drawCircle(Offset(w * 0.74, h * 0.69), w * 0.10, wheelPaint);

      case VehicleTier.miniTruck:
        // 7ft box truck cargo + cab
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.12, h * 0.24, w * 0.50, h * 0.38),
            const Radius.circular(4),
          ),
          bodyPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.62, h * 0.36, w * 0.24, h * 0.26),
            const Radius.circular(4),
          ),
          cabinPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(w * 0.18, h * 0.32, w * 0.36, h * 0.08),
          cargoPaint,
        );
        canvas.drawCircle(Offset(w * 0.28, h * 0.69), w * 0.10, wheelPaint);
        canvas.drawCircle(Offset(w * 0.72, h * 0.69), w * 0.10, wheelPaint);

      case VehicleTier.pickup8ft:
        // 8ft open-bed pickup with heavy crate
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.12, h * 0.26, w * 0.36, h * 0.22),
            const Radius.circular(3),
          ),
          cargoPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.10, h * 0.44, w * 0.48, h * 0.18),
            const Radius.circular(4),
          ),
          bodyPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.58, h * 0.30, w * 0.30, h * 0.32),
            const Radius.circular(5),
          ),
          cabinPaint,
        );
        canvas.drawCircle(Offset(w * 0.25, h * 0.69), w * 0.11, wheelPaint);
        canvas.drawCircle(Offset(w * 0.74, h * 0.69), w * 0.11, wheelPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VehicleTierPainter oldDelegate) =>
      oldDelegate.tier != tier;
}
