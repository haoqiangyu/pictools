import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pictools/widgets/crop_overlay.dart';

Future<Rect Function()> mountCrop(
  WidgetTester tester, {
  Size image = const Size(600, 400),
  Rect rect = const Rect.fromLTWH(.1, .1, .8, .8),
  double? ratio,
}) async {
  var current = rect;
  await tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: SizedBox(
          width: 300,
          height: 300 / image.aspectRatio,
          child: StatefulBuilder(
            builder: (context, setState) => CropOverlay(
              imageSize: image,
              cropRect: current,
              aspectRatio: ratio,
              onCropRectChanged: (value) => setState(() => current = value),
            ),
          ),
        ),
      ),
    ),
  );
  return () => current;
}

void main() {
  for (final image in [const Size(600, 400), const Size(400, 600)]) {
    for (final ratio in [1.0, 4 / 3, 9 / 16]) {
      for (final corner in [
        const Offset(0, 0),
        const Offset(1, 0),
        const Offset(0, 1),
        const Offset(1, 1),
      ]) {
        testWidgets(
          'locked $ratio crop on $image keeps opposite corner $corner anchored',
          (tester) async {
            final normalizedRatio = ratio / image.aspectRatio;
            final w = normalizedRatio > 1 ? .7 : .7 * normalizedRatio;
            final h = w / normalizedRatio;
            final start = Rect.fromCenter(
              center: const Offset(.5, .5),
              width: w,
              height: h,
            );
            final value = await mountCrop(
              tester,
              image: image,
              rect: start,
              ratio: ratio,
            );
            final bounds = tester.getRect(find.byType(CropOverlay));
            final left = corner.dx == 0, top = corner.dy == 0;
            final point =
                bounds.topLeft +
                Offset(
                  (left ? start.left : start.right) * bounds.width,
                  (top ? start.top : start.bottom) * bounds.height,
                );
            final gesture = await tester.startGesture(point);
            await gesture.moveBy(Offset(left ? 22 : -22, top ? 22 : -22));
            await tester.pump();
            final resized = value();
            expect(resized.width, lessThan(start.width));
            expect(
              resized.width * image.width / (resized.height * image.height),
              closeTo(ratio, .00001),
            );
            expect(
              left ? resized.right : resized.left,
              closeTo(left ? start.right : start.left, .00001),
            );
            expect(
              top ? resized.bottom : resized.top,
              closeTo(top ? start.bottom : start.top, .00001),
            );
            await gesture.moveBy(
              Offset(left ? -1000 : 1000, top ? -1000 : 1000),
            );
            await tester.pump();
            final expanded = value();
            expect(expanded.left, greaterThanOrEqualTo(-.00001));
            expect(expanded.top, greaterThanOrEqualTo(-.00001));
            expect(expanded.right, lessThanOrEqualTo(1.00001));
            expect(expanded.bottom, lessThanOrEqualTo(1.00001));
            expect(
              expanded.width * image.width / (expanded.height * image.height),
              closeTo(ratio, .00001),
            );
            await gesture.up();
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
  testWidgets(
    'dragging anywhere along an edge resizes without moving its anchor',
    (tester) async {
      final value = await mountCrop(tester, image: const Size(600, 600));
      final bounds = tester.getRect(find.byType(CropOverlay));
      final gesture = await tester.startGesture(
        bounds.topLeft + const Offset(90, 30),
      );
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();
      expect(value().top, closeTo(.1 + 40 / 300, .001));
      expect(value().bottom, closeTo(.9, .001));
      expect(value().left, closeTo(.1, .001));
      await gesture.up();
    },
  );
  testWidgets(
    'pinch resizes selection and lifting a finger continues without a jump',
    (tester) async {
      final value = await mountCrop(tester, image: const Size(600, 600));
      final center = tester.getCenter(find.byType(CropOverlay));
      final first = await tester.startGesture(
        center - const Offset(60, 0),
        pointer: 1,
      );
      final second = await tester.startGesture(
        center + const Offset(60, 0),
        pointer: 2,
      );
      await first.moveBy(const Offset(20, 0));
      await second.moveBy(const Offset(-20, 0));
      await tester.pump();
      await first.moveBy(const Offset(10, 0));
      await second.moveBy(const Offset(-10, 0));
      await tester.pump();
      expect(value().width, lessThan(.8));
      expect(value().width, closeTo(value().height, .00001));
      final beforeLift = value();
      await second.up();
      await tester.pump();
      expect(value(), beforeLift);
      await first.moveBy(const Offset(5, 5));
      await tester.pump();
      final rebased = value();
      await first.moveBy(const Offset(15, 15));
      await tester.pump();
      expect(value().width, closeTo(rebased.width, .00001));
      expect((value().center - rebased.center).distance, lessThan(.1));
      await first.up();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('full-size edge keeps its entire 48 point target reachable', (
    tester,
  ) async {
    final value = await mountCrop(
      tester,
      image: const Size(600, 600),
      rect: const Rect.fromLTWH(0, 0, 1, 1),
    );
    final origin = tester.getTopLeft(find.byType(CropOverlay));
    final gesture = await tester.startGesture(origin + const Offset(40, 100));
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    expect(value().left, closeTo(.1, .0001));
    expect(value().top, 0);
    expect(value().right, 1);
    expect(value().bottom, 1);
    await gesture.up();
  });

  testWidgets('full-size crop corner has a touch-friendly drag target', (
    WidgetTester tester,
  ) async {
    Rect changedRect = const Rect.fromLTWH(0, 0, 1, 1);

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 300,
            height: 300,
            child: CropOverlay(
              imageSize: const Size(300, 300),
              cropRect: changedRect,
              onCropRectChanged: (rect) => changedRect = rect,
            ),
          ),
        ),
      ),
    );

    final overlay = find.byType(CropOverlay);
    final start = tester.getTopLeft(overlay) + const Offset(40, 40);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(30, 30));
    await gesture.up();
    await tester.pump();

    expect(changedRect.left, greaterThan(0));
    expect(changedRect.top, greaterThan(0));
    expect(changedRect.right, 1);
    expect(changedRect.bottom, 1);
  });
}
