import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'modelos.dart';

class GraficaClimaNocturno extends StatelessWidget {
  final List<DatoHorarioGrafica> datos;
  final int umbralHrHumeda;

  const GraficaClimaNocturno({
    super.key,
    required this.datos,
    this.umbralHrHumeda = 85,
  });

  @override
  Widget build(BuildContext context) {
    if (datos.length < 2) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 155,
          child: CustomPaint(
            painter: _GraficaClimaPainter(
              datos,
              umbralHrHumeda: umbralHrHumeda,
            ),
            size: Size.infinite,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: const [
            _ItemLeyenda(
              color: Color(0xFF2E7D32),
              texto: 'T. Aire',
              esLinea: true,
            ),
            _ItemLeyenda(
              color: Color(0xFF78909C),
              texto: 'HR (%)',
              esLinea: true,
            ),
            _ItemLeyenda(
              color: Color(0xFF64B5F6),
              texto: 'Precip.',
              esBarra: true,
            ),
            _ItemLeyenda(
              color: Color(0xFF00BCD4),
              texto: 'Rocío crítico',
              esBanda: true,
            ),
          ],
        ),
      ],
    );
  }
}

class _ItemLeyenda extends StatelessWidget {
  final Color color;
  final String texto;
  final bool esLinea;
  final bool esBarra;
  final bool esBanda;

