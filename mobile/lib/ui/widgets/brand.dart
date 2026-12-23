import 'package:flutter/material.dart';

import '../app_colors.dart';

/// The logo mark (wallet, growth chart, coin), drawn from the Figma vectors so it
/// stays sharp at any size. Its shapes are laid out on a 512-unit grid.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 48});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: const CustomPaint(painter: LogoPainter()),
      );
}

class LogoPainter extends CustomPainter {
  const LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 512, size.height / 512);

    RRect box(double l, double t, double r, double b, double radius) =>
        RRect.fromLTRBR(l, t, r, b, Radius.circular(radius));
    final fill = Paint()..isAntiAlias = true;

    canvas.drawCircle(const Offset(176, 142), 52, fill..color = AppColors.gold);
    canvas.drawRRect(box(56, 162, 440, 414, 48), fill..color = AppColors.primary);
    canvas.drawRRect(box(208, 216, 456, 360, 40), fill..color = AppColors.mint);
    canvas.drawRRect(box(232, 240, 432, 336, 16), fill..color = AppColors.primary);

    final stroke = Paint()
      ..color = AppColors.mint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeJoin = StrokeJoin.miter
      ..isAntiAlias = true;
    canvas.drawPath(
      Path()
        ..moveTo(254, 308)
        ..lineTo(292, 270)
        ..lineTo(322, 300)
        ..lineTo(380, 242),
      stroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(348, 244)
        ..lineTo(384, 244)
        ..lineTo(384, 280),
      stroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(LogoPainter oldDelegate) => false;
}

/// The launcher-icon tile: the logo on a white-to-mint rounded square. The same tile
/// is used on the splash, sign-in pages and inside the app.
class AppIconTile extends StatelessWidget {
  const AppIconTile({super.key, this.size = 44, this.shadow = true});
  final double size;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final k = size / 192;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppColors.iconTileGradient,
        borderRadius: BorderRadius.circular(44 * k),
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: AppColors.night.withValues(alpha: 0.18),
                  blurRadius: 24 * k + 2,
                  offset: Offset(0, 8 * k + 1),
                ),
              ]
            : null,
      ),
      padding: EdgeInsets.fromLTRB(21 * k, 24 * k, 21 * k, 18 * k),
      child: const CustomPaint(painter: LogoPainter()),
    );
  }
}

/// Icon tile plus "Smart Expense / TRACKER".
class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key, this.iconSize = 44, this.onDark = false, this.vertical = false});
  final double iconSize;
  final bool onDark;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final big = vertical;
    final name = Text(
      'Smart Expense',
      style: TextStyle(
        fontSize: big ? 28 : 18,
        fontWeight: FontWeight.w800,
        letterSpacing: big ? -0.4 : -0.2,
        color: onDark ? AppColors.onBrand : AppColors.textPrimary,
        height: 1.15,
      ),
    );
    final tag = Text(
      'TRACKER',
      style: TextStyle(
        fontSize: big ? 12 : 10,
        fontWeight: FontWeight.w600,
        letterSpacing: big ? 4.8 : 2.4,
        color: onDark ? AppColors.mint : AppColors.primary,
      ),
    );

    if (vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIconTile(size: iconSize),
          const SizedBox(height: 20),
          name,
          const SizedBox(height: 4),
          tag,
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIconTile(size: iconSize),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [name, tag]),
      ],
    );
  }
}
