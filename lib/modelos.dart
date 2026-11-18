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
        id: json['id'] as String,
        nombre: json['nombre'] as String,
        puntos: (json['puntos'] as List<dynamic>)
            .map((p) => PuntoRuta.fromJson(p as Map<String, dynamic>))
            .toList(),
      );
}