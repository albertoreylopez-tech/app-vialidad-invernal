enum NivelAlerta { verde, amarillo, naranja, rojo }

class ConfiguracionVialidad {
  // 1. Horario de vigilancia
  final int horaInicio; // Recomendado: 22 (hoy)
  final int horaFin; // Recomendado: 9 (mañana)
  final int horasExtraUmbria; // Recomendado: 1 (+1 h tras amanecer en umbrías)

  // 2. Umbrales del semáforo sobre Temperatura Estimada de Firme (Tfirme)
  final double umbralVerdeAmarillo; // > este valor = Verde (Recomendado: 2.0 °C)
  final double umbralAmarilloNaranja; // > este valor = Amarillo; <= Naranja con agua (Recomendado: 0.0 °C)
  final double umbralNaranjaRojo; // >= este valor = Naranja; < Rojo con agua (Recomendado: -5.0 °C)

  // 3. Enfriamiento radiativo por tipo de sustrato y microclima
  final double caidaMaxCalzada; // Recomendado: 0.5 °C
  final double caidaMaxEstructura; // Recomendado: 2.5 °C
  final double suplementoVaguada; // Recomendado: 1.0 °C
  final double suplementoUmbria; // Recomendado: 1.0 °C
  final double topeCaidaAcumulada; // Recomendado: 3.0 °C (máximo total combinando factores)

  // 4. Atenuación atmosférica y pesos radiativos por piso nuboso
  final double vientoFrenoRadiativoKmh; // Recomendado: 16.0 km/h
  final int nubesFrenoRadiativoPct; // Umbral sobre Nubosidad Efectiva (Recomendado: 70 %)
  final int pesoNubesBajasPct; // Recomendado: 100 %
  final int pesoNubesMediasPct; // Recomendado: 55 %
  final int pesoNubesAltasPct; // Recomendado: 20 %

  // 5. Inercia térmica del pavimento (constante tau en horas) y recarga solar diurna
  final double inerciaCalzadaHoras; // Recomendado: 3.5 h
  final double inerciaEstructuraHoras; // Recomendado: 1.2 h
  final double gananciaSolarMaxC; // Sobretemperatura máx. a 1000 W/m² en calma (Recomendado: 7.0 °C; 0 en umbría)

  // 6. Condensación / Escarcha y Lluvia previa (calzada mojada)
  final double margenPuntoEscarcha; // Tfirme <= Tf + margen (Recomendado: 0.3 °C)
  final int umbralHrSaturacion; // HR de saturación práctica y referencia eje HR (Recomendado: 95 %)
  final int horasLluviaPrevia; // Ventana vespertina previa al inicio nocturno (Recomendado: 6 h)
  final double lluviaPreviaDiurnaMm; // Lluvia en ventana previa para firme mojado (Recomendado: 0.5 mm)
  final double lluviaNocturnaMm; // Lluvia ya de noche sin evaporación solar (Recomendado: 0.2 mm)

  const ConfiguracionVialidad({
    this.horaInicio = 22,
    this.horaFin = 9,
    this.horasExtraUmbria = 1,
    this.umbralVerdeAmarillo = 2.0,
    this.umbralAmarilloNaranja = 0.0,
    this.umbralNaranjaRojo = -5.0,
    this.caidaMaxCalzada = 0.5,
    this.caidaMaxEstructura = 2.5,
    this.suplementoVaguada = 1.0,
    this.suplementoUmbria = 1.0,
    this.topeCaidaAcumulada = 3.0,
    this.vientoFrenoRadiativoKmh = 16.0,
    this.nubesFrenoRadiativoPct = 70,
    this.pesoNubesBajasPct = 100,
    this.pesoNubesMediasPct = 55,
    this.pesoNubesAltasPct = 20,
    this.inerciaCalzadaHoras = 3.5,
    this.inerciaEstructuraHoras = 1.2,
    this.gananciaSolarMaxC = 7.0,
    this.margenPuntoEscarcha = 0.3,
    this.umbralHrSaturacion = 95,
    this.horasLluviaPrevia = 6,
    this.lluviaPreviaDiurnaMm = 0.5,
    this.lluviaNocturnaMm = 0.2,
  });

