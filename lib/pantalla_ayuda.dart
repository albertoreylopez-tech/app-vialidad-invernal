import 'package:flutter/material.dart';

class PantallaAyuda extends StatelessWidget {
  const PantallaAyuda({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ayuda y Guía de Uso'),
        backgroundColor: const Color(0xFF0F2942),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _SeccionAyuda(
            titulo: '1. Qué hace esta aplicación (v4.0)',
            contenido:
                'Consulta la previsión horaria de Open-Meteo para cada punto de tu itinerario dentro de la franja nocturna configurada (por defecto de 22:00 h de hoy a 09:00 h de mañana) y genera una ficha técnica individual por ubicación lista para enviar a Telegram.',
          ),
          _SeccionAyuda(
            titulo: '2. Semáforo y detección de riesgos',
            contenido:
                '• ROJO (Alerta crítica): Se activa automáticamente si hay previsión de nieve, lluvia engelante o cencellada en cualquier hora de la franja, o si la temperatura mínima baja del umbral rojo.\n'
                '• NARANJA / AMARILLO / VERDE: Se asignan según la temperatura mínima prevista y los umbrales configurados en Ajustes.\n'
                '• Helada húmeda / Escarcha: Se detecta cuando la temperatura baja de los umbrales configurados y además existe humedad crítica (HR alta, cercanía al punto de rocío o lluvia previa acumulada que deja la calzada mojada).\n'
                '• Helada seca: Temperatura bajo cero sin condiciones de humedad crítica.\n'
                '• Inicio estimado de riesgo: Indica la hora más temprana en la que aparece el primer fenómeno adverso para planificar tratamientos preventivos.',
          ),
          _SeccionAyuda(
            titulo: '3. Cómo leer la minigráfica nocturna',
            contenido:
                '• Línea gruesa (Verde / Naranja): Evolución de la temperatura del aire (Tª). Cambia a naranja al bajar de 0 °C (línea discontinua).\n'
                '• Línea fina gris: Humedad Relativa (HR %) referida al eje derecho (0% a 100%).\n'
                '• Barras verticales: Precipitación horaria (azul para lluvia, morado para nieve).\n'
                '• Banda inferior cian: Señala las horas en las que la temperatura del aire está muy próxima al punto de rocío (riesgo alto de condensación y escarcha en firme).',
          ),
          _SeccionAyuda(
            titulo: '4. Ajustes personalizables',
            contenido:
                'Desde el icono de Configuración puedes modificar la franja horaria nocturna, los umbrales del semáforo y los parámetros técnicos de helada húmeda, escarcha, aproximación al punto de rocío y lluvia previa. Siempre puedes volver a los valores recomendados con el botón Restaurar.',
          ),
          _SeccionAyuda(
            titulo: '5. Envío a Telegram',
            contenido:
                'Configura tu Bot Token y Chat ID en el apartado de Telegram (incluye guía paso a paso). Puedes elegir enviar solo el parte de texto o las fichas gráficas (1 imagen por ubicación) acompañadas del resumen escrito.',
          ),
          _SeccionAyuda(
            titulo: '6. Código abierto y licencia',
            contenido:
                'Esta aplicación es software libre de código abierto. Puedes consultar el código fuente, descargar nuevas versiones o colaborar en el repositorio oficial de GitHub:\n\n'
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