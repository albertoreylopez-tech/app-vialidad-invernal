import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'modelos.dart';

class ServicioClima {
  static String _formatearFechaHumana(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y a las $hh:$mm h';
  }

  static String _horaCorta(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String? _formatearRangoHoras(DateTime? primera, DateTime? ultima) {
    if (primera == null || ultima == null) return null;
    if (primera == ultima) {
      return 'a las ${_horaCorta(primera)} h';
    }
    return 'de ${_horaCorta(primera)} a ${_horaCorta(ultima)} h';
  }

  static bool _esNieve(int codigoWmo, double snowfallCm) {
    return snowfallCm > 0.0 ||
        codigoWmo == 71 ||
        codigoWmo == 73 ||
        codigoWmo == 75 ||
        codigoWmo == 77 ||
        codigoWmo == 85 ||
        codigoWmo == 86;
  }

  static bool _esLluviaEngelante(int codigoWmo) {
    return codigoWmo == 56 ||
        codigoWmo == 57 ||
        codigoWmo == 66 ||
        codigoWmo == 67;
  }

  static bool _esCencellada(int codigoWmo) {
    return codigoWmo == 48;
  }

  static int _severidadMeteoro(int codigoWmo, double snowfallCm) {
    if (_esNieve(codigoWmo, snowfallCm)) return 5;
    if (_esLluviaEngelante(codigoWmo)) return 4;
    if (_esCencellada(codigoWmo)) return 3;
    if (codigoWmo >= 51) return 2; // Lluvia, llovizna o tormenta
    if (codigoWmo == 45) return 1; // Niebla
    return 0;
  }

  static String _describirCodigoWmo(int codigo) {
    switch (codigo) {
      case 0:
        return 'Despejado';
      case 1:
        return 'Mayormente despejado';
      case 2:
        return 'Parcialmente nuboso';
      case 3:
        return 'Cubierto';
      case 45:
        return 'Niebla';
      case 48:
        return 'Niebla engelante (cencellada)';
      case 51:
        return 'Llovizna débil';
      case 53:
        return 'Llovizna moderada';
      case 55:
        return 'Llovizna densa';
      case 56:
      case 57:
        return 'Llovizna engelante';
      case 61:
        return 'Lluvia débil';
      case 63:
        return 'Lluvia moderada';
      case 65:
        return 'Lluvia fuerte';
      case 66:
      case 67:
        return 'Lluvia engelante';
      case 71:
        return 'Nevada débil';
      case 73:
        return 'Nevada moderada';
      case 75:
        return 'Nevada intensa';
      case 77:
        return 'Granizo fino / nieve granulada';
      case 80:
      case 81:
      case 82:
        return 'Chubascos de lluvia';
      case 85:
      case 86:
        return 'Chubascos de nieve';
      case 95:
        return 'Tormenta';
      case 96:
      case 99:
        return 'Tormenta con granizo';
      default:
        return 'Variable (código $codigo)';
    }
  }

  /// Calcula el punto de escarcha (Tf) a partir del punto de rocío (Td).
  /// Si Td > 0 °C devuelve Td; bajo cero aplica Magnus-Sonntag sobre hielo.
  static double _calcularPuntoEscarcha(double dewPointC) {
    if (dewPointC > 0.0) return dewPointC;
    final lnE = (17.62 * dewPointC) / (243.12 + dewPointC);
    final denom = 22.46 - lnE;
    if (denom.abs() < 1e-6) return dewPointC;
    return (272.62 * lnE) / denom;
  }

  /// Nubosidad Efectiva Radiativa (%) combinando nubes bajas, medias y altas
  /// con solapamiento físico para evitar superar 100 % cuando coexisten varias capas.
  static double _calcularNubosidadEfectiva({
    required int nubesBajas,
    required int nubesMedias,
    required int nubesAltas,
    required ConfiguracionVialidad config,
  }) {
    final double wBaja = (config.pesoNubesBajasPct.clamp(0, 100)) / 100.0;
    final double wMedia = (config.pesoNubesMediasPct.clamp(0, 100)) / 100.0;
    final double wAlta = (config.pesoNubesAltasPct.clamp(0, 100)) / 100.0;

    final double aporteBajo = (nubesBajas.clamp(0, 100)) * wBaja;
    final double huecoSuperior = (1.0 - (aporteBajo / 100.0)).clamp(0.0, 1.0);
    final double aporteSup =
        (nubesMedias.clamp(0, 100)) * wMedia + (nubesAltas.clamp(0, 100)) * wAlta;

    return (aporteBajo + huecoSuperior * aporteSup).clamp(0.0, 100.0);
  }

  /// Integra cronológicamente la serie completa de Tfirme (con past_days=1 incluye
  /// siempre desde antes del amanecer de la mañana previa aunque se consulte por la tarde):
  /// - Recarga solar diurna (shortwave_radiation), anulada en puntos con Umbría.
  /// - Enfriamiento radiativo nocturno frenado por viento y Nubosidad Efectiva (3 pisos).
  /// - Acumulación progresiva de aire frío en Vaguadas en horas nocturnas de calma.
  /// - Filtro recursivo de Inercia Térmica (tau distinto para Calzada normal vs. Estructura).
  static List<double> _simularSerieTempFirme({
    required List<double> tempsAire,
    required List<int> nubesBajas,
    required List<int> nubesMedias,
    required List<int> nubesAltas,
    required List<double> vientosMedios,
    required List<double> radiacionSolar,
    required PuntoRuta punto,
    required ConfiguracionVialidad config,
  }) {
    final int n = tempsAire.length;
    if (n == 0) return [];

    final double tau = punto.esEstructura
        ? math.max(0.25, config.inerciaEstructuraHoras)
        : math.max(0.25, config.inerciaCalzadaHoras);
    // Paso horario dt = 1 h -> factor de respuesta exponencial exacto
    final double alpha = (1.0 - math.exp(-1.0 / tau)).clamp(0.05, 1.0);

    final double umbralViento = config.vientoFrenoRadiativoKmh <= 0
        ? 1.0
        : config.vientoFrenoRadiativoKmh;
    final double umbralNubes = config.nubesFrenoRadiativoPct <= 0
        ? 1.0
        : config.nubesFrenoRadiativoPct.toDouble();

    final List<double> serieFirme = List<double>.filled(n, 0.0);
    double cargaVaguada = 0.0; // 0.0 .. 1.0 (piscina fría progresiva en fondo de valle)
    double tFirmePrev = tempsAire.first;

    for (int i = 0; i < n; i++) {
      final double tAire = tempsAire[i];
      final double vMedio = vientosMedios[i];
      final double swRad = radiacionSolar[i]; // W/m² (onda corta global)

      final double nubEf = _calcularNubosidadEfectiva(
        nubesBajas: nubesBajas[i],
        nubesMedias: nubesMedias[i],
        nubesAltas: nubesAltas[i],
        config: config,
      );

      final double factorViento =
          (1.0 - (vMedio / umbralViento)).clamp(0.0, 1.0);
      final double factorNubes =
          (1.0 - (nubEf / umbralNubes)).clamp(0.0, 1.0);
      double factorRadiativo = factorViento * factorNubes;

      double pisoResidual = 0.0;
      if (punto.esEstructura) pisoResidual = 0.25;
      if (punto.esUmbria && pisoResidual < 0.20) pisoResidual = 0.20;
      if (factorRadiativo < pisoResidual) {
        factorRadiativo = pisoResidual;
      }

      // Dinámica de embolsamiento frío en vaguadas: se gesta en horas sin sol y con calma (~3 h),
      // y se barre rápidamente si entra viento o insolación diurna.
      if (punto.esVaguada) {
        final bool nocheEnCalma = swRad < 15.0 && factorViento > 0.25;
        if (nocheEnCalma) {
          cargaVaguada =
              (cargaVaguada + 0.35 * factorRadiativo).clamp(0.0, 1.0);
        } else {
          final double purga = swRad >= 50.0 ? 0.60 : 0.45;
          cargaVaguada = (cargaVaguada - purga).clamp(0.0, 1.0);
        }
      }

      // Caída radiativa potencial instantánea
      double caidaPotencial = punto.esEstructura
          ? config.caidaMaxEstructura
          : config.caidaMaxCalzada;
      if (punto.esVaguada) {
        caidaPotencial += config.suplementoVaguada * cargaVaguada;
      }
      if (punto.esUmbria) {
        caidaPotencial += config.suplementoUmbria;
      }
      if (caidaPotencial > config.topeCaidaAcumulada) {
        caidaPotencial = config.topeCaidaAcumulada;
      }

      final double enfriamientoOndasLargas = caidaPotencial * factorRadiativo;

      // Recarga solar diurna desde el amanecer (anulada en umbrías; atenuada por convección de viento)
      double calentamientoSolar = 0.0;
      if (!punto.esUmbria && swRad > 5.0 && config.gananciaSolarMaxC > 0.0) {
        final double atenConvectiva = 1.0 / (1.0 + (vMedio / 25.0));
        final double factorTablero = punto.esEstructura ? 0.80 : 1.0;
        calentamientoSolar = config.gananciaSolarMaxC *
            (swRad / 1000.0).clamp(0.0, 1.15) *
            atenConvectiva *
            factorTablero;
      }

      // Temperatura superficial de equilibrio instantáneo hacia la que tiende el asfalto
      final double tEquilibrio =
          tAire + calentamientoSolar - enfriamientoOndasLargas;

      if (i == 0) {
        tFirmePrev = tEquilibrio;
      } else {
        tFirmePrev = tFirmePrev + alpha * (tEquilibrio - tFirmePrev);
      }
      serieFirme[i] = tFirmePrev;
    }

    return serieFirme;
  }

  /// Consulta todas las ubicaciones en una sola petición HTTP a Open-Meteo
  /// incluyendo past_days=1 (garantiza ciclo completo desde el amanecer previo),
  /// nubosidad en 3 capas (low, mid, high), radiación solar y viento sostenido.
  static Future<List<PrediccionPunto>> obtenerPrediccionesPuntos(
    List<PuntoRuta> puntos,
    ConfiguracionVialidad config,
  ) async {
    if (puntos.isEmpty) return [];

    final lats = puntos.map((p) => p.latitud.toString()).join(',');
    final lons = puntos.map((p) => p.longitud.toString()).join(',');

    final uri = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=$lats'
      '&longitude=$lons'
      '&hourly=temperature_2m,relative_humidity_2m,dew_point_2m,precipitation,rain,snowfall,weather_code,cloud_cover_low,cloud_cover_mid,cloud_cover_high,shortwave_radiation,wind_speed_10m,wind_gusts_10m'
      '&timezone=auto'
      '&past_days=1'
      '&forecast_days=3',
    );

    http.Response respuesta;
    try {
      respuesta = await http.get(uri).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw Exception(
        'Tiempo de espera agotado: el servidor de Open-Meteo no responde (posible saturación).',
      );
    } catch (e) {
      throw Exception(
        'Sin conexión a internet o error de red al consultar Open-Meteo: $e',
      );
    }

    if (respuesta.statusCode == 429) {
      throw Exception(
        'Error 429: límite de consultas gratuitas de Open-Meteo superado. Espera un momento o prueba con datos móviles.',
      );
    }
    if (respuesta.statusCode != 200) {
      throw Exception(
        'Error del servidor meteorológico (HTTP ${respuesta.statusCode}).',
      );
    }

    final decoded = jsonDecode(respuesta.body);
    final List<PrediccionPunto> resultados = [];

    if (decoded is List) {
      for (int i = 0; i < puntos.length && i < decoded.length; i++) {
        resultados.add(
          _procesarDatosPunto(
            puntos[i],
            decoded[i] as Map<String, dynamic>,
            config,
          ),
        );
      }
    } else if (decoded is Map<String, dynamic>) {
      resultados.add(_procesarDatosPunto(puntos.first, decoded, config));
    } else {
      throw Exception('Formato inesperado en la respuesta de Open-Meteo.');
    }

    return resultados;
  }