  Map<String, dynamic> toJson() => {
        'horaInicio': horaInicio,
        'horaFin': horaFin,
        'horasExtraUmbria': horasExtraUmbria,
        'umbralVerdeAmarillo': umbralVerdeAmarillo,
        'umbralAmarilloNaranja': umbralAmarilloNaranja,
        'umbralNaranjaRojo': umbralNaranjaRojo,
        'caidaMaxCalzada': caidaMaxCalzada,
        'caidaMaxEstructura': caidaMaxEstructura,
        'suplementoVaguada': suplementoVaguada,
        'suplementoUmbria': suplementoUmbria,
        'topeCaidaAcumulada': topeCaidaAcumulada,
        'vientoFrenoRadiativoKmh': vientoFrenoRadiativoKmh,
        'nubesFrenoRadiativoPct': nubesFrenoRadiativoPct,
        'pesoNubesBajasPct': pesoNubesBajasPct,
        'pesoNubesMediasPct': pesoNubesMediasPct,
        'pesoNubesAltasPct': pesoNubesAltasPct,
        'inerciaCalzadaHoras': inerciaCalzadaHoras,
        'inerciaEstructuraHoras': inerciaEstructuraHoras,
        'gananciaSolarMaxC': gananciaSolarMaxC,
        'margenPuntoEscarcha': margenPuntoEscarcha,
        'umbralHrSaturacion': umbralHrSaturacion,
        'horasLluviaPrevia': horasLluviaPrevia,
        'lluviaPreviaDiurnaMm': lluviaPreviaDiurnaMm,
        'lluviaNocturnaMm': lluviaNocturnaMm,
      };

  factory ConfiguracionVialidad.fromJson(Map<String, dynamic> json) {
    return ConfiguracionVialidad(
      horaInicio: (json['horaInicio'] as num?)?.toInt() ?? 22,
      horaFin: (json['horaFin'] as num?)?.toInt() ?? 9,
      horasExtraUmbria: (json['horasExtraUmbria'] as num?)?.toInt() ?? 1,
      umbralVerdeAmarillo:
          (json['umbralVerdeAmarillo'] as num?)?.toDouble() ?? 2.0,
      umbralAmarilloNaranja:
          (json['umbralAmarilloNaranja'] as num?)?.toDouble() ?? 0.0,
      umbralNaranjaRojo:
          (json['umbralNaranjaRojo'] as num?)?.toDouble() ?? -5.0,
      caidaMaxCalzada: (json['caidaMaxCalzada'] as num?)?.toDouble() ?? 0.5,
      caidaMaxEstructura:
          (json['caidaMaxEstructura'] as num?)?.toDouble() ?? 2.5,
      suplementoVaguada:
          (json['suplementoVaguada'] as num?)?.toDouble() ?? 1.0,
      suplementoUmbria: (json['suplementoUmbria'] as num?)?.toDouble() ?? 1.0,
      topeCaidaAcumulada:
          (json['topeCaidaAcumulada'] as num?)?.toDouble() ?? 3.0,
      vientoFrenoRadiativoKmh:
          (json['vientoFrenoRadiativoKmh'] as num?)?.toDouble() ?? 16.0,
      nubesFrenoRadiativoPct:
          (json['nubesFrenoRadiativoPct'] as num?)?.toInt() ?? 70,
      pesoNubesBajasPct: (json['pesoNubesBajasPct'] as num?)?.toInt() ?? 100,
      pesoNubesMediasPct: (json['pesoNubesMediasPct'] as num?)?.toInt() ?? 55,
      pesoNubesAltasPct: (json['pesoNubesAltasPct'] as num?)?.toInt() ?? 20,
      inerciaCalzadaHoras:
          (json['inerciaCalzadaHoras'] as num?)?.toDouble() ?? 3.5,
      inerciaEstructuraHoras:
          (json['inerciaEstructuraHoras'] as num?)?.toDouble() ?? 1.2,
      gananciaSolarMaxC:
          (json['gananciaSolarMaxC'] as num?)?.toDouble() ?? 7.0,
      margenPuntoEscarcha:
          (json['margenPuntoEscarcha'] as num?)?.toDouble() ?? 0.3,
      umbralHrSaturacion: (json['umbralHrSaturacion'] as num?)?.toInt() ?? 95,
      horasLluviaPrevia: (json['horasLluviaPrevia'] as num?)?.toInt() ?? 6,
      lluviaPreviaDiurnaMm: (json['lluviaPreviaDiurnaMm'] as num?)?.toDouble() ??
          (json['lluviaPreviaMm'] as num?)?.toDouble() ??
          0.5,
      lluviaNocturnaMm: (json['lluviaNocturnaMm'] as num?)?.toDouble() ?? 0.2,
    );
  }
}

