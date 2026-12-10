import 'package:collection/collection.dart' show mergeSort;
import 'package:intl/intl.dart';
import 'package:icourier/domain/package_stage.dart';

class ConsultaHistoricaRequest {
  ConsultaHistoricaRequest(
      {required this.empresaId,
      required this.sessionId,
      required this.desde,
      required this.hasta});
  String empresaId;
  String sessionId;
  String desde;
  String hasta;

  Map<String, dynamic> toJson() => {
        "empresaId": empresaId,
        "sessionId": sessionId,
        "desde": desde,
        "hasta": hasta
      };
}

class RecepcionRequest {
  RecepcionRequest({required this.empresaId, required this.sessionId});
  String empresaId;
  String sessionId;

  Map<String, dynamic> toJson() =>
      {"empresaId": empresaId, "sessionId": sessionId};
}

class Recepcion {
  late String recepcionID;
  late String fecha;
  late String producto;
  late String suplidor;
  late int cantidadPaquetes;
  late String contenido;
  late String enviadoPor;
  late String totalPeso;
  late String totalVolumen;
  late String totalNeto;
  late String estatus;
  late bool retenido;
  late bool disponible;
  late List<Paquetes> paquetes;
  late String fotoPaqueteSmallUrl;
  late String fotoPaqueteUrl;
  late String fotoFacturaUrl;
  late String fechaHora;
  late int progreso;
  late String numeroRastreo;
  final bool _repairTainoPackages;
  bool selected = false;

  /// The guide timeline uses the first package for Taíno API responses.
  Iterable<Historia> get timelineEvents {
    final timelinePackages = _repairTainoPackages ? paquetes.take(1) : paquetes;
    return timelinePackages.expand((package) => package.historia);
  }

  /// Available packages are no longer held, even if the API retains the flag.
  bool get estaRetenido => retenido && !disponible;

  /// Whether pickup has already been notified for this reception.
  bool get retiroNotificado =>
      estatus.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ') ==
      'RETIRO NOTIFICADO';

  int progresoActual() {
    return PackageStatusMapper.map(
      status: estatus,
      isAvailable: disponible,
      progress: progreso,
    ).step;
  }

  double montoTotal() => double.tryParse(totalNeto.replaceAll(',', '')) ?? 0.00;

  DateTime fechaRecibido() =>
      DateTime.tryParse(fecha.replaceAll(".", "-").replaceAll("/", "-")) ??
      DateTime(2000, 1, 1);

  Recepcion(
      {required this.recepcionID,
      required this.fecha,
      required this.producto,
      required this.suplidor,
      required this.cantidadPaquetes,
      required this.contenido,
      required this.enviadoPor,
      required this.totalPeso,
      required this.totalVolumen,
      required this.totalNeto,
      required this.estatus,
      required this.retenido,
      required this.disponible,
      required this.paquetes,
      required this.fotoPaqueteSmallUrl,
      required this.fotoPaqueteUrl,
      required this.fotoFacturaUrl,
      required this.fechaHora,
      required this.progreso,
      required this.numeroRastreo})
      : _repairTainoPackages = false;

  Recepcion.fromJson(
    Map<String, dynamic> json, {
    bool repairTainoPackages = false,
  }) : _repairTainoPackages = repairTainoPackages {
    recepcionID = json['recepcionID'] ?? "";
    fecha = json['fecha'] ?? "";
    producto = json['producto'] ?? "";
    suplidor = json['suplidor'] ?? "";
    cantidadPaquetes = json['cantidadPaquetes'] ?? 0;
    contenido = json['contenido'] ?? "";
    enviadoPor = json['enviadoPor'] ?? "";
    totalPeso = json['totalPeso'] ?? "";
    totalVolumen = json['totalVolumen'] ?? "";
    totalNeto = json['totalNeto'] ?? "";
    estatus = json['estatus'] ?? "";
    retenido = json['retenido'] ?? false;
    disponible = json['disponible'] ?? false;
    if (repairTainoPackages) {
      final rows = json['paquetes'] as List<dynamic>? ?? const [];
      paquetes = _mergeTainoPackages(rows.cast<Map<String, dynamic>>());
      cantidadPaquetes = paquetes.length;
    } else if (json['paquetes'] != null) {
      paquetes = <Paquetes>[];
      json['paquetes'].forEach((v) {
        paquetes.add(Paquetes.fromJson(v));
      });
    }
    fotoPaqueteSmallUrl = json['fotoPaqueteSmallUrl'] ?? "";
    fotoPaqueteUrl = json['fotoPaqueteUrl'] ?? "";
    fotoFacturaUrl = json['fotoFacturaUrl'] ?? "";
    fechaHora = json['fechaHora'] ?? "";
    progreso = json['progreso'] ?? 0;
    numeroRastreo = json['numeroRastreo'] ?? "";
  }

