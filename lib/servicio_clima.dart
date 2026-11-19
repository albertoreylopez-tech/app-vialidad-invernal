import 'dart:convert';
import 'package:http/http.dart' as http;
import 'modelos.dart';

enum NivelAlerta { verde, amarillo, naranja, rojo }

class PrediccionPunto {
  final PuntoRuta punto;
  final double tempMinMadrugada;
  final String horaFechaMin;
  final double tempMaxJornada;
  final String horaFechaMax;
  final double rachaVientoMin;
  final double lluviaHoraMinMm;
  final double nieveHoraMinCm;
  final int codigoWmoMin;
  final String descripcionMeteoro;
  final NivelAlerta nivelAlerta;

  PrediccionPunto({
    required this.punto,
    required this.tempMinMadrugada,
    required this.horaFechaMin,
    required this.tempMaxJornada,
    required this.horaFechaMax,
    required this.rachaVientoMin,
    required this.lluviaHoraMinMm,
    required this.nieveHoraMinCm,
    required this.codigoWmoMin,
    required this.descripcionMeteoro,
    required this.nivelAlerta,
  });

  Map<String, dynamic> toJson() => {
        'punto': punto.toJson(),
        'tempMinMadrugada': tempMinMadrugada,
        'horaFechaMin': horaFechaMin,
        'tempMaxJornada': tempMaxJornada,
        'horaFechaMax': horaFechaMax,
        'rachaVientoMin': rachaVientoMin,
        'lluviaHoraMinMm': lluviaHoraMinMm,
        'nieveHoraMinCm': nieveHoraMinCm,
        'codigoWmoMin': codigoWmoMin,
        'descripcionMeteoro': descripcionMeteoro,
        'nivelAlerta': nivelAlerta.index,
      };

