import 'package:event/event.dart' as event;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:icourier/apps/appinfo.dart';
import 'package:icourier/apps/bmcargo/appinfo_bmcargo.dart';
import 'package:icourier/calculadora/calculadora.dart';
import 'package:icourier/design_system/calculator_components.dart';
import 'package:icourier/design_system/brand_foundations.dart';
import 'package:icourier/services/app_events.dart';
import 'package:icourier/services/courier_service.dart';
import 'package:icourier/services/model/calculadora_model.dart';
import 'package:icourier/services/model/empresa.dart';
import 'package:icourier/services/model/login_model.dart';
import 'package:icourier/services/model/producto.dart';
import 'package:icourier/theme/brand_config.dart';

import '../helpers/brand_test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    initializeTestTranslations();
    await loadBrandFonts();
  });

  setUp(() async {
    await GetIt.I.reset();
    final config = loadTestBrand('bmcargo');
    GetIt.I.registerSingleton<AppInfo>(BmcargoAppInfo());
    GetIt.I.registerSingleton<BrandConfig>(config);
    GetIt.I.registerSingleton<event.Event<LoginChanged>>(
      event.Event<LoginChanged>(),
    );
    GetIt.I.registerSingleton<CourierService>(_CalculatorService());
  });

  tearDown(() => GetIt.I.reset());

  testWidgets('calculator guides, quotes, and invalidates stale results',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final config = GetIt.I<BrandConfig>();

    await tester.pumpWidget(
      brandTestApp(config: config, child: const CalculadoraPage()),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Calcular Envío'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CalculadoraPage),
      matchesGoldenFile('goldens/calculadora_inicial.png'),
    );

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '2,50');
    await tester.enterText(fields.at(1), '100');
    await tester.tap(find.text('Calcular Envío'));
    await tester.pumpAndSettle();

    expect(find.text('Total Estimado de Flete'), findsOneWidget);
    expect(find.text('RD\$28.00'), findsOneWidget);
    // The form folded into one line and took the keyboard's place with it.
    expect(fields, findsNothing);
    expect(
      find.text('2.5 lb · US\$100.00 · Aéreo estándar'),
      findsOneWidget,
    );
    expect(find.byType(ConceptTable), findsNothing);
    await expectLater(
      find.byType(CalculadoraPage),
      matchesGoldenFile('goldens/calculadora_resultado.png'),
    );

    await tester.tap(find.text('Ver detalle'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(ConceptTable),
        matching: find.text('RD\$28.00'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(ConceptTable),
        matching: find.text('28.00'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CalculadoraPage),
      matchesGoldenFile('goldens/calculadora_detalle.png'),
    );

    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();

    expect(find.text('Total Estimado de Flete'), findsNothing);
    expect(
      find.text('Calcular Envío'),
      findsOneWidget,
    );
    // Coming back to edit keeps what was typed.
    expect(find.text('2,50'), findsOneWidget);
    expect(find.text('100.00'), findsOneWidget);
  });

  testWidgets('con el teclado abierto el botón sigue a la vista',
      (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const CalculadoraPage(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '3');
    await tester.pumpAndSettle();

    expect(
      tester
          .getRect(find.widgetWithText(FilledButton, 'Calcular Envío'))
          .bottom,
      lessThanOrEqualTo(420),
    );
  });

  testWidgets('un peso inválido avisa dentro del formulario', (tester) async {
    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const CalculadoraPage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '0');
    await tester.tap(find.text('Calcular Envío'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Ingresa un peso de al menos'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Total Estimado de Flete'), findsNothing);
  });

  testWidgets('FOB formats on blur and selects its editable value on focus', (
    tester,
  ) async {
    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const CalculadoraPage(),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    TextEditingController fobController() =>
        tester.widget<TextField>(fields.at(1)).controller!;

    expect(fobController().text, '0.00');

    await tester.tap(fields.at(1));
    await tester.pump();

    expect(fobController().selection,
        const TextSelection(baseOffset: 0, extentOffset: 4));

    await tester.enterText(fields.at(1), '1234.5');
    await tester.tap(find.text('Calcular Envío'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();

    expect(fobController().text, '1,234.50');

    await tester.tap(fields.at(1));
    await tester.pump();

    expect(fobController().text, '1234.50');
    expect(
      fobController().selection,
      const TextSelection(baseOffset: 0, extentOffset: 7),
    );
  });

  testWidgets('calculate fills the row when product selection is unavailable', (
    tester,
  ) async {
    await GetIt.I.unregister<CourierService>();
    GetIt.I.registerSingleton<CourierService>(
      _CalculatorService(singleProduct: true),
    );

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const CalculadoraPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ProductSelector<Producto>), findsNothing);
    final form = tester.getSize(find.byType(BrandCard));
    final button = tester.getSize(
      find.widgetWithText(FilledButton, 'Calcular Envío'),
    );

    expect(button.width, closeTo(form.width - 2 * BrandSpace.md, 2));
    await expectLater(
      find.byType(CalculadoraPage),
      matchesGoldenFile('goldens/calculadora_sin_selector.png'),
    );
  });
  testWidgets('a configured product the catalogue lacks still leaves a choice',
      (tester) async {
    await GetIt.I.unregister<CourierService>();
    GetIt.I.registerSingleton<CourierService>(
      _CalculatorService(companyProduct: 'GROUND'),
    );

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      brandTestApp(
        config: GetIt.I<BrandConfig>(),
        child: const CalculadoraPage(),
      ),
    );
    await tester.pumpAndSettle();

    // The selector used to be handed a product it never listed, and the whole
    // tab came up as an error box instead of a calculator.
    expect(tester.takeException(), isNull);
    expect(find.text('Aéreo estándar'), findsOneWidget);
  });
}

