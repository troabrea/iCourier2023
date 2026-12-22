import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icourier/design_system/core_components.dart';
import 'package:icourier/navigation/status_column.dart';

import '../helpers/brand_test_app.dart';

void main() {
  bool sideDock(Size size, EdgeInsets insets) => StatusColumn.isIn(
        MediaQueryData(size: size, padding: insets, viewPadding: insets),
      );

  test('el iPhone Duo cerrado lleva la barra al lado', () {
    expect(
      sideDock(
        const Size(466, 678),
        const EdgeInsets.only(right: 84, bottom: 34),
      ),
      isTrue,
    );
  });

  test('abierto la lleva al lado solo en horizontal', () {
    expect(
      sideDock(
        const Size(951, 669),
        const EdgeInsets.only(right: 84, bottom: 34),
      ),
      isTrue,
    );
    expect(
      sideDock(
        const Size(669, 951),
        const EdgeInsets.only(top: 82, bottom: 34),
      ),
      isFalse,
    );
  });

  test('los demás teléfonos la conservan abajo', () {
    expect(
      sideDock(
        const Size(393, 852),
        const EdgeInsets.only(top: 59, bottom: 34),
      ),
      isFalse,
    );
    expect(
      sideDock(
        const Size(852, 393),
        const EdgeInsets.only(left: 84, right: 84, bottom: 21),
      ),
      isFalse,
    );
  });

  testWidgets('la pantalla deja libre la columna y no pierde lo escrito',
      (tester) async {
    Future<void> pump(Size size, EdgeInsets insets) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        brandTestApp(
          config: loadTestBrand('bmcargo'),
          child: MediaQuery(
            data: MediaQueryData(
              size: size,
              padding: insets,
              viewPadding: insets,
            ),
            child: const StatusColumn(child: Scaffold(body: TextField())),
          ),
        ),
      );
      await tester.pump();
    }

    // The test app lays its child out 390 wide.
    await pump(const Size(669, 951), const EdgeInsets.only(top: 82));
    expect(tester.getSize(find.byType(TextField)).width, 390);
    await tester.enterText(find.byType(TextField), 'BM-1');

    await pump(const Size(466, 678), const EdgeInsets.only(right: 84));
    expect(tester.getSize(find.byType(TextField)).width, 390 - 84);
    expect(find.text('BM-1'), findsOneWidget);
  });

  testWidgets('el título queda centrado cuando la hora va al lado',
      (tester) async {
    const insets = EdgeInsets.only(right: 84);
    await tester.pumpWidget(
      brandTestApp(
        config: loadTestBrand('bmcargo'),
        child: const MediaQuery(
          data: MediaQueryData(
            size: Size(466, 678),
            padding: insets,
            viewPadding: insets,
          ),
          child: StatusColumn(
            child: Scaffold(appBar: ScreenHeader.tab(title: 'Calculadora')),
          ),
        ),
      ),
    );
    expect(
      tester.getCenter(find.text('Calculadora')).dy,
      closeTo(tester.getCenter(find.byType(ScreenHeader)).dy, 0.5),
    );
  });
}
