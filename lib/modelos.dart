enum NivelAlerta { verde, amarillo, naranja, rojo }

class ConfiguracionVialidad {
  final int horaInicio; // Hora del día en curso (tarde-noche), ej: 22
  final int horaFin; // Hora del día siguiente (mañana), ej: 9
  final double umbralVerdeAmarillo; // > este valor = Verde (ej: 2.0)
  final double umbralAmarilloNaranja; // > este valor = Amarillo (ej: 0.0)
  final double umbralNaranjaRojo; // >= este valor = Naranja; < este valor = Rojo (ej: -5.0)

  // Parámetros de helada, escarcha y calzada mojada (v4.0)
  final int umbralHrHumeda; // >= este valor = Helada húmeda / escarcha (ej: 85%)
  final double tempSupEscarcha; // Tsup para riesgo de escarcha (ej: 2.0 °C)
  final double tempInfHeladaSeca; // Tinf para helada seca (ej: 0.0 °C)
  final double margenPuntoRocio; // Taire - Trocío <= este valor = crítico (ej: 1.0 °C)
  final double lluviaPreviaMm; // >= este valor antes de la alerta = calzada mojada (ej: 0.5 mm)

  const ConfiguracionVialidad({
    this.horaInicio = 22,
    this.horaFin = 9,
    this.umbralVerdeAmarillo = 2.0,
    this.umbralAmarilloNaranja = 0.0,
    this.umbralNaranjaRojo = -5.0,
    this.umbralHrHumeda = 85,
    this.tempSupEscarcha = 2.0,
    this.tempInfHeladaSeca = 0.0,
    this.margenPuntoRocio = 1.0,
    this.lluviaPreviaMm = 0.5,
  });

  Map<String, dynamic> toJson() => {
        'horaInicio': horaInicio,
        'horaFin': horaFin,
        'umbralVerdeAmarillo': umbralVerdeAmarillo,
        'umbralAmarilloNaranja': umbralAmarilloNaranja,
        'umbralNaranjaRojo': umbralNaranjaRojo,
        'umbralHrHumeda': umbralHrHumeda,
        'tempSupEscarcha': tempSupEscarcha,
        'tempInfHeladaSeca': tempInfHeladaSeca,
        'margenPuntoRocio': margenPuntoRocio,
        'lluviaPreviaMm': lluviaPreviaMm,
      };

  factory ConfiguracionVialidad.fromJson(Map<String, dynamic> json) {
    return ConfiguracionVialidad(
      horaInicio: (json['horaInicio'] as num?)?.toInt() ?? 22,
      horaFin: (json['horaFin'] as num?)?.toInt() ?? 9,
      umbralVerdeAmarillo:
          (json['umbralVerdeAmarillo'] as num?)?.toDouble() ?? 2.0,
      umbralAmarilloNaranja:
          (json['umbralAmarilloNaranja'] as num?)?.toDouble() ?? 0.0,
      umbralNaranjaRojo:
          (json['umbralNaranjaRojo'] as num?)?.toDouble() ?? -5.0,
      umbralHrHumeda: (json['umbralHrHumeda'] as num?)?.toInt() ?? 85,
      tempSupEscarcha: (json['tempSupEscarcha'] as num?)?.toDouble() ?? 2.0,
      tempInfHeladaSeca:
          (json['tempInfHeladaSeca'] as num?)?.toDouble() ?? 0.0,
      margenPuntoRocio:
          (json['margenPuntoRocio'] as num?)?.toDouble() ?? 1.0,
      lluviaPreviaMm: (json['lluviaPreviaMm'] as num?)?.toDouble() ?? 0.5,
    );
  }
}

class PuntoRuta {
  final String nombre;
  final double latitud;
  final double longitud;

  PuntoRuta({
    required this.nombre,
    required this.latitud,
    required this.longitud,
  });

  Map<String, dynamic> toJson() => {
        'nombre': nombre,
        'latitud': latitud,
        'longitud': longitud,
      };

  factory PuntoRuta.fromJson(Map<String, dynamic> json) => PuntoRuta(
        nombre: (json['nombre'] ?? '').toString(),
        latitud: (json['latitud'] as num).toDouble(),
        longitud: (json['longitud'] as num).toDouble(),
      );
}

class Itinerario {
  final String id;
  final String nombre;
  final List<PuntoRuta> puntos;

