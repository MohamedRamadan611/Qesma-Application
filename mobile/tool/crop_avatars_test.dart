import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// Cuts the avatar circles out of the generated sheets (assets_src/avatars/sheets, three circles in a row on white)
/// into 256 px PNGs with transparent corners in assets/avatars.
///
///   flutter test tool/crop_avatars_test.dart
///
/// A "test" only because `flutter test` is the supported way to run dart:ui headlessly.
const _size = 256.0;

/// Sheet number -> keys, left to right. null = a spare that is not shipped.
const _sheets = <int, List<String?>>{
  1: ['02', '05', '12'],
  2: ['01', '03', '04'],
  3: ['06', '07', '08'],
  4: ['09', '10', '11'],
  5: ['13', '14', '15'],
  6: ['16', '17', '18'],
  7: ['19', '20', null],
};

/// Bounding boxes of the non-white shapes, split on empty columns.
List<ui.Rect> _circles(ByteData rgba, int width, int height) {
  bool ink(int x, int y) {
    final i = (y * width + x) * 4;
    return 765 - rgba.getUint8(i) - rgba.getUint8(i + 1) - rgba.getUint8(i + 2) > 20;
  }

  final found = <ui.Rect>[];
  int? left;
  var top = height, bottom = 0;
  for (var x = 0; x <= width; x++) {
    var count = 0, first = height, last = 0;
    for (var y = 0; x < width && y < height; y++) {
      if (!ink(x, y)) continue;
      count++;
      if (y < first) first = y;
      last = y;
    }
    if (count > 2) {
      left ??= x;
      if (first < top) top = first;
      if (last > bottom) bottom = last;
    } else if (left != null) {
      if (x - left > 100) found.add(ui.Rect.fromLTRB(left.toDouble(), top.toDouble(), x.toDouble(), bottom + 1));
      left = null;
      top = height;
      bottom = 0;
    }
  }
  return found;
}

void main() {
  testWidgets('cut the avatar sheets', (tester) async {
    await tester.runAsync(() async {
      for (final sheet in _sheets.entries) {
        final bytes = await File('assets_src/avatars/sheets/sheet_${sheet.key}.png').readAsBytes();
        final image = (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;
        var circles = _circles((await image.toByteData())!, image.width, image.height);
        // Discs that touch come out as one box: they are the same size, so cut it in equal thirds.
        if (circles.length == 1) {
          final all = circles.single;
          circles = [for (var i = 0; i < 3; i++) ui.Rect.fromLTWH(all.left + all.width / 3 * i, all.top, all.width / 3, all.height)];
        }
        expect(circles, hasLength(3), reason: 'sheet ${sheet.key}: $circles');
        for (var i = 0; i < 3; i++) {
          final key = sheet.value[i];
          if (key == null) continue;
          final box = circles[i];
          expect((box.width - box.height).abs(), lessThan(30), reason: 'sheet ${sheet.key} circle $i is not round: $box');
          // The generated discs are a few percent off round: take the circle inscribed in the box, 3 px inside the edge,
          // so nothing is stretched and no white fringe survives on dark backgrounds.
          final source = ui.Rect.fromCircle(center: box.center, radius: box.shortestSide / 2 - 3);
          const target = ui.Rect.fromLTWH(0, 0, _size, _size);
          final recorder = ui.PictureRecorder();
          ui.Canvas(recorder)
            ..clipPath(ui.Path()..addOval(target))
            ..drawImageRect(image, source, target, ui.Paint()..filterQuality = ui.FilterQuality.high);
          final out = await recorder.endRecording().toImage(_size.toInt(), _size.toInt());
          final png = await out.toByteData(format: ui.ImageByteFormat.png);
          await File('assets/avatars/person_$key.png').writeAsBytes(png!.buffer.asUint8List());
        }
      }
    });
  });
}
