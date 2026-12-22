import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icourier/design_system/core_components.dart';

import '../helpers/brand_test_app.dart';

/// The system draws the clock over the brand header; these cover that it can
/// be read on a dark brand and on a pale one.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    initializeTestTranslations();
    await loadBrandFonts();
  });

  for (final (brand, icons) in [
    ('bmcargo', Brightness.light),
    ('fixocargo', Brightness.light),
    ('domex', Brightness.dark),
    ('cainca', Brightness.dark),
  ]) {
    testWidgets('$brand: iconos de la hora legibles sobre su encabezado',
        (tester) async {
      await tester.pumpWidget(
        brandTestApp(
          config: loadTestBrand(brand),
          child: const Align(
            alignment: Alignment.topCenter,
            child: ScreenHeader.tab(title: 'Calculadora'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.descendant(
          of: find.byType(ScreenHeader),
          matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
        ),
      );
      expect(region.value.statusBarIconBrightness, icons);
      expect(region.value.statusBarBrightness, isNot(icons));
    });
  }
}