  static Future<PrediccionPunto> obtenerPrediccionPunto(
    PuntoRuta punto,
    ConfiguracionVialidad config,
  ) async {
    final lista = await obtenerPrediccionesPuntos([punto], config);
    return lista.first;
  }

  static PrediccionPunto _procesarDatosPunto(
    PuntoRuta punto,
    Map<String, dynamic> datos,
    ConfiguracionVialidad config,
  ) {
    final hourly = datos['hourly'] as Map<String, dynamic>;

    final tiempos = (hourly['time'] as List<dynamic>).cast<String>();
    final tempsAire = (hourly['temperature_2m'] as List<dynamic>)
        .map((e) => (e as num?)?.toDouble() ?? 0.0)
        .toList();
    final humedades = (hourly['relative_humidity_2m'] as List<dynamic>)
        .map((e) => (e as num?)?.toInt() ?? 0)
        .toList();
    final puntosRocio = (hourly['dew_point_2m'] as List<dynamic>)
        .map((e) => (e as num?)?.toDouble() ?? 0.0)
        .toList();
    final lluvias = (hourly['rain'] as List<dynamic>)
        .map((e) => (e as num?)?.toDouble() ?? 0.0)
        .toList();
    final precipitacionesRaw = hourly['precipitation'] as List<dynamic>?;
    final precipitaciones = precipitacionesRaw != null
        ? precipitacionesRaw.map((e) => (e as num?)?.toDouble() ?? 0.0).toList()
        : lluvias;
    final nieves = (hourly['snowfall'] as List<dynamic>)
        .map((e) => (e as num?)?.toDouble() ?? 0.0)
        .toList();
    final codigos = (hourly['weather_code'] as List<dynamic>)
        .map((e) => (e as num?)?.toInt() ?? 0)
        .toList();
    final nubesBajasRaw = hourly['cloud_cover_low'] as List<dynamic>?;
    final nubesBajas = nubesBajasRaw != null
        ? nubesBajasRaw.map((e) => (e as num?)?.toInt() ?? 0).toList()
        : List<int>.filled(tiempos.length, 0);
    final nubesMediasRaw = hourly['cloud_cover_mid'] as List<dynamic>?;
    final nubesMedias = nubesMediasRaw != null
        ? nubesMediasRaw.map((e) => (e as num?)?.toInt() ?? 0).toList()
        : List<int>.filled(tiempos.length, 0);
    final nubesAltasRaw = hourly['cloud_cover_high'] as List<dynamic>?;
    final nubesAltas = nubesAltasRaw != null
        ? nubesAltasRaw.map((e) => (e as num?)?.toInt() ?? 0).toList()
        : List<int>.filled(tiempos.length, 0);
    final radSolarRaw = hourly['shortwave_radiation'] as List<dynamic>?;
    final radiacionSolar = radSolarRaw != null
        ? radSolarRaw.map((e) => (e as num?)?.toDouble() ?? 0.0).toList()
        : List<double>.filled(tiempos.length, 0.0);
    final vientosMediosRaw = hourly['wind_speed_10m'] as List<dynamic>?;
    final vientosMedios = vientosMediosRaw != null
        ? vientosMediosRaw.map((e) => (e as num?)?.toDouble() ?? 0.0).toList()
        : List<double>.filled(tiempos.length, 0.0);
    final rachas = (hourly['wind_gusts_10m'] as List<dynamic>)
        .map((e) => (e as num?)?.toDouble() ?? 0.0)
        .toList();

    // Pre-integramos toda la curva térmica continua (desde el día previo, cubriendo amanecer y recarga solar)
    final List<double> serieTempFirme = _simularSerieTempFirme(
      tempsAire: tempsAire,
      nubesBajas: nubesBajas,
      nubesMedias: nubesMedias,
      nubesAltas: nubesAltas,
      vientosMedios: vientosMedios,
      radiacionSolar: radiacionSolar,
      punto: punto,
      config: config,
    );
    final List<int> serieNubEfectiva = List<int>.generate(
      tiempos.length,
      (idx) => _calcularNubosidadEfectiva(
        nubesBajas: nubesBajas[idx],
        nubesMedias: nubesMedias[idx],
        nubesAltas: nubesAltas[idx],
        config: config,
      ).round(),
    );

    // 1. Determinar ventana nocturna (si se consulta de madrugada antes de horaFin, toma la noche en curso)
    final ahora = DateTime.now();
    final horaActual = DateTime(ahora.year, ahora.month, ahora.day, ahora.hour);

    final int extraUmbria = punto.esUmbria ? config.horasExtraUmbria : 0;

    final bool esMadrugadaEnCurso =
        config.horaInicio > config.horaFin && ahora.hour < config.horaFin;
    final DateTime diaBaseNoche = esMadrugadaEnCurso
        ? DateTime(ahora.year, ahora.month, ahora.day)
            .subtract(const Duration(days: 1))
        : DateTime(ahora.year, ahora.month, ahora.day);

    final DateTime inicioEstandar = DateTime(
      diaBaseNoche.year,
      diaBaseNoche.month,
      diaBaseNoche.day,
      config.horaInicio,
    );
    final DateTime finVentana = DateTime(
      diaBaseNoche.year,
      diaBaseNoche.month,
      diaBaseNoche.day + 1,
      config.horaFin,
    ).add(Duration(hours: extraUmbria));

    // 2. Comprobar si hay nieve, lluvia engelante o cencellada desde horaActual antes del inicio nocturno
    bool ampliarDesdeAhora = false;
    if (horaActual.isBefore(inicioEstandar)) {
      for (int i = 0; i < tiempos.length; i++) {
        final dt = DateTime.parse(tiempos[i]);
        if (!dt.isBefore(horaActual) && dt.isBefore(inicioEstandar)) {
          final cod = codigos[i];
          final snow = nieves[i];
          if (_esNieve(cod, snow) ||
              _esLluviaEngelante(cod) ||
              _esCencellada(cod)) {
            ampliarDesdeAhora = true;
            break;
          }
        }
      }
    }

    final DateTime inicioEfectivo =
        ampliarDesdeAhora ? horaActual : inicioEstandar;

    final List<String> notasVentana = [];
    if (ampliarDesdeAhora) {
      notasVentana.add('Ampliada desde ${_horaCorta(horaActual)} h por fenómeno invernal');
    }
    if (extraUmbria > 0) {
      notasVentana.add('+${extraUmbria}h vigilancia en umbría (hasta ${_horaCorta(finVentana)} h)');
    }
    final String? ventanaAmpliadaTexto =
        notasVentana.isEmpty ? null : notasVentana.join(' • ');

    // 3. Lluvia vespertina previa (exclusivamente en las N horas anteriores al inicio nocturno estándar)
    final DateTime inicioLluviaPrevia =
        inicioEstandar.subtract(Duration(hours: config.horasLluviaPrevia));
    double lluviaPreviaVespertina = 0.0;
    for (int i = 0; i < tiempos.length; i++) {
      final dt = DateTime.parse(tiempos[i]);
      if (!dt.isBefore(inicioLluviaPrevia) && dt.isBefore(inicioEstandar)) {
        lluviaPreviaVespertina += math.max(precipitaciones[i], lluvias[i]);
      }
    }
    final bool firmeMojadoVespertino =
        lluviaPreviaVespertina >= config.lluviaPreviaDiurnaMm;

    // 4. Escaneo horario de la ventana efectiva
    int? idxMinAire;
    double tempAireMin = double.infinity;
    int sevEnMinAire = -1;

    int? idxMinFirme;
    double tempFirmeMin = double.infinity;
    double puntoEscarchaEnMinFirme = 0.0;
    int sevEnMinFirme = -1;

    double lluviaNocturnaAcumulada = 0.0;

    DateTime? primeraNieve;
    DateTime? ultimaNieve;
    double nieveTotalFranja = 0.0;

    DateTime? primeraLluviaEng;
    DateTime? ultimaLluviaEng;

    DateTime? primeraCencellada;
    DateTime? ultimaCencellada;

    DateTime? primeraPlacaAguaPrevia;
    DateTime? ultimaPlacaAguaPrevia;

    DateTime? primeraHeladaHumeda;
    DateTime? ultimaHeladaHumeda;
    int? hrMaxHeladaHumeda;

    DateTime? primeraHeladaSeca;
    DateTime? ultimaHeladaSeca;

    DateTime? primeraEscarchaVigilancia;
    DateTime? ultimaEscarchaVigilancia;

    bool huboHieloSeveroConAgua = false; // Tfirme < umbralNaranjaRojo (-5 °C) con agua/escarcha
    bool huboHieloNaranjaConAgua = false; // Tfirme <= umbralAmarilloNaranja (0 °C) con agua/escarcha
    bool huboAireBajoCeroEnRiesgo = false; // Para distinguir selectivo estructura vs general
    bool huboFirmeFrioHumedoAmarillo = false; // 0 < Tfirme <= 2 °C con humedad o agua previa
    bool huboHeladaSeca = false; // Tfirme <= 0 °C sin agua ni condensación

    final List<DatoHorarioGrafica> datosHorarios = [];

    for (int i = 0; i < tiempos.length; i++) {
      final dt = DateTime.parse(tiempos[i]);

      // Acumular lluvia caída ya de noche (desde inicioEstandar en adelante)
      if (!dt.isBefore(inicioEstandar) && !dt.isAfter(finVentana)) {
        lluviaNocturnaAcumulada += lluvias[i];
      }

      // Evaluar también fenómenos críticos desde horaActual aunque horaActual > inicioEstandar
      final dentroVentanaEfectiva =
          !dt.isBefore(inicioEfectivo) && !dt.isAfter(finVentana);

      if (dentroVentanaEfectiva) {
        final tAire = tempsAire[i];
        final hr = humedades[i];
        final dew = puntosRocio[i];
        final rain = lluvias[i];
        final snow = nieves[i];
        final cod = codigos[i];
        final sev = _severidadMeteoro(cod, snow);
        final tFirme = serieTempFirme[i];
        final tEscarcha = _calcularPuntoEscarcha(dew);

        final bool firmeMojadoNocturno =
            !dt.isBefore(inicioEstandar) &&
                lluviaNocturnaAcumulada >= config.lluviaNocturnaMm;
        final bool hayAguaPrevia =
            firmeMojadoVespertino || firmeMojadoNocturno;

        // Condensación o deposición directa de vapor sobre el pavimento
        final bool hayCondensacionFirme =
            (tFirme <= (tEscarcha + config.margenPuntoEscarcha)) ||
                (hr >= config.umbralHrSaturacion);

        final bool hayAguaDisponible = hayAguaPrevia || hayCondensacionFirme;
        final bool hieloEnFirmeEstaHora =
            (tFirme <= config.umbralAmarilloNaranja) && hayAguaDisponible;

        datosHorarios.add(
          DatoHorarioGrafica(
            hora: dt.hour,
            tempAire: double.parse(tAire.toStringAsFixed(1)),
            tempFirme: double.parse(tFirme.toStringAsFixed(1)),
            humedadRelativa: hr,
            lluviaMm: double.parse(rain.toStringAsFixed(1)),
            nieveCm: double.parse(snow.toStringAsFixed(1)),
            riesgoHieloFirme: hieloEnFirmeEstaHora ||
                (tFirme <= config.umbralVerdeAmarillo && hayCondensacionFirme),
          ),
        );

        // Mínima del aire a 2m
        if (tAire < tempAireMin - 0.05 ||
            ((tAire - tempAireMin).abs() <= 0.05 && sev > sevEnMinAire)) {
          tempAireMin = tAire;
          idxMinAire = i;
          sevEnMinAire = sev;
        }

        // Mínima estimada del pavimento (Tfirme)
        if (tFirme < tempFirmeMin - 0.05 ||
            ((tFirme - tempFirmeMin).abs() <= 0.05 && sev > sevEnMinFirme)) {
          tempFirmeMin = tFirme;
          idxMinFirme = i;
          puntoEscarchaEnMinFirme = tEscarcha;
          sevEnMinFirme = sev;
        }

        // Fenómenos críticos directos (desde horaActual hasta finVentana)
        if (!dt.isBefore(horaActual)) {
          if (_esNieve(cod, snow)) {
            primeraNieve ??= dt;
            ultimaNieve = dt;
            nieveTotalFranja += snow;
          }
          if (_esLluviaEngelante(cod)) {
            primeraLluviaEng ??= dt;
            ultimaLluviaEng = dt;
          }
          if (_esCencellada(cod)) {
            primeraCencellada ??= dt;
            ultimaCencellada = dt;
          }
        }

        // Clasificación térmica-hídrica sobre Tfirme (dentro de la franja nocturna)
        if (!dt.isBefore(inicioEstandar)) {
          if (tFirme <= config.umbralAmarilloNaranja) {
            if (hayAguaPrevia) {
              primeraPlacaAguaPrevia ??= dt;
              ultimaPlacaAguaPrevia = dt;
              huboHieloNaranjaConAgua = true;
              if (tAire <= config.umbralAmarilloNaranja) {
                huboAireBajoCeroEnRiesgo = true;
              }
              if (tFirme < config.umbralNaranjaRojo) {
                huboHieloSeveroConAgua = true;
              }
            } else if (hayCondensacionFirme) {
              primeraHeladaHumeda ??= dt;
              ultimaHeladaHumeda = dt;
              if (hrMaxHeladaHumeda == null || hr > hrMaxHeladaHumeda) {
                hrMaxHeladaHumeda = hr;
              }
              huboHieloNaranjaConAgua = true;
              if (tAire <= config.umbralAmarilloNaranja) {
                huboAireBajoCeroEnRiesgo = true;
              }
              if (tFirme < config.umbralNaranjaRojo) {
                huboHieloSeveroConAgua = true;
              }
            } else {
              // Helada seca pura: pavimento bajo cero sin agua previa ni escarcha
              primeraHeladaSeca ??= dt;
              ultimaHeladaSeca = dt;
              huboHeladaSeca = true;
            }
          } else if (tFirme <= config.umbralVerdeAmarillo && hayAguaDisponible) {
            // Firme frío entre 0 y +2 °C con humedad o calzada mojada (vigilancia amarilla)
            primeraEscarchaVigilancia ??= dt;
            ultimaEscarchaVigilancia = dt;
            huboFirmeFrioHumedoAmarillo = true;
          }
        }
      }
    }

    final int iAire = idxMinAire ?? 0;
    final int iFirme = idxMinFirme ?? iAire;
    final double tFirmeMinFinal =
        idxMinFirme != null ? tempFirmeMin : tempsAire[iAire];

    final rangoNieve = _formatearRangoHoras(primeraNieve, ultimaNieve);
    final rangoLluviaEng =
        _formatearRangoHoras(primeraLluviaEng, ultimaLluviaEng);
    final rangoCencellada =
        _formatearRangoHoras(primeraCencellada, ultimaCencellada);
    final rangoPlacaAguaPrevia =
        _formatearRangoHoras(primeraPlacaAguaPrevia, ultimaPlacaAguaPrevia);
    final rangoHeladaHumeda =
        _formatearRangoHoras(primeraHeladaHumeda, ultimaHeladaHumeda);
    final rangoHeladaSeca =
        _formatearRangoHoras(primeraHeladaSeca, ultimaHeladaSeca);
    final rangoEscarcha = _formatearRangoHoras(
      primeraEscarchaVigilancia,
      ultimaEscarchaVigilancia,
    );

    // 5. Primer riesgo real deslizante/meteoro (NO incluye helada seca pura)
    DateTime? primerRiesgoDt;
    String? primerRiesgoNombre;

    void registrarCandidato(DateTime? dt, String nombre) {
      if (dt == null) return;
      if (primerRiesgoDt == null || dt.isBefore(primerRiesgoDt!)) {
        primerRiesgoDt = dt;
        primerRiesgoNombre = nombre;
      }
    }

    registrarCandidato(primeraNieve, 'nieve');
    registrarCandidato(primeraLluviaEng, 'lluvia engelante');
    registrarCandidato(primeraCencellada, 'cencellada');
    registrarCandidato(primeraPlacaAguaPrevia, 'placa por agua previa');
    registrarCandidato(primeraHeladaHumeda, 'helada húmeda / escarcha');
    registrarCandidato(primeraEscarchaVigilancia, 'vigilancia firme húmedo');

    final String? inicioRiesgoTexto =
        (primerRiesgoDt != null && primerRiesgoNombre != null)
            ? '${_horaCorta(primerRiesgoDt!)} h ($primerRiesgoNombre)'
            : null;

    final bool hayFenomenoCritico = rangoNieve != null ||
        rangoLluviaEng != null ||
        rangoCencellada != null;

    // 6. Semáforo inteligente y recomendación operativa de fundentes
    late final NivelAlerta nivel;
    late final String etiquetaAlerta;
    String? recomendacionFundente;
    bool esHeladaSecaPura = false;

    if (hayFenomenoCritico) {
      nivel = NivelAlerta.rojo;
      etiquetaAlerta = rangoNieve != null
          ? 'ALERTA CRÍTICA / NIEVE'
          : 'ALERTA HIELO / ENGELANTE';
      if (tFirmeMinFinal < config.umbralNaranjaRojo) {
        recomendacionFundente =
            '🧂 Actuación vialidad invernal: NaCl (a < ${config.umbralNaranjaRojo.toStringAsFixed(0)} °C valorar mezcla con CaCl₂).';
      } else {
        recomendacionFundente =
            '🧂 Actuación preventiva/curativa con NaCl ante precipitación invernal.';
      }
    } else if (huboHieloSeveroConAgua) {
      nivel = NivelAlerta.rojo;
      etiquetaAlerta = 'HELADA SEVERA / PLACA';
      recomendacionFundente =
          '🧂 Preventivo NaCl obligatorio (con firme < ${config.umbralNaranjaRojo.toStringAsFixed(0)} °C se sugiere valorar mezcla con CaCl₂).';
    } else if (huboHieloNaranjaConAgua) {
      nivel = NivelAlerta.naranja;
      etiquetaAlerta = rangoPlacaAguaPrevia != null
          ? 'RIESGO PLACA (MOJADO)'
          : 'RIESGO HELADA / ESCARCHA';
      if (!huboAireBajoCeroEnRiesgo && punto.tieneEspecialExposicion) {
        recomendacionFundente =
            '🧂 Preventivo selectivo en ${punto.resumenTerrenoCorto.toLowerCase()} (salmuera o NaCl).';
      } else {
        recomendacionFundente =
            '🧂 Preventivo recomendado con NaCl (salmuera o sal prehumedecida).';
      }
    } else if (huboFirmeFrioHumedoAmarillo) {
      nivel = NivelAlerta.amarillo;
      etiquetaAlerta = 'PRECAUCIÓN HUMEDAD';
      recomendacionFundente =
          '👁️ Vigilancia preventiva: firme frío sobre 0 °C con humedad disponible.';
    } else if (huboHeladaSeca) {
      nivel = NivelAlerta.amarillo;
      etiquetaAlerta = 'HELADA SECA (SIN PLACA)';
      esHeladaSecaPura = true;
      recomendacionFundente =
          '✅ Firme frío pero seco: no requiere extender fundente.';
    } else {
      nivel = NivelAlerta.verde;
      etiquetaAlerta = 'NORMAL';
      recomendacionFundente = null;
    }

    return PrediccionPunto(
      punto: punto,
      tempMinMadrugada: double.parse(tempsAire[iAire].toStringAsFixed(1)),
      horaFechaMin: _formatearFechaHumana(DateTime.parse(tiempos[iAire])),
      tempFirmeMin: double.parse(tFirmeMinFinal.toStringAsFixed(1)),
      horaFechaFirmeMin: _formatearFechaHumana(DateTime.parse(tiempos[iFirme])),
      humedadRelativaMin: humedades[iFirme],
      puntoRocioMin: double.parse(puntosRocio[iFirme].toStringAsFixed(1)),
      puntoEscarchaMin:
          double.parse(puntoEscarchaEnMinFirme.toStringAsFixed(1)),
      nubosidadBajaMin: nubesBajas[iFirme],
      nubosidadMediaMin: nubesMedias[iFirme],
      nubosidadAltaMin: nubesAltas[iFirme],
      nubosidadEfectivaMin: serieNubEfectiva[iFirme],
      vientoMedioMin: double.parse(vientosMedios[iFirme].toStringAsFixed(1)),
      rachaVientoMin: rachas[iFirme],
      descripcionMeteoro: _describirCodigoWmo(codigos[iFirme]),
      lluviaHoraMinMm: double.parse(lluvias[iFirme].toStringAsFixed(1)),
      nieveHoraMinCm: double.parse(nieves[iFirme].toStringAsFixed(1)),
      nivelAlerta: nivel,
      etiquetaAlerta: etiquetaAlerta,
      esHeladaSecaPura: esHeladaSecaPura,
      recomendacionFundente: recomendacionFundente,
      ventanaAmpliadaTexto: ventanaAmpliadaTexto,
      rangoNieve: rangoNieve,
      nieveTotalFranjaCm: double.parse(nieveTotalFranja.toStringAsFixed(1)),
      rangoLluviaEngelante: rangoLluviaEng,
      rangoCencellada: rangoCencellada,
      rangoPlacaAguaPrevia: rangoPlacaAguaPrevia,
      rangoHeladaHumeda: rangoHeladaHumeda,
      hrMaxHeladaHumeda: hrMaxHeladaHumeda,
      rangoHeladaSeca: rangoHeladaSeca,
      rangoEscarcha: rangoEscarcha,
      lluviaPreviaVespertinaMm:
          double.parse(lluviaPreviaVespertina.toStringAsFixed(1)),
      lluviaNocturnaAcumuladaMm:
          double.parse(lluviaNocturnaAcumulada.toStringAsFixed(1)),
      inicioRiesgoTexto: inicioRiesgoTexto,
      datosHorarios: datosHorarios,
    );
  }

  static Future<List<ResultadoBusquedaLugar>> buscarLugarPorNombre(
    String consulta,
  ) async {
    final limpio = consulta.trim();
    if (limpio.isEmpty) return [];

    final uri = Uri.parse(
      'https://geocoding-api.open-meteo.com/v1/search'
      '?name=${Uri.encodeComponent(limpio)}&count=6&language=es&format=json',
    );

    try {
      final respuesta =
          await http.get(uri).timeout(const Duration(seconds: 10));
      if (respuesta.statusCode != 200) return [];

      final json = jsonDecode(respuesta.body) as Map<String, dynamic>;
      final resultados = json['results'] as List<dynamic>?;
      if (resultados == null) return [];

      return resultados.map((item) {
        final mapa = item as Map<String, dynamic>;
        final admin1 = (mapa['admin1'] ?? '').toString();
        final pais = (mapa['country'] ?? '').toString();
        final region = [admin1, pais].where((s) => s.isNotEmpty).join(', ');
        return ResultadoBusquedaLugar(
          nombre: (mapa['name'] ?? '').toString(),
          region: region,
          latitud: (mapa['latitude'] as num).toDouble(),
          longitud: (mapa['longitude'] as num).toDouble(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }
}
