import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icourier/design_system/core_components.dart';

import '../helpers/brand_test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    initializeTestTranslations();
    await loadBrandFonts(includeGoogleFamilies: true);
  });

  Future<void> pump(
    WidgetTester tester, {
    required int index,
    String brand = 'bmcargo',
    double width = 384,
    bool assistant = true,
    ValueChanged<int>? onTap,
    Axis axis = Axis.horizontal,
  }) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final config = loadTestBrand(brand);
    await tester.pumpWidget(
      brandTestApp(
        config: config,
        child: Center(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: BrandTabBar(
              modules: config.navigation.tabs,
              index: index,
              onTap: onTap ?? (_) {},
              logoMark: config.assets.logoMark,
              trailing: assistant ? const SizedBox() : null,
              trailingGap: assistant ? 4 : null,
              axis: axis,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Rect slot(WidgetTester tester, int index) =>
      tester.getRect(find.byKey(ValueKey('brand-tab-slot-$index')));

  testWidgets('ninguna pestaña muestra su nombre, pero el lector lo dice',
      (tester) async {
    for (final index in [0, 1, 2, 3, 4]) {
      await pump(tester, index: index);
      expect(
        find.descendant(
          of: find.byType(BrandTabBar),
          matching: find.byType(Text),
        ),
        findsNothing,
      );
    }
    expect(find.bySemanticsLabel('Sucursales'), findsOneWidget);
    expect(find.bySemanticsLabel('Calculadora'), findsOneWidget);
  });

  testWidgets('el bloque marca la abierta y desaparece en el centro',
      (tester) async {
    final pill = find.byKey(const ValueKey('brand-tab-pill'));
    double opacity() => tester
        .widget<AnimatedOpacity>(
          find.ancestor(of: pill, matching: find.byType(AnimatedOpacity)).first,
        )
        .opacity;
    for (final index in [0, 1, 3, 4]) {
      await pump(tester, index: index);
      expect(tester.getCenter(pill).dx,
          closeTo(slot(tester, index).center.dx, 0.5));
      expect(opacity(), 1);
    }
    await pump(tester, index: 2);
    expect(opacity(), 0);
  });

  testWidgets('en pantalla angosta todas se pueden tocar', (tester) async {
    await pump(tester, index: 1, width: 320);
    for (var i = 0; i < 5; i++) {
      expect(slot(tester, i).width, greaterThanOrEqualTo(44));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('tocar una pestaña avisa cuál fue', (tester) async {
    int? tapped;
    await pump(tester, index: 0, onTap: (index) => tapped = index);
    await tester.tap(find.byKey(const ValueKey('brand-tab-slot-3')));
    expect(tapped, 3);
  });

  testWidgets('en vertical apila las pestañas y el bloque sigue a la abierta',
      (tester) async {
    int? tapped;
    for (final index in [0, 1, 3, 4]) {
      await pump(
        tester,
        index: index,
        axis: Axis.vertical,
        onTap: (index) => tapped = index,
      );
      expect(
        tester.getCenter(find.byKey(const ValueKey('brand-tab-pill'))),
        offsetMoreOrLessEquals(slot(tester, index).center, epsilon: 0.5),
      );
    }
    for (var i = 1; i < 5; i++) {
      expect(slot(tester, i).top, slot(tester, i - 1).bottom);
      expect(slot(tester, i).height, greaterThanOrEqualTo(44));
    }
    await tester.tap(find.byKey(const ValueKey('brand-tab-slot-3')));
    expect(tapped, 3);
  });
}