  Itinerario({
    required this.id,
    required this.nombre,
    required this.puntos,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'puntos': puntos.map((p) => p.toJson()).toList(),
      };

  factory Itinerario.fromJson(Map<String, dynamic> json) {
    final listaRaw = json['puntos'] as List<dynamic>? ?? [];
    return Itinerario(
      id: (json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString())
          .toString(),
      nombre: (json['nombre'] ?? 'Itinerario sin nombre').toString(),
      puntos: listaRaw
          .map((e) => PuntoRuta.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  String toCsv() {
    final sb = StringBuffer();
    sb.writeln('Nombre;Latitud;Longitud');
    for (final p in puntos) {
      final nombreSeguro = p.nombre.replaceAll(';', ',').trim();
      sb.writeln('$nombreSeguro;${p.latitud};${p.longitud}');
    }
    return sb.toString();
  }

  static List<PuntoRuta> parsearPuntosDesdeTexto(String contenido) {
    final List<PuntoRuta> resultado = [];
    final lineas = contenido.split(RegExp(r'\r?\n'));

    for (final lineaRaw in lineas) {
      final linea = lineaRaw.trim();
      if (linea.isEmpty) continue;

      List<String> partes;
      if (linea.contains(';')) {
        partes = linea.split(';');
      } else if (linea.contains('\t')) {
        partes = linea.split('\t');
      } else {
        partes = linea.split(',');
      }

      if (partes.length < 3) continue;

      final nombre = partes[0].trim();
      final latStr = partes[1].trim().replaceAll(',', '.');
      final lonStr = partes[2].trim().replaceAll(',', '.');

      final lat = double.tryParse(latStr);
      final lon = double.tryParse(lonStr);

      if (nombre.isNotEmpty && lat != null && lon != null) {
        resultado.add(
          PuntoRuta(nombre: nombre, latitud: lat, longitud: lon),
        );
      }
    }
    return resultado;
  }
}

class ResultadoBusquedaLugar {
  final String nombre;
  final String region;
  final double latitud;
  final double longitud;

  ResultadoBusquedaLugar({
    required this.nombre,
    required this.region,
    required this.latitud,
    required this.longitud,
  });
}

class DatoHorarioGrafica {
  final int hora; // 0..23
  final double tempAire;
  final int humedadRelativa;
  final double lluviaMm;
  final double nieveCm;
  final bool rocioCritico;

  DatoHorarioGrafica({
    required this.hora,
    required this.tempAire,
    required this.humedadRelativa,
    required this.lluviaMm,
    required this.nieveCm,
    required this.rocioCritico,
  });

  Map<String, dynamic> toJson() => {
        'hora': hora,
        'tempAire': tempAire,
        'humedadRelativa': humedadRelativa,
        'lluviaMm': lluviaMm,
        'nieveCm': nieveCm,
        'rocioCritico': rocioCritico,
      };

  factory DatoHorarioGrafica.fromJson(Map<String, dynamic> json) =>
      DatoHorarioGrafica(
        hora: (json['hora'] as num?)?.toInt() ?? 0,
        tempAire: (json['tempAire'] as num?)?.toDouble() ?? 0.0,
        humedadRelativa: (json['humedadRelativa'] as num?)?.toInt() ?? 0,
        lluviaMm: (json['lluviaMm'] as num?)?.toDouble() ?? 0.0,
        nieveCm: (json['nieveCm'] as num?)?.toDouble() ?? 0.0,
        rocioCritico: (json['rocioCritico'] as bool?) ?? false,
      );
}

class PrediccionPunto {
  final PuntoRuta punto;
  final double tempMinMadrugada;
  final String horaFechaMin;
  final int humedadRelativaMin;
  final double puntoRocioMin;
  final String descripcionMeteoro;
  final double rachaVientoMin;
  final double lluviaHoraMinMm;
  final double nieveHoraMinCm;
  final NivelAlerta nivelAlerta;

  // Escaneo de fenómenos críticos y riesgos en toda la franja horaria
  final String? rangoNieve;
  final double nieveTotalFranjaCm;
  final String? rangoLluviaEngelante;
  final String? rangoCencellada;
  final String? rangoHeladaHumeda;
  final int? hrMaxHeladaHumeda;
  final String? rangoHeladaSeca;
  final String? rangoEscarcha;
  final double lluviaPreviaAcumuladaMm;
  final String? inicioRiesgoTexto;

  // Serie horaria para la minigráfica
  final List<DatoHorarioGrafica> datosHorarios;

  PrediccionPunto({
    required this.punto,
    required this.tempMinMadrugada,
    required this.horaFechaMin,
    required this.humedadRelativaMin,
    required this.puntoRocioMin,
    required this.descripcionMeteoro,
    required this.rachaVientoMin,
    required this.lluviaHoraMinMm,
    required this.nieveHoraMinCm,
    required this.nivelAlerta,
    this.rangoNieve,
    this.nieveTotalFranjaCm = 0.0,
    this.rangoLluviaEngelante,
    this.rangoCencellada,
    this.rangoHeladaHumeda,
    this.hrMaxHeladaHumeda,
    this.rangoHeladaSeca,
    this.rangoEscarcha,
    this.lluviaPreviaAcumuladaMm = 0.0,
    this.inicioRiesgoTexto,
    this.datosHorarios = const [],
  });

  bool get tieneFenomenosCriticos =>
      rangoNieve != null ||
      rangoLluviaEngelante != null ||
      rangoCencellada != null;

  bool get tieneAlgunRiesgo =>
      tieneFenomenosCriticos ||
      rangoHeladaHumeda != null ||
      rangoHeladaSeca != null ||
      rangoEscarcha != null;

  Map<String, dynamic> toJson() => {
        'punto': punto.toJson(),
        'tempMinMadrugada': tempMinMadrugada,
        'horaFechaMin': horaFechaMin,
        'humedadRelativaMin': humedadRelativaMin,
        'puntoRocioMin': puntoRocioMin,
        'descripcionMeteoro': descripcionMeteoro,
        'rachaVientoMin': rachaVientoMin,
        'lluviaHoraMinMm': lluviaHoraMinMm,
        'nieveHoraMinCm': nieveHoraMinCm,
        'nivelAlerta': nivelAlerta.index,
        'rangoNieve': rangoNieve,
        'nieveTotalFranjaCm': nieveTotalFranjaCm,
        'rangoLluviaEngelante': rangoLluviaEngelante,
        'rangoCencellada': rangoCencellada,
        'rangoHeladaHumeda': rangoHeladaHumeda,
        'hrMaxHeladaHumeda': hrMaxHeladaHumeda,
        'rangoHeladaSeca': rangoHeladaSeca,
        'rangoEscarcha': rangoEscarcha,
        'lluviaPreviaAcumuladaMm': lluviaPreviaAcumuladaMm,
        'inicioRiesgoTexto': inicioRiesgoTexto,
        'datosHorarios': datosHorarios.map((d) => d.toJson()).toList(),
      };

  factory PrediccionPunto.fromJson(Map<String, dynamic> json) {
    final idxAlerta = (json['nivelAlerta'] as num?)?.toInt() ?? 0;
    final alertaSegura =
        (idxAlerta >= 0 && idxAlerta < NivelAlerta.values.length)
            ? NivelAlerta.values[idxAlerta]
            : NivelAlerta.verde;

    final rawHorarios = json['datosHorarios'] as List<dynamic>? ?? [];

    return PrediccionPunto(
      punto: PuntoRuta.fromJson(json['punto'] as Map<String, dynamic>),
      tempMinMadrugada: (json['tempMinMadrugada'] as num).toDouble(),
      horaFechaMin: (json['horaFechaMin'] ?? '').toString(),
      humedadRelativaMin: (json['humedadRelativaMin'] as num?)?.toInt() ?? 0,
      puntoRocioMin: (json['puntoRocioMin'] as num?)?.toDouble() ?? 0.0,
      descripcionMeteoro: (json['descripcionMeteoro'] ?? '').toString(),
      rachaVientoMin: (json['rachaVientoMin'] as num).toDouble(),
      lluviaHoraMinMm: (json['lluviaHoraMinMm'] as num).toDouble(),
      nieveHoraMinCm: (json['nieveHoraMinCm'] as num).toDouble(),
      nivelAlerta: alertaSegura,
      rangoNieve: json['rangoNieve'] as String?,
      nieveTotalFranjaCm:
          (json['nieveTotalFranjaCm'] as num?)?.toDouble() ?? 0.0,
      rangoLluviaEngelante: json['rangoLluviaEngelante'] as String?,
      rangoCencellada: json['rangoCencellada'] as String?,
      rangoHeladaHumeda: json['rangoHeladaHumeda'] as String?,
      hrMaxHeladaHumeda: (json['hrMaxHeladaHumeda'] as num?)?.toInt(),
      rangoHeladaSeca: json['rangoHeladaSeca'] as String?,
      rangoEscarcha: json['rangoEscarcha'] as String?,
      lluviaPreviaAcumuladaMm:
          (json['lluviaPreviaAcumuladaMm'] as num?)?.toDouble() ?? 0.0,
      inicioRiesgoTexto: json['inicioRiesgoTexto'] as String?,
      datosHorarios: rawHorarios
          .map((e) => DatoHorarioGrafica.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}