class _CalculatorService extends CourierService {
  _CalculatorService({
    this.singleProduct = false,
    this.companyProduct = 'AIR',
  });

  final bool singleProduct;

  /// Product code the brand is configured to quote, which is not always one
  /// the catalogue returns.
  final String companyProduct;

  @override
  Future<Empresa> getEmpresa({
    bool ignoreCache = false,
    bool forceFirstTime = false,
    bool retryEmtpy = false,
  }) async {
    final company = Empresa.empty();
    company
      ..registroId = 'company'
      ..calculadoraProducto = companyProduct;
    return company;
  }

  @override
  Future<List<Producto>> getProductos(bool ignoreCache) async => [
        Producto(
          registroId: 'air',
          empresa: 'company',
          titulo: 'Aéreo estándar',
          codigo: 'AIR',
          orden: 1,
          deleted: false,
        ),
        if (!singleProduct)
          Producto(
            registroId: 'sea',
            empresa: 'company',
            titulo: 'Marítimo',
            codigo: 'SEA',
            orden: 2,
            deleted: false,
          ),
      ];

  @override
  Future<UserProfile> getUserProfile() async => UserProfile(
        cuenta: '',
        nombre: '',
        email: '',
        sucursal: '',
        fotoPerfilUrl: '',
        direccionBuzon: '',
        buzones: const [],
      );

  @override
  Future<List<CalculadoraResponse>> getCalculadoraResult(
    double libras,
    double valor, {
    String producto = '',
  }) async =>
      [
        CalculadoraResponse(
          companiaId: 'company',
          oficinaId: '',
          transaccionId: '',
          transaccionDetalleId: '',
          productoId: producto,
          productoNombre: 'Flete aéreo',
          almacenId: '',
          cantidad: libras,
          unidadId: 'lb',
          piezas: 1,
          precio: 12,
          bruto: 24,
          pctDesc: 0,
          descuento: 0,
          pctImp: 16,
          impuesto: 4,
          neto: 28,
          monedaId: 'DOP',
          comentario: '',
        ),
      ];
}