  factory PrediccionPunto.fromJson(Map<String, dynamic> json) {
    final idx = (json['nivelAlerta'] as num?)?.toInt() ?? 0;
    final safeIdx = (idx >= 0 && idx < NivelAlerta.values.length) ? idx : 0;

    return PrediccionPunto(
      punto: PuntoRuta.fromJson(json['punto'] as Map<String, dynamic>),
      tempMinMadrugada: (json['tempMinMadrugada'] as num?)?.toDouble() ?? 0.0,
      horaFechaMin: (json['horaFechaMin'] ?? '').toString(),
      tempMaxJornada: (json['tempMaxJornada'] as num?)?.toDouble() ?? 0.0,
      horaFechaMax: (json['horaFechaMax'] ?? '').toString(),
      rachaVientoMin:
          ((json['rachaVientoMin'] ?? json['rachaVientoMax'] ?? 0) as num)
              .toDouble(),
      lluviaHoraMinMm:
          ((json['lluviaHoraMinMm'] ?? json['lluviaTotalMm'] ?? 0) as num)
              .toDouble(),
      nieveHoraMinCm:
          ((json['nieveHoraMinCm'] ?? json['nieveTotalCm'] ?? 0) as num)
              .toDouble(),
      codigoWmoMin:
          ((json['codigoWmoMin'] ?? json['codigoWmoCritico'] ?? 0) as num)
              .toInt(),
      descripcionMeteoro: (json['descripcionMeteoro'] ?? 'Sin datos').toString(),
      nivelAlerta: NivelAlerta.values[safeIdx],
    );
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

class ServicioClima {
  static String _formatearFechaHora(DateTime dt) {
    final dia = dt.day.toString().padLeft(2, '0');
    final mes = dt.month.toString().padLeft(2, '0');
    final hora = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dia/$mes $hora:$min';
  }

  static int _prioridadWmo(int code) {
    if ([56, 57, 66, 67].contains(code)) return 100; // Lluvia engelante
    if ([71, 73, 75, 77, 85, 86].contains(code)) return 95; // Nieve
    if (code == 48) return 90; // Niebla engelante / cencellada
    if ([95, 96, 99].contains(code)) return 85; // Tormenta / Granizo
    if ([63, 65, 81, 82].contains(code)) return 70; // Lluvia fuerte
    if ([51, 53, 55, 61, 80].contains(code)) return 40; // Lluvia débil/moderada
    if (code == 45) return 30; // Niebla
    return 10; // Despejado / Nuboso
  }

  static String _traducirWmo(int code) {
    if ([56, 57, 66, 67].contains(code)) return 'LLUVIA ENGELANTE (Riesgo hielo)';
    if ([71, 73, 75, 77, 85, 86].contains(code)) return 'NIEVE PREVISTA';
    if (code == 48) return 'NIEBLA ENGELANTE (Cencellada)';
    if ([96, 99].contains(code)) return 'TORMENTA CON GRANIZO';
    if (code == 95) return 'TORMENTA ELÉCTRICA';
    if ([63, 65, 81, 82].contains(code)) return 'LLUVIA FUERTE';
    if ([51, 53, 55, 61, 80].contains(code)) return 'Lluvia / Llovizna';
    if (code == 45) return 'Niebla';
    if ([1, 2, 3].contains(code)) return 'Parcialmente nuboso';
    return 'Cielo despejado';
  }

  static Future<PrediccionPunto> obtenerPrediccionPunto(PuntoRuta punto) async {
    final uri = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=${punto.latitud}'
      '&longitude=${punto.longitud}'
      '&hourly=temperature_2m,precipitation,snowfall,weather_code,wind_gusts_10m'
      '&timezone=Europe%2FMadrid'
      '&forecast_days=2',
    );

    final respuesta = await http.get(uri).timeout(const Duration(seconds: 15));
    if (respuesta.statusCode != 200) {
      throw Exception('Error Open-Meteo (${respuesta.statusCode}) en ${punto.nombre}');
    }

    final datos = jsonDecode(respuesta.body) as Map<String, dynamic>;
    final hourly = datos['hourly'] as Map<String, dynamic>;

    final tiempos = (hourly['time'] as List<dynamic>).cast<String>();
    final temps = (hourly['temperature_2m'] as List<dynamic>)
        .map((e) => (e as num).toDouble())
        .toList();
    final lluvias = (hourly['precipitation'] as List<dynamic>)
        .map((e) => (e as num).toDouble())
        .toList();
    final nieves = (hourly['snowfall'] as List<dynamic>)
        .map((e) => (e as num).toDouble())
        .toList();
    final codigos = (hourly['weather_code'] as List<dynamic>)
        .map((e) => (e as num).toInt())
        .toList();
    final rachas = (hourly['wind_gusts_10m'] as List<dynamic>)
        .map((e) => (e as num).toDouble())
        .toList();

    final ahora = DateTime.now();
    final DateTime fechaObjetivo = ahora.hour < 9
        ? DateTime(ahora.year, ahora.month, ahora.day)
        : DateTime(ahora.year, ahora.month, ahora.day).add(const Duration(days: 1));

    final inicioNoche = fechaObjetivo.subtract(const Duration(hours: 2)); // 22:00 víspera
    final finMadrugada = fechaObjetivo.add(const Duration(hours: 9)); // 09:00 madrugada
    final inicioDia = fechaObjetivo; // 00:00 jornada
    final finDia = fechaObjetivo.add(const Duration(hours: 23)); // 23:00 jornada

    bool encontradaMin = false;
    double minTemp = 999.0;
    String horaMin = '';
    int codigoHoraMin = 0;
    double rachaHoraMin = 0.0;
    double lluviaHoraMin = 0.0;
    double nieveHoraMin = 0.0;

    double maxTemp = -999.0;
    String horaMax = '';

    for (int i = 0; i < tiempos.length; i++) {
      final dt = DateTime.parse(tiempos[i]);

      // Ventana nocturna y madrugada (22:00 a 09:00)
      if (!dt.isBefore(inicioNoche) && !dt.isAfter(finMadrugada)) {
        final t = temps[i];
        final esMasFria = !encontradaMin || (t < minTemp - 0.001);
        final esEmpateMasAdverso = encontradaMin &&
            ((t - minTemp).abs() <= 0.001) &&
            (_prioridadWmo(codigos[i]) > _prioridadWmo(codigoHoraMin));

        if (esMasFria || esEmpateMasAdverso) {
          encontradaMin = true;
          minTemp = t;
          horaMin = _formatearFechaHora(dt);
          codigoHoraMin = codigos[i];
          rachaHoraMin = rachas[i];
          lluviaHoraMin = lluvias[i];
          nieveHoraMin = nieves[i];
        }
      }

      // Ventana diurna para temperatura máxima de la jornada
      if (!dt.isBefore(inicioDia) && !dt.isAfter(finDia)) {
        if (temps[i] > maxTemp) {
          maxTemp = temps[i];
          horaMax = _formatearFechaHora(dt);
        }
      }
    }

    final double tempMinFinal = encontradaMin ? minTemp : 0.0;
    final bool hayNieve =
        [71, 73, 75, 77, 85, 86].contains(codigoHoraMin) || nieveHoraMin > 0.0;
    final bool hayEngelanteOCencellada =
        [56, 57, 66, 67, 48].contains(codigoHoraMin);
    final bool hayGranizo = [96, 99].contains(codigoHoraMin);

    // Rangos operativos:
    // Rojo: < -5.0 °C o nieve / lluvia engelante / cencellada / granizo en esa hora
    // Naranja: -5.0 °C <= T < 0.1 °C
    // Amarillo: 0.1 °C <= T <= 2.0 °C
    // Verde: T > 2.0 °C
    NivelAlerta alerta;
    if (tempMinFinal < -5.0 ||
        hayNieve ||
        hayEngelanteOCencellada ||
        hayGranizo) {
      alerta = NivelAlerta.rojo;
    } else if (tempMinFinal < 0.1) {
      alerta = NivelAlerta.naranja;
    } else if (tempMinFinal <= 2.0) {
      alerta = NivelAlerta.amarillo;
    } else {
      alerta = NivelAlerta.verde;
    }

    return PrediccionPunto(
      punto: punto,
      tempMinMadrugada: tempMinFinal,
      horaFechaMin: horaMin,
      tempMaxJornada: maxTemp == -999.0 ? 0.0 : maxTemp,
      horaFechaMax: horaMax,
      rachaVientoMin: rachaHoraMin,
      lluviaHoraMinMm: double.parse(lluviaHoraMin.toStringAsFixed(1)),
      nieveHoraMinCm: double.parse(nieveHoraMin.toStringAsFixed(1)),
      codigoWmoMin: codigoHoraMin,
      descripcionMeteoro: _traducirWmo(codigoHoraMin),
      nivelAlerta: alerta,
    );
  }

  static Future<List<ResultadoBusquedaLugar>> buscarLugarPorNombre(
      String consulta) async {
    if (consulta.trim().length < 2) return [];
    final uri = Uri.parse(
      'https://geocoding-api.open-meteo.com/v1/search'
      '?name=${Uri.encodeComponent(consulta.trim())}'
      '&count=5&language=es&format=json',
    );
    final res = await http.get(uri).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return [];

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final results = data['results'] as List<dynamic>?;
    if (results == null) return [];

    return results.map((item) {
      final m = item as Map<String, dynamic>;
      final admin = m['admin1'] ?? '';
      final country = m['country'] ?? '';
      return ResultadoBusquedaLugar(
        nombre: m['name'] as String,
        region: '$admin ($country)',
        latitud: (m['latitude'] as num).toDouble(),
        longitud: (m['longitude'] as num).toDouble(),
      );
    }).toList();
  }
}