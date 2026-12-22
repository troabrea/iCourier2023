import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icourier/design_system/brand_foundations.dart';
import 'package:icourier/design_system/core_components.dart';
import 'package:icourier/design_system/home_actions.dart';

import '../helpers/brand_test_app.dart';

/// The packages card grows with every state that holds a package. These cover
/// what the actions under it do with the space it leaves.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    initializeTestTranslations();
    await loadBrandFonts();
  });

  var opened = '';

  QuickAction action(String label, String tile, {bool enabled = true}) =>
      QuickAction(
        label: label,
        shortLabel: tile,
        icon: BrandIcons.track,
        enabled: enabled,
        onTap: () => opened = label,
      );

  List<QuickAction> three() => [
        action('Ver Pre-Alertas', 'Pre-Alertas'),
        action('Rastrear Paquete', 'Rastrear'),
        action('Consulta Histórica', 'Historial'),
      ];

  List<QuickAction> four() =>
      [...three(), action('Estado de Cuenta', 'Estado de Cuenta')];

  Future<void> pump(
    WidgetTester tester, {
    required double room,
    List<QuickAction>? actions,
    double width = 344,
    double textScale = 1,
    bool leadEnabled = true,
  }) async {
    opened = '';
    await tester.pumpWidget(
      brandTestApp(
        config: loadTestBrand('taino'),
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: width,
              child: HomeActions(
                room: room,
                lead: action(
                  'Crear Pre-Alerta',
                  'Crear Pre-Alerta',
                  enabled: leadEnabled,
                ),
                leadHint: 'Avísanos qué viene en camino',
                actions: actions ?? three(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  double heightOf(WidgetTester tester) =>
      tester.getSize(find.byType(HomeActions)).height;

  testWidgets('con espacio muestra la principal y todas las demás',
      (tester) async {
    await pump(tester, room: 400);

    for (final label in [
      'Crear Pre-Alerta',
      'Avísanos qué viene en camino',
      'Pre-Alertas',
      'Rastrear',
      'Historial',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Más acciones'), findsNothing);

    await tester.tap(find.text('Rastrear'));
    expect(opened, 'Rastrear Paquete');
  });

  testWidgets('se pliega justo cuando los botones dejan de caber',
      (tester) async {
    await pump(tester, room: 400);
    final needed = heightOf(tester);

    await pump(tester, room: needed + 1);
    expect(find.text('Rastrear'), findsOneWidget);

    await pump(tester, room: needed - 1);
    expect(find.text('Rastrear'), findsNothing);
    expect(find.text('Crear Pre-Alerta'), findsOneWidget);
    expect(find.text('Más acciones'), findsOneWidget);
    expect(heightOf(tester), lessThan(60));
  });

  testWidgets('plegada, la hoja abre las demás y se cierra al elegir',
      (tester) async {
    await pump(tester, room: 0);

    await tester.tap(find.text('Más acciones'));
    await tester.pumpAndSettle();
    expect(find.text('Consulta Histórica'), findsOneWidget);
    // La principal ya está a la vista: no se repite dentro.
    expect(find.text('Crear Pre-Alerta'), findsOneWidget);

    await tester.tap(find.text('Rastrear Paquete'));
    await tester.pumpAndSettle();
    expect(opened, 'Rastrear Paquete');
    expect(find.text('Rastrear Paquete'), findsNothing);
  });

  testWidgets('cuatro acciones comparten una fila en un teléfono normal',
      (tester) async {
    await pump(tester, room: 400, actions: four());

    final tops = [
      for (final label in ['Pre-Alertas', 'Historial', 'Estado de Cuenta'])
        tester
            .getTopLeft(
              find.ancestor(
                of: find.text(label),
                matching: find.byType(BrandCard),
              ),
            )
            .dy,
    ];
    expect(tops.toSet(), hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('con letra grande las cuatro pasan a dos por fila',
      (tester) async {
    await pump(tester, room: 600, actions: four(), textScale: 1.5);

    expect(
      tester.getTopLeft(find.text('Historial')).dy,
      greaterThan(tester.getBottomLeft(find.text('Pre-Alertas')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('la altura que calcula es la que ocupa', (tester) async {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final actions in [three(), four()]) {
        await pump(tester, room: 900, actions: actions, textScale: scale);
        final needed = heightOf(tester);
        await pump(
          tester,
          room: needed + 3,
          actions: actions,
          textScale: scale,
        );
        expect(find.text('Más acciones'), findsNothing, reason: '$scale');
        await pump(
          tester,
          room: needed - 3,
          actions: actions,
          textScale: scale,
        );
        expect(find.text('Más acciones'), findsOneWidget, reason: '$scale');
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('lo deshabilitado no aparece ni ocupa lugar', (tester) async {
    await pump(
      tester,
      room: 400,
      leadEnabled: false,
      actions: [
        action('Ver Pre-Alertas', 'Pre-Alertas', enabled: false),
        action('Rastrear Paquete', 'Rastrear'),
      ],
    );

    expect(find.text('Crear Pre-Alerta'), findsNothing);
    expect(find.text('Pre-Alertas'), findsNothing);
    expect(find.text('Rastrear'), findsOneWidget);
  });
}