  const _ItemLeyenda({
    required this.color,
    required this.texto,
    this.esLinea = false,
    this.esBarra = false,
    this.esBanda = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget icono;
    if (esLinea) {
      icono = Container(
        width: 12,
        height: 2.5,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      );
    } else if (esBarra) {
      icono = Container(
        width: 7,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(1.5),
        ),
      );
    } else {
      icono = Container(
        width: 12,
        height: 4,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icono,
        const SizedBox(width: 4),
        Text(
          texto,
          style: const TextStyle(
            fontSize: 10.5,
            color: Color(0xFF455A64),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _GraficaClimaPainter extends CustomPainter {
  final List<DatoHorarioGrafica> datos;
  final int umbralHrHumeda;

  _GraficaClimaPainter(
    this.datos, {
    required this.umbralHrHumeda,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double padLeft = 32.0;
    const double padRight = 32.0;
    const double padTop = 18.0;
    const double padBottom = 24.0;

    final double chartWidth = size.width - padLeft - padRight;
    final double chartHeight = size.height - padTop - padBottom;
    if (chartWidth <= 0 || chartHeight <= 0) return;

    final double bottomY = padTop + chartHeight;
    final int n = datos.length;
    final double stepX = chartWidth / (n - 1);

    // 1. Rango vertical autoescalable de Temperatura (enteros limpios, siempre incluye 0 °C)
    double minT = datos.map((d) => d.tempAire).reduce(math.min);
    double maxT = datos.map((d) => d.tempAire).reduce(math.max);
    minT = math.min((minT - 1.5).floorToDouble(), -2.0);
    maxT = math.max((maxT + 1.5).ceilToDouble(), 4.0);
    if ((maxT - minT) < 6.0) {
      final mid = ((maxT + minT) / 2.0).roundToDouble();
      minT = mid - 3.0;
      maxT = mid + 3.0;
    }

    // Escala semi-fija de HR: desde (umbral - 15) hasta 100%
    final double minHr = (umbralHrHumeda - 15).clamp(0, 95).toDouble();
    const double maxHr = 100.0;

    double yForTemp(double t) {
      final ratio = (t - minT) / (maxT - minT);
      return bottomY - (ratio * chartHeight);
    }

    double yForHr(int hr) {
      final ratio = (hr - minHr) / (maxHr - minHr);
      return bottomY - (ratio * chartHeight);
    }

    double xForIndex(int i) => padLeft + (i * stepX);

    // 2. Rejilla vertical cada 2 horas y rejilla horizontal finísima
    final gridPaint = Paint()
      ..color = const Color(0xFFE0E6EC)
      ..strokeWidth = 0.8;

    for (int i = 0; i < n; i++) {
      final x = xForIndex(i);
      if (i % 2 == 0) {
        canvas.drawLine(Offset(x, padTop), Offset(x, bottomY), gridPaint);
        final horaTexto = datos[i].hora.toString().padLeft(2, '0');
        _drawText(
          canvas,
          horaTexto,
          Offset(x, bottomY + 11),
          const TextStyle(
            fontSize: 10,
            color: Color(0xFF546E7A),
            fontWeight: FontWeight.w500,
          ),
          TextAlign.center,
        );
      }
    }

    // Rejilla horizontal en intervalos limpios de temperatura
    final double rangoT = maxT - minT;
    final double stepT = rangoT <= 10 ? 2.0 : (rangoT <= 20 ? 4.0 : 5.0);
    double tGrid = (minT / stepT).ceil() * stepT;
    while (tGrid <= maxT) {
      if (tGrid.abs() > 0.01 && (tGrid - minT).abs() > 0.01) {
        final y = yForTemp(tGrid);
        if (y >= padTop && y <= bottomY) {
          canvas.drawLine(
            Offset(padLeft, y),
            Offset(padLeft + chartWidth, y),
            gridPaint,
          );
        }
      }
      tGrid += stepT;
    }

    // 3. Ejes base (izquierdo, derecho e inferior)
    final axisPaint = Paint()
      ..color = const Color(0xFFB0BEC5)
      ..strokeWidth = 1.0;

    canvas.drawLine(Offset(padLeft, padTop), Offset(padLeft, bottomY), axisPaint);
    canvas.drawLine(
      Offset(padLeft + chartWidth, padTop),
      Offset(padLeft + chartWidth, bottomY),
      axisPaint,
    );
    canvas.drawLine(
      Offset(padLeft, bottomY),
      Offset(padLeft + chartWidth, bottomY),
      axisPaint,
    );

    // Etiquetas eje Y derecho (HR % semi-fija)
    const hrStyle = TextStyle(fontSize: 9.5, color: Color(0xFF78909C));
    _drawText(
      canvas,
      '100%',
      Offset(padLeft + chartWidth + 16, padTop),
      hrStyle,
      TextAlign.center,
    );
    final yUmbralHr = yForHr(umbralHrHumeda);
    if ((yUmbralHr - padTop).abs() > 12 && (bottomY - yUmbralHr).abs() > 12) {
      _drawText(
        canvas,
        '$umbralHrHumeda%',
        Offset(padLeft + chartWidth + 16, yUmbralHr),
        hrStyle,
        TextAlign.center,
      );
    }
    _drawText(
      canvas,
      '${minHr.round()}%',
      Offset(padLeft + chartWidth + 16, bottomY),
      hrStyle,
      TextAlign.center,
    );

    // Etiquetas discretas de referencia en eje Y izquierdo (Tª, máx y mín)
    const tempRefStyle = TextStyle(fontSize: 9.0, color: Color(0xFF78909C));
    _drawText(
      canvas,
      'Tª',
      Offset(padLeft - 14, padTop - 11),
      const TextStyle(
        fontSize: 9.5,
        color: Color(0xFF37474F),
        fontWeight: FontWeight.bold,
      ),
      TextAlign.center,
    );
    _drawText(
      canvas,
      '${maxT.round()}°',
      Offset(padLeft - 14, padTop + 2),
      tempRefStyle,
      TextAlign.center,
    );
    _drawText(
      canvas,
      '${minT.round()}°',
      Offset(padLeft - 14, bottomY - 1),
      tempRefStyle,
      TextAlign.center,
    );

    // 4. Línea horizontal discontinua en 0 °C
    final double yZero = yForTemp(0.0);
    if (yZero >= padTop && yZero <= bottomY) {
      final zeroPaint = Paint()
        ..color = const Color(0xFF90A4AE)
        ..strokeWidth = 1.0;
      const double dashW = 4.0;
      const double dashSpace = 3.0;
      double startX = padLeft;
      while (startX < padLeft + chartWidth) {
        final endX = math.min(startX + dashW, padLeft + chartWidth);
        canvas.drawLine(Offset(startX, yZero), Offset(endX, yZero), zeroPaint);
        startX += dashW + dashSpace;
      }
      if ((yZero - padTop).abs() > 12 && (bottomY - yZero).abs() > 12) {
        _drawText(
          canvas,
          '0°',
          Offset(padLeft - 14, yZero),
          const TextStyle(
            fontSize: 10,
            color: Color(0xFF37474F),
            fontWeight: FontWeight.bold,
          ),
          TextAlign.center,
        );
      }
    }

    // 5. Columnas de precipitación (lluvia en azul, nieve en morado/celeste)
    double maxPrecip = 0.0;
    for (final d in datos) {
      final total = d.lluviaMm + (d.nieveCm * 2.0);
      if (total > maxPrecip) maxPrecip = total;
    }
    final double escalaPrecip = math.max(maxPrecip, 2.0);
    final double barWidth = math.max(4.0, stepX * 0.45);

    for (int i = 0; i < n; i++) {
      final d = datos[i];
      final x = xForIndex(i);

      if (d.lluviaMm > 0 || d.nieveCm > 0) {
        final esNieve = d.nieveCm > 0;
        final valor = esNieve ? (d.nieveCm * 2.0) : d.lluviaMm;
        final barH =
            ((valor / escalaPrecip).clamp(0.0, 1.0)) * (chartHeight * 0.55);

        final barPaint = Paint()
          ..color = esNieve
              ? const Color(0x887E57C2) // Morado semitransparente para nieve
              : const Color(0x8842A5F5); // Azul semitransparente para lluvia

        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(x - barWidth / 2, bottomY - barH, barWidth, barH),
          topLeft: const Radius.circular(2),
          topRight: const Radius.circular(2),
        );
        canvas.drawRRect(rect, barPaint);
      }
    }

    // 6. Banda horizontal fina de Punto de Rocío crítico (justo encima del eje X)
    final rocioPaint = Paint()
      ..color = const Color(0xFF00BCD4)
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.butt;

    for (int i = 0; i < n; i++) {
      if (datos[i].rocioCritico) {
        final double xStart = i == 0 ? padLeft : xForIndex(i) - stepX / 2;
        final double xEnd =
            i == n - 1 ? padLeft + chartWidth : xForIndex(i) + stepX / 2;
        canvas.drawLine(
          Offset(xStart, bottomY - 2.2),
          Offset(xEnd, bottomY - 2.2),
          rocioPaint,
        );
      }
    }

    // 7. Línea fina gris de Humedad Relativa (recortada al área de la gráfica)
    final hrPaint = Paint()
      ..color = const Color(0xFF90A4AE)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final hrPath = Path();
    for (int i = 0; i < n; i++) {
      final pt = Offset(xForIndex(i), yForHr(datos[i].humedadRelativa));
      if (i == 0) {
        hrPath.moveTo(pt.dx, pt.dy);
      } else {
        hrPath.lineTo(pt.dx, pt.dy);
      }
    }
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(padLeft, padTop, chartWidth, chartHeight));
    canvas.drawPath(hrPath, hrPaint);
    canvas.restore();

    // 8. Línea gruesa de Temperatura del Aire (verde >= 0°, naranja/rojo < 0°)
    final paintVerde = Paint()
      ..color = const Color(0xFF2E7D32)
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;

    final paintHelada = Paint()
      ..color = const Color(0xFFE65100)
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < n - 1; i++) {
      final t1 = datos[i].tempAire;
      final t2 = datos[i + 1].tempAire;
      final p1 = Offset(xForIndex(i), yForTemp(t1));
      final p2 = Offset(xForIndex(i + 1), yForTemp(t2));

      if (t1 >= 0 && t2 >= 0) {
        canvas.drawLine(p1, p2, paintVerde);
      } else if (t1 < 0 && t2 < 0) {
        canvas.drawLine(p1, p2, paintHelada);
      } else {
        // Cruce por 0 °C: dividir el segmento en el punto exacto del cero
        final frac = (0.0 - t1) / (t2 - t1);
        final midX = p1.dx + (p2.dx - p1.dx) * frac;
        final pMid = Offset(midX, yZero);
        canvas.drawLine(p1, pMid, t1 >= 0 ? paintVerde : paintHelada);
        canvas.drawLine(pMid, p2, t2 >= 0 ? paintVerde : paintHelada);
      }
    }
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset center,
    TextStyle style,
    TextAlign align,
  ) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _GraficaClimaPainter oldDelegate) {
    return oldDelegate.datos != datos ||
        oldDelegate.umbralHrHumeda != umbralHrHumeda;
  }
}