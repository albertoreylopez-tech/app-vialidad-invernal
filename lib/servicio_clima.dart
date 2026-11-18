import 'dart:convert';
import 'package:http/http.dart' as http;
import 'modelos.dart';

enum NivelAlerta { verde, amarillo, rojo }

class PrediccionPunto {
  final PuntoRuta punto;
  final double tempMinMadrugada;
  final String horaFechaMin;
  final double tempMaxJornada;
  final String horaFechaMax;
  final double rachaVientoMax;
  final double lluviaTotalMm;
  final double nieveTotalCm;
  final int codigoWmoCritico;
  final String descripcionMeteoro;
  final NivelAlerta nivelAlerta;

  PrediccionPunto({
    required this.punto,
    required this.tempMinMadrugada,
    required this.horaFechaMin,
    required this.tempMaxJornada,
    required this.horaFechaMax,
    required this.rachaVientoMax,
    required this.lluviaTotalMm,
    required this.nieveTotalCm,
    required this.codigoWmoCritico,
    required this.descripcionMeteoro,
    required this.nivelAlerta,
  });

  Map<String, dynamic> toJson() => {
        'punto': punto.toJson(),
        'tempMinMadrugada': tempMinMadrugada,
        'horaFechaMin': horaFechaMin,
        'tempMaxJornada': tempMaxJornada,
        'horaFechaMax': horaFechaMax,
        'rachaVientoMax': rachaVientoMax,
        'lluviaTotalMm': lluviaTotalMm,
        'nieveTotalCm': nieveTotalCm,
        'codigoWmoCritico': codigoWmoCritico,
        'descripcionMeteoro': descripcionMeteoro,
        'nivelAlerta': nivelAlerta.index,
      };

  factory PrediccionPunto.fromJson(Map<String, dynamic> json) => PrediccionPunto(
        punto: PuntoRuta.fromJson(json['punto'] as Map<String, dynamic>),
        tempMinMadrugada: (json['tempMinMadrugada'] as num).toDouble(),
        horaFechaMin: json['horaFechaMin'] as String,
        tempMaxJornada: (json['tempMaxJornada'] as num).toDouble(),
        horaFechaMax: json['horaFechaMax'] as String,
        rachaVientoMax: (json['rachaVientoMax'] as num).toDouble(),
        lluviaTotalMm: (json['lluviaTotalMm'] as num).toDouble(),
        nieveTotalCm: (json['nieveTotalCm'] as num).toDouble(),
        codigoWmoCritico: json['codigoWmoCritico'] as int,
        descripcionMeteoro: json['descripcionMeteoro'] as String,
        nivelAlerta: NivelAlerta.values[json['nivelAlerta'] as int],
      );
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
    if ([56, 57, 66, 67].contains(code)) return 100;
    if ([71, 73, 75, 77, 85, 86].contains(code)) return 90;
    if ([95, 96, 99].contains(code)) return 85;
    if ([63, 65, 81, 82].contains(code)) return 70;
    if (code == 48) return 60;
    if ([51, 53, 55, 61, 80].contains(code)) return 40;
    if (code == 45) return 30;
    return 10;
  }

  static String _traducirWmo(int code) {
    if ([56, 57, 66, 67].contains(code)) return 'LLUVIA ENGELANTE (Riesgo hielo)';
    if ([71, 73, 75, 77, 85, 86].contains(code)) return 'NIEVE PREVISTA';
    if ([96, 99].contains(code)) return 'TORMENTA CON GRANIZO';
    if (code == 95) return 'TORMENTA ELÉCTRICA';
    if ([63, 65, 81, 82].contains(code)) return 'LLUVIA FUERTE';
    if (code == 48) return 'NIEBLA ENGELANTE (Cencellada)';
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
    final temps = (hourly['temperature_2m'] as List<dynamic>).map((e) => (e as num).toDouble()).toList();
    final lluvias = (hourly['precipitation'] as List<dynamic>).map((e) => (e as num).toDouble()).toList();
    final nieves = (hourly['snowfall'] as List<dynamic>).map((e) => (e as num).toDouble()).toList();
    final codigos = (hourly['weather_code'] as List<dynamic>).map((e) => (e as num).toInt()).toList();
    final rachas = (hourly['wind_gusts_10m'] as List<dynamic>).map((e) => (e as num).toDouble()).toList();

    final ahora = DateTime.now();
    final DateTime fechaObjetivo = ahora.hour < 9
        ? DateTime(ahora.year, ahora.month, ahora.day)
        : DateTime(ahora.year, ahora.month, ahora.day).add(const Duration(days: 1));

    final inicioNoche = fechaObjetivo.subtract(const Duration(hours: 2));
    final finMadrugada = fechaObjetivo.add(const Duration(hours: 9));
    final inicioDia = fechaObjetivo;
    final finDia = fechaObjetivo.add(const Duration(hours: 23));

    double minTemp = 999.0;
    String horaMin = '';
    double maxTemp = -999.0;
    String horaMax = '';
    double maxRacha = 0.0;
    double sumaLluvia = 0.0;
    double sumaNieve = 0.0;
    int peorCodigoWmo = 0;

    for (int i = 0; i < tiempos.length; i++) {
      final dt = DateTime.parse(tiempos[i]);

      if (!dt.isBefore(inicioNoche) && !dt.isAfter(finMadrugada)) {
        if (temps[i] < minTemp) {
          minTemp = temps[i];
          horaMin = _formatearFechaHora(dt);
        }
        if (_prioridadWmo(codigos[i]) > _prioridadWmo(peorCodigoWmo)) {
          peorCodigoWmo = codigos[i];
        }
      }

      if (!dt.isBefore(inicioDia) && !dt.isAfter(finDia)) {
        if (temps[i] > maxTemp) {
          maxTemp = temps[i];
          horaMax = _formatearFechaHora(dt);
        }
        if (rachas[i] > maxRacha) {
          maxRacha = rachas[i];
        }
        sumaLluvia += lluvias[i];
        sumaNieve += nieves[i];
        if (_prioridadWmo(codigos[i]) > _prioridadWmo(peorCodigoWmo)) {
          peorCodigoWmo = codigos[i];
        }
      }
    }

    NivelAlerta alerta = NivelAlerta.verde;
    if (minTemp <= 0.5 ||
        sumaNieve > 0.0 ||
        [56, 57, 66, 67, 48, 96, 99].contains(peorCodigoWmo)) {
      alerta = NivelAlerta.rojo;
    } else if (minTemp <= 3.0 ||
        maxRacha >= 55.0 ||
        sumaLluvia >= 10.0 ||
        [63, 65, 81, 82, 95].contains(peorCodigoWmo)) {
      alerta = NivelAlerta.amarillo;
    }

    return PrediccionPunto(
      punto: punto,
      tempMinMadrugada: minTemp == 999.0 ? 0.0 : minTemp,
      horaFechaMin: horaMin,
      tempMaxJornada: maxTemp == -999.0 ? 0.0 : maxTemp,
      horaFechaMax: horaMax,
      rachaVientoMax: maxRacha,
      lluviaTotalMm: double.parse(sumaLluvia.toStringAsFixed(1)),
      nieveTotalCm: double.parse(sumaNieve.toStringAsFixed(1)),
      codigoWmoCritico: peorCodigoWmo,
      descripcionMeteoro: _traducirWmo(peorCodigoWmo),
      nivelAlerta: alerta,
    );
  }

  static Future<List<ResultadoBusquedaLugar>> buscarLugarPorNombre(String consulta) async {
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