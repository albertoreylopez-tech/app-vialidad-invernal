import 'dart:async';
import 'dart:convert';
import 'dart:io';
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

  static Future<PrediccionPunto> obtenerPrediccionPunto(
    PuntoRuta punto,
    ConfiguracionVialidad config,
  ) async {
    final uri = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=${punto.latitud}'
      '&longitude=${punto.longitud}'
      '&hourly=temperature_2m,rain,snowfall,weather_code,wind_gusts_10m'
      '&timezone=auto'
      '&forecast_days=3',
    );

    http.Response respuesta;
    try {
      respuesta = await http.get(uri).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw Exception(
        'Tiempo de espera agotado: el servidor de Open-Meteo no responde (posible saturación).',
      );
    } on SocketException {
      throw Exception(
        'Sin conexión a internet comprobada o red bloqueada.',
      );
    } catch (e) {
      throw Exception('Error de red al consultar Open-Meteo: $e');
    }

    if (respuesta.statusCode == 429) {
      throw Exception(
        'Error 429: límite diario de consultas gratuitas de Open-Meteo superado. Prueba con datos móviles.',
      );
    }
    if (respuesta.statusCode != 200) {
      throw Exception(
        'Error del servidor meteorológico (HTTP ${respuesta.statusCode}).',
      );
    }

    final datos = jsonDecode(respuesta.body) as Map<String, dynamic>;
    final hourly = datos['hourly'] as Map<String, dynamic>;

    final tiempos = (hourly['time'] as List<dynamic>).cast<String>();
    final temps = (hourly['temperature_2m'] as List<dynamic>)
        .map((e) => (e as num?)?.toDouble() ?? 0.0)
        .toList();
    final lluvias = (hourly['rain'] as List<dynamic>)
        .map((e) => (e as num?)?.toDouble() ?? 0.0)
        .toList();
    final nieves = (hourly['snowfall'] as List<dynamic>)
        .map((e) => (e as num?)?.toDouble() ?? 0.0)
        .toList();
    final codigos = (hourly['weather_code'] as List<dynamic>)
        .map((e) => (e as num?)?.toInt() ?? 0)
        .toList();
    final rachas = (hourly['wind_gusts_10m'] as List<dynamic>)
        .map((e) => (e as num?)?.toDouble() ?? 0.0)
        .toList();

    final ahora = DateTime.now();
    final inicioVentana =
        DateTime(ahora.year, ahora.month, ahora.day, config.horaInicio);
    final finVentana =
        DateTime(ahora.year, ahora.month, ahora.day + 1, config.horaFin);
    final finJornada24h = inicioVentana.add(const Duration(hours: 24));

    int? idxMin;
    double tempMin = double.infinity;
    int severidadEnMin = -1;

    int? idxMax;
    double tempMax = double.negativeInfinity;

    // Escaneo de fenómenos críticos en toda la franja horaria
    DateTime? primeraNieve;
    DateTime? ultimaNieve;
    double nieveTotalFranja = 0.0;

    DateTime? primeraLluviaEng;
    DateTime? ultimaLluviaEng;

    DateTime? primeraCencellada;
    DateTime? ultimaCencellada;

    for (int i = 0; i < tiempos.length; i++) {
      final dt = DateTime.parse(tiempos[i]);

      // 1. Análisis de la franja nocturna / madrugada configurada
      final dentroDeFranja =
          !dt.isBefore(inicioVentana) && !dt.isAfter(finVentana);

      if (dentroDeFranja) {
        final t = temps[i];
        final cod = codigos[i];
        final snow = nieves[i];
        final sev = _severidadMeteoro(cod, snow);

        // Buscar mínima (en empate térmico, prioriza el meteoro más adverso)
        if (t < tempMin - 0.05 ||
            ((t - tempMin).abs() <= 0.05 && sev > severidadEnMin)) {
          tempMin = t;
          idxMin = i;
          severidadEnMin = sev;
        }

        // Registrar ventana envolvente de nieve
        if (_esNieve(cod, snow)) {
          primeraNieve ??= dt;
          ultimaNieve = dt;
          nieveTotalFranja += snow;
        }

        // Registrar ventana envolvente de lluvia engelante
        if (_esLluviaEngelante(cod)) {
          primeraLluviaEng ??= dt;
          ultimaLluviaEng = dt;
        }

        // Registrar ventana envolvente de cencellada
        if (_esCencellada(cod)) {
          primeraCencellada ??= dt;
          ultimaCencellada = dt;
        }
      }

      // 2. Máxima de las 24 horas siguientes al inicio de la franja
      final dentroDe24h =
          !dt.isBefore(inicioVentana) && !dt.isAfter(finJornada24h);
      if (dentroDe24h && temps[i] > tempMax) {
        tempMax = temps[i];
        idxMax = i;
      }
    }

    // Respaldo de seguridad si por algún motivo no hubiera horas en la ventana
    final iMin = idxMin ?? 0;
    final iMax = idxMax ?? 0;

    final rangoNieve = _formatearRangoHoras(primeraNieve, ultimaNieve);
    final rangoLluviaEng =
        _formatearRangoHoras(primeraLluviaEng, ultimaLluviaEng);
    final rangoCencellada =
        _formatearRangoHoras(primeraCencellada, ultimaCencellada);

    final hayFenomenoCritico = rangoNieve != null ||
        rangoLluviaEng != null ||
        rangoCencellada != null;

    // Semáforo personalizable (fenómenos críticos siempre fuerzan Rojo)
    final NivelAlerta nivel;
    if (hayFenomenoCritico) {
      nivel = NivelAlerta.rojo;
    } else if (temps[iMin] > config.umbralVerdeAmarillo) {
      nivel = NivelAlerta.verde;
    } else if (temps[iMin] > config.umbralAmarilloNaranja) {
      nivel = NivelAlerta.amarillo;
    } else if (temps[iMin] >= config.umbralNaranjaRojo) {
      nivel = NivelAlerta.naranja;
    } else {
      nivel = NivelAlerta.rojo;
    }

    return PrediccionPunto(
      punto: punto,
      tempMinMadrugada: temps[iMin],
      horaFechaMin: _formatearFechaHumana(DateTime.parse(tiempos[iMin])),
      tempMaxJornada: temps[iMax],
      horaFechaMax: _formatearFechaHumana(DateTime.parse(tiempos[iMax])),
      descripcionMeteoro: _describirCodigoWmo(codigos[iMin]),
      rachaVientoMin: rachas[iMin],
      lluviaHoraMinMm: double.parse(lluvias[iMin].toStringAsFixed(1)),
      nieveHoraMinCm: double.parse(nieves[iMin].toStringAsFixed(1)),
      nivelAlerta: nivel,
      rangoNieve: rangoNieve,
      nieveTotalFranjaCm: double.parse(nieveTotalFranja.toStringAsFixed(1)),
      rangoLluviaEngelante: rangoLluviaEng,
      rangoCencellada: rangoCencellada,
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
      final respuesta = await http.get(uri).timeout(const Duration(seconds: 10));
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