class PuntoRuta {
  final String nombre;
  final double latitud;
  final double longitud;
  final bool esEstructura; // false = Calzada normal; true = Puente/Viaducto/Estructura
  final bool esVaguada; // Isla fría: vaguada / fondo de valle
  final bool esUmbria; // Isla fría: umbría

  PuntoRuta({
    required this.nombre,
    required this.latitud,
    required this.longitud,
    this.esEstructura = false,
    this.esVaguada = false,
    this.esUmbria = false,
  });

  bool get tieneEspecialExposicion => esEstructura || esVaguada || esUmbria;

  List<String> get etiquetasTerreno {
    final List<String> tags = [];
    if (esEstructura) tags.add('🌉 Estructura');
    if (esVaguada) tags.add('🏔️ Vaguada');
    if (esUmbria) tags.add('🌑 Umbría');
    return tags;
  }

  String get codigoTerrenoCsv {
    final List<String> partes = [];
    partes.add(esEstructura ? 'estructura' : 'normal');
    if (esVaguada) partes.add('vaguada');
    if (esUmbria) partes.add('umbria');
    return partes.join('+');
  }

  String get resumenTerrenoCorto {
    if (!tieneEspecialExposicion) return 'Calzada normal';
    final List<String> partes = [];
    if (esEstructura) partes.add('Estructura');
    if (esVaguada) partes.add('Vaguada');
    if (esUmbria) partes.add('Umbría');
    return partes.join(' + ');
  }

  Map<String, dynamic> toJson() => {
        'nombre': nombre,
        'latitud': latitud,
        'longitud': longitud,
        'esEstructura': esEstructura,
        'esVaguada': esVaguada,
        'esUmbria': esUmbria,
      };

