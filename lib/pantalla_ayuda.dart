import 'package:flutter/material.dart';

class PantallaAyuda extends StatelessWidget {
  const PantallaAyuda({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ayuda y Guía Operativa'),
        backgroundColor: const Color(0xFF0F2942),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _SeccionAyuda(
            titulo: '1. Qué hace esta aplicación (v5.0)',
            contenido:
                'Sistema de apoyo a la decisión para vialidad invernal. Consulta en una única petición agrupada a Open-Meteo la evolución horaria de temperatura del aire (2 m), humedad, punto de rocío, nubosidad baja, viento medio, rachas y precipitación (incluyendo la tarde previa).\n\n'
                'Con esos datos estima la Temperatura Superficial del Firme (T. Firme) y el Punto de Escarcha sobre hielo para distinguir cuándo existe riesgo real de placa deslizante frente a noches de frío seco donde no es necesario extender fundentes.',
          ),
          _SeccionAyuda(
            titulo: '2. Tipología de terreno y consejo operativo en puentes',
            contenido:
                'Al crear o editar (✏️) cada ubicación del itinerario puedes definir su comportamiento térmico:\n'
                '• 🛣️ Calzada normal: Apoyada sobre terreno natural, con mayor inercia térmica del subsuelo.\n'
                '• 🌉 Estructura (puente, viaducto, paso superior): Pierde calor por ambas caras y se enfría mucho antes que la carretera adyacente.\n'
                '• 🏔️ Vaguada y 🌑 Umbría (combinables): Añaden penalización por embolsamiento nocturno de aire frío o menor insolación diurna (+1 h extra de vigilancia tras el amanecer en umbrías).\n\n'
                '💡 Recomendación práctica: Incluye los puentes o viaductos próximos a las localidades de referencia, o duplica un tramo clave (uno como Calzada normal y otro como Estructura). Así verás de un vistazo cuándo basta tratar selectivamente puentes e islas frías y cuándo hay que extender sal o salmuera en todo el recorrido.',
          ),
          _SeccionAyuda(
            titulo: '3. Semáforo inteligente y criterios de fundentes',
            contenido:
                '• 🔴 ROJO (Alerta crítica / Severa): Nieve, lluvia engelante o cencellada desde el momento de consulta hasta el fin de la mañana (adelantando automáticamente el inicio de la gráfica), o helada con agua/escarcha por debajo de -5 °C (donde el NaCl pierde rapidez y se sugiere valorar mezcla con CaCl₂).\n'
                '• 🟠 NARANJA (Riesgo de placa / Escarcha): T. Firme ≤ 0 °C acompañada de calzada mojada (lluvia en la tarde previa o durante la noche) o condensación/escarcha activa. Recomienda preventivo con NaCl o salmuera (selectivo o general según T. Aire).\n'
                '• 🟡 AMARILLO: Se divide en dos situaciones claras:\n'
                '   1) Precaución humedad: Firme frío entre 0 y +2 °C con humedad o agua previa.\n'
                '   2) Helada seca (sin placa): Firme ≤ 0 °C (incluso -6 °C) pero seco y por encima del punto de escarcha. No genera falsa alarma de inicio de riesgo e indica que no requiere extender fundente.\n'
                '• 🟢 VERDE (Normal): T. Firme > +2 °C y sin meteoros adversos.',
          ),
          _SeccionAyuda(
            titulo: '4. Cómo leer la minigráfica nocturna',
            contenido:
                '• Línea gruesa AZUL: Temperatura del aire a 2 metros (T. Aire).\n'
                '• Línea gruesa NEGRA: Temperatura estimada de la calzada (T. Firme). Verás cómo cae por debajo de la azul en noches despejadas y en calma (especialmente en puentes) y cómo se igualan con viento o nubes bajas.\n'
                '• Línea fina gris: Humedad Relativa (HR %) en escala ampliada en el tramo alto (ej. 80%–100%) para apreciar variaciones críticas.\n'
                '• Barras verticales: Precipitación horaria (azul lluvia, morado nieve).\n'
                '• Banda inferior cian (Agua/Escarcha): Horas con riesgo hídrico activo sobre firme frío o bajo cero.',
          ),
          _SeccionAyuda(
            titulo: '5. Configuración y envío a Telegram',
            contenido:
                'Todos los parámetros físicos traen valores recomendados para conservación de carreteras y cuentan con el botón Restaurar. Desde el botón principal puedes enviar a tu grupo o canal de Telegram solo el resumen escrito o el álbum completo de fichas de alta nitidez (1 ficha por ubicación).',
          ),
          _SeccionAyuda(
            titulo: '6. Código abierto y licencia',
            contenido:
                'Aplicación libre de código abierto. Repositorio oficial, código fuente y versiones compiladas disponibles en GitHub:\n\n'
                'https://github.com/albertoreylopez-tech/app-vialidad-invernal',
          ),
        ],
      ),
    );
  }
}

class _SeccionAyuda extends StatelessWidget {
  final String titulo;
  final String contenido;

  const _SeccionAyuda({
    required this.titulo,
    required this.contenido,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F2942),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              contenido,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: Color(0xFF37474F),
              ),
            ),
          ],
        ),
      ),
    );
  }
}