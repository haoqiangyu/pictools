import 'dart:io';
import 'package:flutter/material.dart';
import 'package:pictools/models/aspect_ratio.dart';
import 'package:pictools/widgets/crop_overlay.dart';
import 'package:pictools/services/photo_library_service.dart';
import 'package:pictools/layout/foldable_environment.dart';
import 'package:pictools/screens/image_adjust_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:image/image.dart' as img;
import 'package:pictools/main.dart';
import 'package:pictools/models/export_format.dart';
import 'package:pictools/models/export_options.dart';
import 'package:pictools/services/image_processing_service.dart';
import 'package:pictools/services/settings_provider.dart';
import 'package:pictools/services/window_arguments.dart';
import 'package:pictools/src/rust/frb_generated.dart';
import 'package:pictools/screens/home_screen.dart';
import 'package:pictools/providers/image_adjust_provider.dart';
import 'package:provider/provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native codecs, enhancement and editor navigation work', (
    tester,
  ) async {
    await RustLib.init();
    final settings = SettingsProvider();
    await settings.setLanguage('zh_CN');
    await tester.pumpWidget(
      PictoolsApp(
        settingsProvider: settings,
        windowArgs: const WindowArguments(type: WindowType.main),
      ),
    );
    await tester.pumpAndSettle();
    final image = img.Image(width: 128, height: 96, numChannels: 4);
    for (final pixel in image) {
      pixel.setRgba(
        (pixel.x * 7 + pixel.y * 3) % 256,
        (pixel.x * 3 + pixel.y * 7) % 256,
        (pixel.x * 13) % 256,
        255,
      );
    }
    final source = img.encodePng(image);
    for (final format in ExportFormat.values) {
      final output = await ImageProcessingService.export(
        source,
        ExportOptions(format: format, lossless: true),
      );
      final result = img.decodeImage(output)!;
      expect((result.width, result.height), (128, 96), reason: format.name);
    }
    if (const bool.fromEnvironment('TEST_PHOTOS_EXPORT')) {
      await PhotoLibraryService.ensurePermission();
      for (final format in [ExportFormat.png, ExportFormat.jpg]) {
        final bytes = await ImageProcessingService.export(
          source,
          ExportOptions(format: format),
        );
        await PhotoLibraryService.save(
          bytes: bytes,
          fileName: 'pictools-save-qa.${format.extension}',
          format: format,
        );
      }
    }
    final low = await ImageProcessingService.export(
      source,
      const ExportOptions(format: ExportFormat.jpg, quality: 15),
    );
    final high = await ImageProcessingService.export(
      source,
      const ExportOptions(format: ExportFormat.jpg, quality: 95),
    );
    expect(high.length, greaterThan(low.length));
    final webp = img.decodeWebP(
      await ImageProcessingService.export(
        source,
        const ExportOptions(format: ExportFormat.webp, lossless: true),
      ),
    )!;
    expect(webp.getPixel(20, 20).r, image.getPixel(20, 20).r);
    final enhanced = img.decodePng(
      await ImageProcessingService.enhance(source),
    )!;
    expect(enhanced.width, 128);
    expect(enhanced.getPixel(3, 3).r, greaterThan(image.getPixel(3, 3).r));
    final context = tester.element(find.byType(HomeScreen));
    await context.read<ImageAdjustProvider>().setImage(
      source,
      name: 'native-smoke.png',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('裁剪与尺寸').first);
    await tester.pumpAndSettle();
    // Compact Duo panes expose the same action as an icon with a tooltip.
    Finder exportAction() => find.text('导出图片').evaluate().isNotEmpty
        ? find.text('导出图片')
        : find.byTooltip('导出图片');
    expect(exportAction(), findsOneWidget);
    final adjust = tester
        .element(find.byType(ImageAdjustScreen))
        .read<ImageAdjustProvider>();
    adjust.setAspectRatio(AspectRatioPreset.square);
    await tester.pumpAndSettle();
    final cropBounds = tester.getRect(find.byType(CropOverlay));
    final crop = adjust.cropRect;
    await tester.dragFrom(
      cropBounds.topLeft +
          Offset(
            crop.left * cropBounds.width + 4,
            crop.top * cropBounds.height + 4,
          ),
      const Offset(30, 30),
    );
    await tester.pumpAndSettle();
    expect(
      adjust.cropRect.width * 128 / (adjust.cropRect.height * 96),
      closeTo(1, .0001),
    );
    final precise = find.byType(ExpansionTile);
    await tester.ensureVisible(precise);
    await tester.tap(precise);
    await tester.pumpAndSettle();
    final resize = find.widgetWithText(TextButton, '尺寸');
    await tester.ensureVisible(resize);
    await tester.tap(resize);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('output-width')), findsOneWidget);
    await tester.tap(exportAction());
    await tester.pumpAndSettle();
    expect(find.text('保存到文件'), findsOneWidget);
    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();
    expect(exportAction(), findsOneWidget);
    // Geometry is supplied by the actual iOS Flutter view, not a device fixture.
    final geometry = FoldableEnvironment.of(
      tester.element(find.byType(ImageAdjustScreen)),
    );
    if (Platform.isIOS) {
      expect(geometry.windowSize.width, greaterThan(0));
      expect(geometry.windowSize.height, greaterThan(0));
      if (const bool.fromEnvironment('REQUIRE_DUO_REGIONS')) {
        expect(geometry.regionsSupported, isTrue);
      }
      debugPrint(
        'NATIVE_GEOMETRY size=${geometry.windowSize} regions=${geometry.regionsSupported} divisions=${geometry.divisions} safe=${geometry.safeInsets}',
      );
    }
  });
}
