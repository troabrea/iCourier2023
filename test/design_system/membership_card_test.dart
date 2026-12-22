import 'dart:convert';

import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icourier/design_system/membership_card.dart';

import '../helpers/brand_test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    initializeTestTranslations();
    await loadBrandFonts(includeGoogleFamilies: true);
  });

  Future<void> pump(
    WidgetTester tester, {
    String brand = 'bmcargo',
    Brightness brightness = Brightness.light,
    double width = 384,
    double textScale = 1,
    bool still = false,
    VoidCallback? onPhoto,
  }) async {
    tester.view.physicalSize = Size(width, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final config = loadTestBrand(brand);
    await tester.pumpWidget(
      brandTestApp(
        config: config,
        brightness: brightness,
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: still,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: MembershipCard(
                brandName: config.name,
                assets: config.assets,
                name: 'Ada Lovelace',
                accountCode: 'BM-000001',
                branch: 'Bella Vista',
                onPhoto: onPhoto,
              ),
            ),
          ),
        ),
      ),
    );
    if (config.assets.logoWide.isNotEmpty) {
      await tester.runAsync(
        () => precacheImage(
          AssetImage(config.assets.logoWide),
          tester.element(find.byType(MembershipCard)),
        ),
      );
    }
  }

  for (final brand in ['bmcargo', 'fixocargo', 'domex', 'cainca']) {
    for (final brightness in Brightness.values) {
      testWidgets('$brand ${brightness.name}: se ve y se puede escanear',
          (tester) async {
        await pump(tester, brand: brand, brightness: brightness);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final code = tester.widget<BarcodeWidget>(find.byType(BarcodeWidget));
        expect(utf8.decode(code.data), 'BM-000001');
        expect(code.backgroundColor!.computeLuminance(), greaterThan(0.95));
        expect(code.color.computeLuminance(), lessThan(0.08));
        await expectLater(
          find.byType(MembershipCard),
          matchesGoldenFile(
            'goldens/membership_card_${brand}_${brightness.name}.png',
          ),
        );
      });
    }
  }

  testWidgets('en pantalla angosta o con letra grande nada se corta',
      (tester) async {
    await pump(tester, width: 320);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await pump(tester, textScale: 2);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('BM-000001'), findsOneWidget);
  });

  testWidgets('se levanta una sola vez y respeta el movimiento reducido',
      (tester) async {
    double shown() => tester
        .widget<Opacity>(
          find
              .descendant(
                of: find.byType(MembershipCard),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;

    await pump(tester);
    expect(shown(), lessThan(1));
    await tester.pumpAndSettle();
    await pump(tester);
    expect(shown(), 1);

    await tester.pumpWidget(const SizedBox());
    await pump(tester, still: true);
    await tester.pump();
    expect(shown(), 1);
  });

  testWidgets('tocar la foto permite cambiarla', (tester) async {
    var taps = 0;
    await pump(tester, onPhoto: () => taps++);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.photo_camera_outlined));
    expect(taps, 1);
  });
}
