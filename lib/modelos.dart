enum NivelAlerta { verde, amarillo, naranja, rojo }

class ConfiguracionVialidad {
  final int horaInicio; // Hora del día en curso (tarde-noche), ej: 22
  final int horaFin; // Hora del día siguiente (mañana), ej: 9
  final double umbralVerdeAmarillo; // > este valor = Verde (ej: 2.0)
  final double umbralAmarilloNaranja; // > este valor = Amarillo (ej: 0.0)
  final double umbralNaranjaRojo; // >= este valor = Naranja; < este valor = Rojo (ej: -5.0)

  const ConfiguracionVialidad({
    this.horaInicio = 22,
    this.horaFin = 9,
    this.umbralVerdeAmarillo = 2.0,
    this.umbralAmarilloNaranja = 0.0,
    this.umbralNaranjaRojo = -5.0,
  });

  Map<String, dynamic> toJson() => {
        'horaInicio': horaInicio,
        'horaFin': horaFin,
        'umbralVerdeAmarillo': umbralVerdeAmarillo,
        'umbralAmarilloNaranja': umbralAmarilloNaranja,
        'umbralNaranjaRojo': umbralNaranjaRojo,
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

class PrediccionPunto {
  final PuntoRuta punto;
  final double tempMinMadrugada;
  final String horaFechaMin;
  final double tempMaxJornada;
  final String horaFechaMax;
  final String descripcionMeteoro;
  final double rachaVientoMin;
  final double lluviaHoraMinMm;
  final double nieveHoraMinCm;
  final NivelAlerta nivelAlerta;

  // Escaneo de fenómenos críticos en toda la franja horaria
  final String? rangoNieve;
  final double nieveTotalFranjaCm;
  final String? rangoLluviaEngelante;
  final String? rangoCencellada;

  PrediccionPunto({
    required this.punto,
    required this.tempMinMadrugada,
    required this.horaFechaMin,
    required this.tempMaxJornada,
    required this.horaFechaMax,
    required this.descripcionMeteoro,
    required this.rachaVientoMin,
    required this.lluviaHoraMinMm,
    required this.nieveHoraMinCm,
    required this.nivelAlerta,
    this.rangoNieve,
    this.nieveTotalFranjaCm = 0.0,
    this.rangoLluviaEngelante,
    this.rangoCencellada,
  });

  bool get tieneFenomenosCriticos =>
      rangoNieve != null ||
      rangoLluviaEngelante != null ||
      rangoCencellada != null;

  Map<String, dynamic> toJson() => {
        'punto': punto.toJson(),
        'tempMinMadrugada': tempMinMadrugada,
        'horaFechaMin': horaFechaMin,
        'tempMaxJornada': tempMaxJornada,
        'horaFechaMax': horaFechaMax,
        'descripcionMeteoro': descripcionMeteoro,
        'rachaVientoMin': rachaVientoMin,
        'lluviaHoraMinMm': lluviaHoraMinMm,
        'nieveHoraMinCm': nieveHoraMinCm,
        'nivelAlerta': nivelAlerta.index,
        'rangoNieve': rangoNieve,
        'nieveTotalFranjaCm': nieveTotalFranjaCm,
        'rangoLluviaEngelante': rangoLluviaEngelante,
        'rangoCencellada': rangoCencellada,
      };

  factory PrediccionPunto.fromJson(Map<String, dynamic> json) {
    final idxAlerta = (json['nivelAlerta'] as num?)?.toInt() ?? 0;
    final alertaSegura = (idxAlerta >= 0 && idxAlerta < NivelAlerta.values.length)
        ? NivelAlerta.values[idxAlerta]
        : NivelAlerta.verde;

    return PrediccionPunto(
      punto: PuntoRuta.fromJson(json['punto'] as Map<String, dynamic>),
      tempMinMadrugada: (json['tempMinMadrugada'] as num).toDouble(),
      horaFechaMin: (json['horaFechaMin'] ?? '').toString(),
      tempMaxJornada: (json['tempMaxJornada'] as num).toDouble(),
      horaFechaMax: (json['horaFechaMax'] ?? '').toString(),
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
    );
  }
}