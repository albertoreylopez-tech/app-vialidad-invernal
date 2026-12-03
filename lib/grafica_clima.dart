import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'modelos.dart';

class GraficaClimaNocturno extends StatelessWidget {
  final List<DatoHorarioGrafica> datos;
  final int umbralHrSaturacion;

  const GraficaClimaNocturno({
    super.key,
    required this.datos,
    this.umbralHrSaturacion = 95,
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
          height: 158,
          child: CustomPaint(
            painter: _GraficaClimaPainter(
              datos,
              umbralHrSaturacion: umbralHrSaturacion,
            ),
            size: Size.infinite,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 4,
          children: const [
            _ItemLeyenda(
              color: Color(0xFF1565C0),
              texto: 'T. Aire',
              esLinea: true,
            ),
            _ItemLeyenda(
              color: Color(0xFF111827),
              texto: 'T. Firme',
              esLinea: true,
            ),
            _ItemLeyenda(
              color: Color(0xFF78909C),
              texto: 'HR (%)',
              esLineaFina: true,
            ),
            _ItemLeyenda(
              color: Color(0xFF64B5F6),
              texto: 'Precip.',
              esBarra: true,
            ),
            _ItemLeyenda(
              color: Color(0xFF00BCD4),
              texto: 'Agua/Escarcha',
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
  final bool esLineaFina;
  final bool esBarra;
  final bool esBanda;

  const _ItemLeyenda({
    required this.color,
    required this.texto,
    this.esLinea = false,
    this.esLineaFina = false,
    this.esBarra = false,
    this.esBanda = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget icono;
    if (esLinea) {
      icono = Container(
        width: 13,
        height: 2.8,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      );
    } else if (esLineaFina) {
      icono = Container(
        width: 12,
        height: 1.8,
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
            fontSize: 10.2,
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
  final int umbralHrSaturacion;

  _GraficaClimaPainter(
    this.datos, {
    required this.umbralHrSaturacion,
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

    // 1. Rango vertical autoescalable considerando T_aire y T_firme (siempre incluye 0 °C)
    double minT = datos
        .map((d) => math.min(d.tempAire, d.tempFirme))
        .reduce(math.min);
    double maxT = datos
        .map((d) => math.max(d.tempAire, d.tempFirme))
        .reduce(math.max);
    minT = math.min((minT - 1.5).floorToDouble(), -2.0);
    maxT = math.max((maxT + 1.5).ceilToDouble(), 4.0);
    if ((maxT - minT) < 6.0) {
      final mid = ((maxT + minT) / 2.0).roundToDouble();
      minT = mid - 3.0;
      maxT = mid + 3.0;
    }

    // Escala semi-fija de HR: desde (umbral - 15) hasta 100%, garantizando al menos 70-100 o 80-100
    final int hrMedioRef = umbralHrSaturacion.clamp(75, 95);
    final double minHr = (hrMedioRef - 15).clamp(50, 85).toDouble();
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

    // 2. Rejilla vertical (cada 2 h estándar, o cada 3 h si la ventana es muy amplia) y horizontal fina
    final gridPaint = Paint()
      ..color = const Color(0xFFE0E6EC)
      ..strokeWidth = 0.8;

    final int pasoHorasEjeX = n > 16 ? 3 : 2;
    for (int i = 0; i < n; i++) {
      final x = xForIndex(i);
      if (i % pasoHorasEjeX == 0 || i == n - 1 && (n - 1) % pasoHorasEjeX > 1) {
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

    // Rejilla horizontal en intervalos enteros de temperatura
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

    canvas.drawLine(
        Offset(padLeft, padTop), Offset(padLeft, bottomY), axisPaint);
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
    final int hrEtiquetaMedia = ((minHr + 100.0) / 2.0).round();
    final yMediaHr = yForHr(hrEtiquetaMedia);
    if ((yMediaHr - padTop).abs() > 12 && (bottomY - yMediaHr).abs() > 12) {
      _drawText(
        canvas,
        '$hrEtiquetaMedia%',
        Offset(padLeft + chartWidth + 16, yMediaHr),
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

    // 5. Columnas de precipitación (lluvia en azul, nieve en morado)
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
              ? const Color(0x887E57C2)
              : const Color(0x8842A5F5);

        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(x - barWidth / 2, bottomY - barH, barWidth, barH),
          topLeft: const Radius.circular(2),
          topRight: const Radius.circular(2),
        );
        canvas.drawRRect(rect, barPaint);
      }
    }

    // 6. Banda horizontal cian inferior: riesgo hídrico/escarcha sobre firme
    final rocioPaint = Paint()
      ..color = const Color(0xFF00BCD4)
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.butt;

    for (int i = 0; i < n; i++) {
      if (datos[i].riesgoHieloFirme) {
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
      ..strokeWidth = 1.5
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

    // 8. Línea gruesa AZUL de Temperatura del Aire (2.8 px)
    final airePaint = Paint()
      ..color = const Color(0xFF1565C0)
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final airePath = Path();
    for (int i = 0; i < n; i++) {
      final pt = Offset(xForIndex(i), yForTemp(datos[i].tempAire));
      if (i == 0) {
        airePath.moveTo(pt.dx, pt.dy);
      } else {
        airePath.lineTo(pt.dx, pt.dy);
      }
    }

    // 9. Línea gruesa NEGRA de Temperatura Estimada de Firme (2.8 px)
    final firmePaint = Paint()
      ..color = const Color(0xFF111827)
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final firmePath = Path();
    for (int i = 0; i < n; i++) {
      final pt = Offset(xForIndex(i), yForTemp(datos[i].tempFirme));
      if (i == 0) {
        firmePath.moveTo(pt.dx, pt.dy);
      } else {
        firmePath.lineTo(pt.dx, pt.dy);
      }
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(padLeft, padTop, chartWidth, chartHeight));
    canvas.drawPath(airePath, airePaint);
    canvas.drawPath(firmePath, firmePaint);
    canvas.restore();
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
    tp.paint(
        canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _GraficaClimaPainter oldDelegate) {
    return oldDelegate.datos != datos ||
        oldDelegate.umbralHrSaturacion != umbralHrSaturacion;
  }
}