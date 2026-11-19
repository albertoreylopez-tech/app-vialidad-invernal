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
        nombre: json['nombre'] as String,
        latitud: (json['latitud'] as num).toDouble(),
        longitud: (json['longitud'] as num).toDouble(),
      );

  String toCsvLine() {
    final nombreLimpio = nombre.replaceAll(';', ',').trim();
    return '$nombreLimpio;$latitud;$longitud';
  }
}

class Itinerario {
  final String id;
  String nombre;
  List<PuntoRuta> puntos;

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

  factory Itinerario.fromJson(Map<String, dynamic> json) => Itinerario(
        id: (json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString())
            .toString(),
        nombre: (json['nombre'] ?? 'Itinerario importado').toString(),
        puntos: (json['puntos'] as List<dynamic>? ?? [])
            .map((p) => PuntoRuta.fromJson(p as Map<String, dynamic>))
            .toList(),
      );

  String toCsv() {
    final sb = StringBuffer();
    sb.writeln('Nombre;Latitud;Longitud');
    for (final p in puntos) {
      sb.writeln(p.toCsvLine());
    }
    return sb.toString();
  }

  static List<PuntoRuta> parsearPuntosDesdeTexto(String contenido) {
    final lineas = contenido.split(RegExp(r'\r?\n'));
    final List<PuntoRuta> resultado = [];

    for (final lineaRaw in lineas) {
      final linea = lineaRaw.trim();
      if (linea.isEmpty) continue;

      final List<String> partes;
      if (linea.contains(';')) {
        partes = linea.split(';');
      } else if (linea.contains('\t')) {
        partes = linea.split('\t');
      } else {
        partes = linea.split(',');
      }

      if (partes.length < 3) continue;

      final nombre = partes[0].trim();
      final lat = double.tryParse(partes[1].trim().replaceAll(',', '.'));
      final lon = double.tryParse(partes[2].trim().replaceAll(',', '.'));

      if (nombre.isNotEmpty && lat != null && lon != null) {
        resultado.add(PuntoRuta(nombre: nombre, latitud: lat, longitud: lon));
      }
    }
    return resultado;
  }
}