  factory PuntoRuta.fromJson(Map<String, dynamic> json) => PuntoRuta(
        nombre: (json['nombre'] ?? '').toString(),
        latitud: (json['latitud'] as num).toDouble(),
        longitud: (json['longitud'] as num).toDouble(),
        esEstructura: (json['esEstructura'] as bool?) ?? false,
        esVaguada: (json['esVaguada'] as bool?) ?? false,
        esUmbria: (json['esUmbria'] as bool?) ?? false,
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
    sb.writeln('Nombre;Latitud;Longitud;TipoTerreno');
    for (final p in puntos) {
      final nombreSeguro = p.nombre.replaceAll(';', ',').trim();
      sb.writeln(
          '$nombreSeguro;${p.latitud};${p.longitud};${p.codigoTerrenoCsv}');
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
        bool esEstructura = false;
        bool esVaguada = false;
        bool esUmbria = false;

        if (partes.length >= 4) {
          final tipoRaw = partes[3].trim().toLowerCase();
          esEstructura = tipoRaw.contains('estructura') ||
              tipoRaw.contains('puente') ||
              tipoRaw.contains('viaducto');
          esVaguada = tipoRaw.contains('vaguada') || tipoRaw.contains('valle');
          esUmbria = tipoRaw.contains('umbria') || tipoRaw.contains('umbría');
        }

        resultado.add(
          PuntoRuta(
            nombre: nombre,
            latitud: lat,
            longitud: lon,
            esEstructura: esEstructura,
            esVaguada: esVaguada,
            esUmbria: esUmbria,
          ),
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
  final double tempFirme;
  final int humedadRelativa;
  final double lluviaMm;
  final double nieveCm;
  final bool riesgoHieloFirme;

  DatoHorarioGrafica({
    required this.hora,
    required this.tempAire,
    required this.tempFirme,
    required this.humedadRelativa,
    required this.lluviaMm,
    required this.nieveCm,
    required this.riesgoHieloFirme,
  });

  Map<String, dynamic> toJson() => {
        'hora': hora,
        'tempAire': tempAire,
        'tempFirme': tempFirme,
        'humedadRelativa': humedadRelativa,
        'lluviaMm': lluviaMm,
        'nieveCm': nieveCm,
        'riesgoHieloFirme': riesgoHieloFirme,
      };

  factory DatoHorarioGrafica.fromJson(Map<String, dynamic> json) {
    final tAire = (json['tempAire'] as num?)?.toDouble() ?? 0.0;
    return DatoHorarioGrafica(
      hora: (json['hora'] as num?)?.toInt() ?? 0,
      tempAire: tAire,
      tempFirme: (json['tempFirme'] as num?)?.toDouble() ?? tAire,
      humedadRelativa: (json['humedadRelativa'] as num?)?.toInt() ?? 0,
      lluviaMm: (json['lluviaMm'] as num?)?.toDouble() ?? 0.0,
      nieveCm: (json['nieveCm'] as num?)?.toDouble() ?? 0.0,
      riesgoHieloFirme: (json['riesgoHieloFirme'] as bool?) ??
          (json['rocioCritico'] as bool?) ??
          false,
    );
  }
}

class PrediccionPunto {
  final PuntoRuta punto;

  // Temperaturas mínimas previstas (aire 2m y firme estimado)
  final double tempMinMadrugada; // T_aire mínima
  final String horaFechaMin;
  final double tempFirmeMin; // T_firme mínima estimada
  final String horaFechaFirmeMin;

  // Condiciones en el momento más crítico del firme
  final int humedadRelativaMin;
  final double puntoRocioMin;
  final double puntoEscarchaMin;
  final int nubosidadBajaMin;
  final int nubosidadMediaMin;
  final int nubosidadAltaMin;
  final int nubosidadEfectivaMin;
  final double vientoMedioMin;
  final double rachaVientoMin;
  final String descripcionMeteoro;
  final double lluviaHoraMinMm;
  final double nieveHoraMinCm;

  // Estado del semáforo y clasificación operativa
  final NivelAlerta nivelAlerta;
  final String etiquetaAlerta;
  final bool esHeladaSecaPura;
  final String? recomendacionFundente;
  final String? ventanaAmpliadaTexto;

  // Escaneo de fenómenos críticos y riesgos en la ventana analizada
  final String? rangoNieve;
  final double nieveTotalFranjaCm;
  final String? rangoLluviaEngelante;
  final String? rangoCencellada;
  final String? rangoPlacaAguaPrevia;
  final String? rangoHeladaHumeda;
  final int? hrMaxHeladaHumeda;
  final String? rangoHeladaSeca;
  final String? rangoEscarcha; // Vigilancia firme húmedo entre 0 y umbral verde
  final double lluviaPreviaVespertinaMm;
  final double lluviaNocturnaAcumuladaMm;
  final String? inicioRiesgoTexto;

  // Serie horaria para la minigráfica (doble curva T_aire / T_firme)
  final List<DatoHorarioGrafica> datosHorarios;

  PrediccionPunto({
    required this.punto,
    required this.tempMinMadrugada,
    required this.horaFechaMin,
    required this.tempFirmeMin,
    required this.horaFechaFirmeMin,
    required this.humedadRelativaMin,
    required this.puntoRocioMin,
    required this.puntoEscarchaMin,
    required this.nubosidadBajaMin,
    this.nubosidadMediaMin = 0,
    this.nubosidadAltaMin = 0,
    int? nubosidadEfectivaMin,
    required this.vientoMedioMin,
    required this.rachaVientoMin,
    required this.descripcionMeteoro,
    required this.lluviaHoraMinMm,
    required this.nieveHoraMinCm,
    required this.nivelAlerta,
    required this.etiquetaAlerta,
    this.esHeladaSecaPura = false,
    this.recomendacionFundente,
    this.ventanaAmpliadaTexto,
    this.rangoNieve,
    this.nieveTotalFranjaCm = 0.0,
    this.rangoLluviaEngelante,
    this.rangoCencellada,
    this.rangoPlacaAguaPrevia,
    this.rangoHeladaHumeda,
    this.hrMaxHeladaHumeda,
    this.rangoHeladaSeca,
    this.rangoEscarcha,
    this.lluviaPreviaVespertinaMm = 0.0,
    this.lluviaNocturnaAcumuladaMm = 0.0,
    this.inicioRiesgoTexto,
    this.datosHorarios = const [],
  }) : nubosidadEfectivaMin = nubosidadEfectivaMin ?? nubosidadBajaMin;

  bool get tieneFenomenosCriticos =>
      rangoNieve != null ||
      rangoLluviaEngelante != null ||
      rangoCencellada != null;

  bool get tieneAlgunRiesgo =>
      tieneFenomenosCriticos ||
      rangoPlacaAguaPrevia != null ||
      rangoHeladaHumeda != null ||
      rangoHeladaSeca != null ||
      rangoEscarcha != null;

  bool get tieneCalzadaMojadaPrevia =>
      lluviaPreviaVespertinaMm > 0.0 || lluviaNocturnaAcumuladaMm > 0.0;

  Map<String, dynamic> toJson() => {
        'punto': punto.toJson(),
        'tempMinMadrugada': tempMinMadrugada,
        'horaFechaMin': horaFechaMin,
        'tempFirmeMin': tempFirmeMin,
        'horaFechaFirmeMin': horaFechaFirmeMin,
        'humedadRelativaMin': humedadRelativaMin,
        'puntoRocioMin': puntoRocioMin,
        'puntoEscarchaMin': puntoEscarchaMin,
        'nubosidadBajaMin': nubosidadBajaMin,
        'nubosidadMediaMin': nubosidadMediaMin,
        'nubosidadAltaMin': nubosidadAltaMin,
        'nubosidadEfectivaMin': nubosidadEfectivaMin,
        'vientoMedioMin': vientoMedioMin,
        'rachaVientoMin': rachaVientoMin,
        'descripcionMeteoro': descripcionMeteoro,
        'lluviaHoraMinMm': lluviaHoraMinMm,
        'nieveHoraMinCm': nieveHoraMinCm,
        'nivelAlerta': nivelAlerta.index,
        'etiquetaAlerta': etiquetaAlerta,
        'esHeladaSecaPura': esHeladaSecaPura,
        'recomendacionFundente': recomendacionFundente,
        'ventanaAmpliadaTexto': ventanaAmpliadaTexto,
        'rangoNieve': rangoNieve,
        'nieveTotalFranjaCm': nieveTotalFranjaCm,
        'rangoLluviaEngelante': rangoLluviaEngelante,
        'rangoCencellada': rangoCencellada,
        'rangoPlacaAguaPrevia': rangoPlacaAguaPrevia,
        'rangoHeladaHumeda': rangoHeladaHumeda,
        'hrMaxHeladaHumeda': hrMaxHeladaHumeda,
        'rangoHeladaSeca': rangoHeladaSeca,
        'rangoEscarcha': rangoEscarcha,
        'lluviaPreviaVespertinaMm': lluviaPreviaVespertinaMm,
        'lluviaNocturnaAcumuladaMm': lluviaNocturnaAcumuladaMm,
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
    final tMinAire = (json['tempMinMadrugada'] as num?)?.toDouble() ?? 0.0;
    final hMinAire = (json['horaFechaMin'] ?? '').toString();
    final pRocio = (json['puntoRocioMin'] as num?)?.toDouble() ?? 0.0;
    final nBaja = (json['nubosidadBajaMin'] as num?)?.toInt() ?? 0;

    return PrediccionPunto(
      punto: PuntoRuta.fromJson(json['punto'] as Map<String, dynamic>),
      tempMinMadrugada: tMinAire,
      horaFechaMin: hMinAire,
      tempFirmeMin: (json['tempFirmeMin'] as num?)?.toDouble() ?? tMinAire,
      horaFechaFirmeMin: (json['horaFechaFirmeMin'] ?? hMinAire).toString(),
      humedadRelativaMin: (json['humedadRelativaMin'] as num?)?.toInt() ?? 0,
      puntoRocioMin: pRocio,
      puntoEscarchaMin: (json['puntoEscarchaMin'] as num?)?.toDouble() ?? pRocio,
      nubosidadBajaMin: nBaja,
      nubosidadMediaMin: (json['nubosidadMediaMin'] as num?)?.toInt() ?? 0,
      nubosidadAltaMin: (json['nubosidadAltaMin'] as num?)?.toInt() ?? 0,
      nubosidadEfectivaMin:
          (json['nubosidadEfectivaMin'] as num?)?.toInt() ?? nBaja,
      vientoMedioMin: (json['vientoMedioMin'] as num?)?.toDouble() ?? 0.0,
      rachaVientoMin: (json['rachaVientoMin'] as num?)?.toDouble() ?? 0.0,
      descripcionMeteoro: (json['descripcionMeteoro'] ?? '').toString(),
      lluviaHoraMinMm: (json['lluviaHoraMinMm'] as num?)?.toDouble() ?? 0.0,
      nieveHoraMinCm: (json['nieveHoraMinCm'] as num?)?.toDouble() ?? 0.0,
      nivelAlerta: alertaSegura,
      etiquetaAlerta: (json['etiquetaAlerta'] ?? 'NORMAL').toString(),
      esHeladaSecaPura: (json['esHeladaSecaPura'] as bool?) ?? false,
      recomendacionFundente: json['recomendacionFundente'] as String?,
      ventanaAmpliadaTexto: json['ventanaAmpliadaTexto'] as String?,
      rangoNieve: json['rangoNieve'] as String?,
      nieveTotalFranjaCm:
          (json['nieveTotalFranjaCm'] as num?)?.toDouble() ?? 0.0,
      rangoLluviaEngelante: json['rangoLluviaEngelante'] as String?,
      rangoCencellada: json['rangoCencellada'] as String?,
      rangoPlacaAguaPrevia: json['rangoPlacaAguaPrevia'] as String?,
      rangoHeladaHumeda: json['rangoHeladaHumeda'] as String?,
      hrMaxHeladaHumeda: (json['hrMaxHeladaHumeda'] as num?)?.toInt(),
      rangoHeladaSeca: json['rangoHeladaSeca'] as String?,
      rangoEscarcha: json['rangoEscarcha'] as String?,
      lluviaPreviaVespertinaMm:
          (json['lluviaPreviaVespertinaMm'] as num?)?.toDouble() ?? 0.0,
      lluviaNocturnaAcumuladaMm:
          (json['lluviaNocturnaAcumuladaMm'] as num?)?.toDouble() ?? 0.0,
      inicioRiesgoTexto: json['inicioRiesgoTexto'] as String?,
      datosHorarios: rawHorarios
          .map((e) => DatoHorarioGrafica.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
