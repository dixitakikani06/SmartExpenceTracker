// Draws the Android launcher icons from the logo in lib/ui/widgets/brand.dart,
// so the phone's home screen shows the same mark as the app.
//
// Run from the mobile folder after changing the logo:
//   flutter test tool/launcher_icons_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:expense_tracker/ui/app_colors.dart';
import 'package:expense_tracker/ui/widgets/brand.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _res = 'android/app/src/main/res';

/// Pixels per dp in each density folder.
const _densities = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};

void main() {
  testWidgets('write launcher icons', (tester) async {
    await tester.runAsync(() async {
      for (final MapEntry(key: folder, value: scale) in _densities.entries) {
        // Older Android: the whole icon, 48 dp. Same tile as AppIconTile.
        await _write('$_res/mipmap-$folder/ic_launcher.png', (48 * scale).round(), _legacy);
        // Android 8+: the logo alone on a 108 dp layer; the system adds the background and shape.
        await _write('$_res/mipmap-$folder/ic_launcher_foreground.png', (108 * scale).round(), _foreground);
      }
    });
  });
}

/// White-to-mint rounded square with the logo, with a small margin like other legacy icons.
void _legacy(Canvas canvas, double size) {
  final margin = size * 0.04;
  final tile = Rect.fromLTWH(margin, margin, size - margin * 2, size - margin * 2);
  final k = tile.width / 192; // AppIconTile is designed at 192
  canvas.drawRRect(
    RRect.fromRectAndRadius(tile, Radius.circular(44 * k)),
    Paint()..shader = AppColors.iconTileGradient.createShader(tile),
  );
  // Same padding as AppIconTile: 21 left/right, 24 top, 18 bottom.
  final logo = Rect.fromLTRB(tile.left + 21 * k, tile.top + 24 * k, tile.right - 21 * k, tile.bottom - 18 * k);
  _logo(canvas, logo);
}

/// The logo inside the 66 dp safe zone of the 108 dp layer, so no mask shape clips it.
void _foreground(Canvas canvas, double size) {
  final box = size * 60 / 108; // the drawn shapes fill about 78% of this box
  final logo = Rect.fromCenter(center: Offset(size / 2, size / 2 + size * 0.01), width: box, height: box);
  _logo(canvas, logo);
}

void _logo(Canvas canvas, Rect r) {
  canvas.save();
  canvas.translate(r.left, r.top);
  const LogoPainter().paint(canvas, r.size);
  canvas.restore();
}

Future<void> _write(String path, int px, void Function(Canvas canvas, double size) draw) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder), px.toDouble());
  final image = await recorder.endRecording().toImage(px, px);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}