  static List<Paquetes> _mergeTainoPackages(
    Iterable<Map<String, dynamic>> rows,
  ) {
    final packages = <String, Paquetes>{};
    for (final row in rows) {
      final package = Paquetes.fromJson({
        ...row,
        'historia': row['historia'] ?? const [],
      });
      final existing = packages[package.paqueteID];
      if (existing == null) {
        packages[package.paqueteID] = package;
      } else {
        existing.historia.addAll(package.historia);
      }
    }

    for (final package in packages.values) {
      final seen = <(String, String, String, String, String)>{};
      package.historia.retainWhere((event) {
        event._repairTainoDate();
        return seen.add((
          event.paqueteID,
          event.nombreEstatus,
          event.fecha,
          event.ciudad,
          event.fechaHora,
        ));
      });
      mergeSort(package.historia,
          compare: (a, b) => b.dateTime().compareTo(a.dateTime()));
    }
    return packages.values.toList();
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['recepcionID'] = recepcionID;
    data['fecha'] = fecha;
    data['producto'] = producto;
    data['suplidor'] = suplidor;
    data['cantidadPaquetes'] = cantidadPaquetes;
    data['contenido'] = contenido;
    data['enviadoPor'] = enviadoPor;
    data['totalPeso'] = totalPeso;
    data['totalVolumen'] = totalVolumen;
    data['totalNeto'] = totalNeto;
    data['estatus'] = estatus;
    data['retenido'] = retenido;
    data['disponible'] = disponible;
    if (paquetes.isNotEmpty) {
      data['paquetes'] = paquetes.map((v) => v.toJson()).toList();
    }
    data['fotoPaqueteSmallUrl'] = fotoPaqueteSmallUrl;
    data['fotoPaqueteUrl'] = fotoPaqueteUrl;
    data['fotoFacturaUrl'] = fotoFacturaUrl;
    data['fechaHora'] = fechaHora;
    data['progreso'] = progreso;
    data['numeroRastreo'] = numeroRastreo;
    return data;
  }
}

class Paquetes {
  late String paqueteID;
  late String recepcionID;
  late String suplidor;
  late String libras;
  late String mercancia;
  late String rastreo;
  late String status;
  late String urlTracking;
  late List<Historia> historia;

  Paquetes(
      {required this.paqueteID,
      required this.recepcionID,
      required this.suplidor,
      required this.libras,
      required this.mercancia,
      required this.rastreo,
      required this.status,
      required this.urlTracking,
      required this.historia});

  Paquetes.fromJson(Map<String, dynamic> json) {
    paqueteID = json['paqueteID'] ?? "";
    recepcionID = json['recepcionID'] ?? "";
    suplidor = json['suplidor'] ?? "";
    libras = json['libras'] ?? "";
    mercancia = json['mercancia'] ?? "";
    rastreo = json['rastreo'] ?? "";
    status = json['status'] ?? "";
    urlTracking = json['urlTracking'] ?? "";
    if (json['historia'] != null) {
      historia = <Historia>[];
      json['historia'].forEach((v) {
        historia.add(Historia.fromJson(v));
      });
    }
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['paqueteID'] = paqueteID;
    data['recepcionID'] = recepcionID;
    data['suplidor'] = suplidor;
    data['libras'] = libras;
    data['mercancia'] = mercancia;
    data['rastreo'] = rastreo;
    data['status'] = status;
    data['urlTracking'] = urlTracking;
    if (historia.isNotEmpty) {
      data['historia'] = historia.map((v) => v.toJson()).toList();
    }
    return data;
  }
}

class Historia {
  static final _calendarDate = DateFormat('yyyy-MM-dd', 'en_US');
  static final _isoTimestamp = RegExp(
    r'^(\d{4}-\d{2}-\d{2})(?:[T ](?:[01]\d|2[0-3]):[0-5]\d'
    r'(?::[0-5]\d(?:[.,]\d+)?)?(?: ?(?:[zZ]|[+-](?:[01]\d|2[0-3])(?::?[0-5]\d)?))?)?$',
  );

  late String paqueteID;
  late String nombreEstatus;
  late String fecha;
  late String ciudad;
  late String fechaHora;
  DateTime? _tainoDateTime;

  String soloFecha() =>
      fecha.split("|").first.trimLeft().trimRight().replaceAll(".", "-");
  String soloHora() => fecha.split("|").last.trimLeft().trimRight();

  DateTime dateTime() {
    if (_tainoDateTime case final timestamp?) {
      return timestamp;
    }
    var horaPart = soloHora().replaceAll(" AM", "").replaceAll(" PM", "");
    if (horaPart.length == 5) {
      horaPart = '$horaPart:00';
    }
    // 2022-12-16T18:59:51.58
    var theDateTime = fechaHora.contains("T")
        ? DateFormat("yyyy-MM-ddTHH:mm:ss").parse(fechaHora)
        : DateFormat("yyyy-MM-dd HH:mm:ss").parse('${soloFecha()} $horaPart');
    if (!fechaHora.contains("T")) {
      if (soloHora().contains("PM") && theDateTime.hour != 12) {
        theDateTime = theDateTime.add(const Duration(hours: 12));
      }
      if (soloHora().contains("AM") && theDateTime.hour == 12) {
        theDateTime = theDateTime.subtract(const Duration(hours: 12));
      }
    }
    return theDateTime;
  }

  void _repairTainoDate() {
    final source = fechaHora.trim();
    final date = _isoTimestamp.firstMatch(source)?.group(1);
    // Dart's ISO parser accepts out-of-range dates by rolling them forward.
    if (date != null && _calendarDate.tryParseStrict(date, true) != null) {
      final timestamp = DateTime.tryParse(source);
      if (timestamp != null) {
        fecha = date.replaceAll('-', '.');
        _tainoDateTime = timestamp;
        return;
      }
    }
    _tainoDateTime =
        _calendarDate.tryParseStrict(soloFecha()) ?? DateTime.utc(0);
  }

  Historia(
      {required this.paqueteID,
      required this.nombreEstatus,
      required this.fecha,
      required this.ciudad,
      required this.fechaHora});

  Historia.fromJson(Map<String, dynamic> json) {
    paqueteID = json['paqueteID'] ?? "";
    nombreEstatus = json['nombreEstatus'] ?? "";
    fecha = json['fecha'] ?? "";
    ciudad = json['ciudad'] ?? "";
    fechaHora = json['fechaHora'] ?? "";
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['paqueteID'] = paqueteID;
    data['nombreEstatus'] = nombreEstatus;
    data['fecha'] = fecha;
    data['ciudad'] = ciudad;
    data['fechaHora'] = fechaHora;
    return data;
  }
}
