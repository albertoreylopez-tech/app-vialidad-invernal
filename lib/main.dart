import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'grafica_clima.dart';
import 'modelos.dart';
import 'pantalla_ayuda.dart';
import 'servicio_clima.dart';
import 'servicio_telegram.dart';

void main() {
  runApp(const VialidadApp());
}

class VialidadApp extends StatelessWidget {
  const VialidadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vialidad Invernal',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F2942),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const PantallaPrincipal(),
    );
  }
}

class PantallaPrincipal extends StatefulWidget {
  const PantallaPrincipal({super.key});

  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal> {
  final GlobalKey _claveCapturaPagina = GlobalKey();

  List<Itinerario> _itinerarios = [];
  String? _itinerarioSeleccionadoId;
  List<PrediccionPunto> _predicciones = [];
  ConfiguracionVialidad _config = const ConfiguracionVialidad();
  String _ultimaActualizacion = 'Sin datos aún';
  bool _modoOffline = false;
  bool _cargando = false;
  bool _enviandoTelegram = false;
  String _estadoEnvio = '';

  // Estado temporal para renderizar cada lámina (1 ubicación por imagen) antes de capturarla
  PrediccionPunto? _puntoLaminaCaptura;
  int _paginaCapturaActual = 1;
  int _totalPaginasCaptura = 1;

  String _telegramToken = '';
  String _telegramChatId = '';

  @override
  void initState() {
    super.initState();
    _inicializarDatos();
  }

  Itinerario? get _itinerarioActual {
    if (_itinerarios.isEmpty) return null;
    return _itinerarios.firstWhere(
      (it) => it.id == _itinerarioSeleccionadoId,
      orElse: () => _itinerarios.first,
    );
  }

  String _limpiarError(Object e) {
    return e.toString().replaceFirst('Exception: ', '');
  }

  String _formatearHora(int hora) {
    return '${hora.toString().padLeft(2, '0')}:00';
  }

  String _extraerHoraCorta(String fechaHumana) {
    if (fechaHumana.contains('a las ')) {
      return fechaHumana.split('a las ').last.trim();
    }
    if (fechaHumana.contains(' ')) {
      return fechaHumana.split(' ').last.trim();
    }
    return fechaHumana;
  }

  Future<void> _inicializarDatos() async {
    final prefs = await SharedPreferences.getInstance();
    _telegramToken = prefs.getString('tg_token') ?? '';
    _telegramChatId = prefs.getString('tg_chat_id') ?? '';

    final rawConfig = prefs.getString('config_vialidad_v3');
    if (rawConfig != null) {
      try {
        _config = ConfiguracionVialidad.fromJson(
          jsonDecode(rawConfig) as Map<String, dynamic>,
        );
      } catch (_) {
        _config = const ConfiguracionVialidad();
      }
    }

    final rawItinerarios = prefs.getString('itinerarios_v1');
    if (rawItinerarios != null) {
      final lista = jsonDecode(rawItinerarios) as List<dynamic>;
      _itinerarios = lista
          .map((e) => Itinerario.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _itinerarios = [
        Itinerario(
          id: 'ruta_demo_1',
          nombre: 'Tramo Ejemplo (Puerto de Somosierra)',
          puntos: [
            PuntoRuta(
                nombre: 'PK 50+000 - Base Conservación',
                latitud: 40.9912,
                longitud: -3.6358),
            PuntoRuta(
                nombre: 'PK 76+500 - Viaducto Buitrago',
                latitud: 41.0021,
                longitud: -3.6214),
            PuntoRuta(
                nombre: 'PK 91+200 - Alto de Somosierra',
                latitud: 41.1325,
                longitud: -3.5819),
          ],
        ),
      ];
      await _guardarItinerarios();
    }

    _itinerarioSeleccionadoId = prefs.getString('itinerario_activo') ??
        (_itinerarios.isNotEmpty ? _itinerarios.first.id : null);

    setState(() {});
    await _consultarMeteorologia();
  }

  Future<void> _guardarItinerarios() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = jsonEncode(_itinerarios.map((e) => e.toJson()).toList());
    await prefs.setString('itinerarios_v1', jsonStr);
    if (_itinerarioSeleccionadoId != null) {
      await prefs.setString('itinerario_activo', _itinerarioSeleccionadoId!);
    }
  }

  Future<void> _guardarConfiguracion(ConfiguracionVialidad nuevaConfig) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'config_vialidad_v3', jsonEncode(nuevaConfig.toJson()));
    setState(() => _config = nuevaConfig);
    await _consultarMeteorologia();
  }

  Future<void> _consultarMeteorologia() async {
    final actual = _itinerarioActual;
    if (actual == null || actual.puntos.isEmpty) {
      setState(() => _predicciones = []);
      return;
    }

    setState(() {
      _cargando = true;
      _modoOffline = false;
    });

    final prefs = await SharedPreferences.getInstance();
    final cacheKey = 'cache_clima_v4_${actual.id}';
    final cacheHoraKey = 'cache_hora_v4_${actual.id}';

    try {
      final resultados = await ServicioClima.obtenerPrediccionesPuntos(
        actual.puntos,
        _config,
      );

      final ahora = DateTime.now();
      final marcaTiempo =
          '${ahora.day.toString().padLeft(2, '0')}/${ahora.month.toString().padLeft(2, '0')}/${ahora.year} '
          'a las ${ahora.hour.toString().padLeft(2, '0')}:${ahora.minute.toString().padLeft(2, '0')} h';

      await prefs.setString(
          cacheKey, jsonEncode(resultados.map((r) => r.toJson()).toList()));
      await prefs.setString(cacheHoraKey, marcaTiempo);

      setState(() {
        _predicciones = resultados;
        _ultimaActualizacion = marcaTiempo;
        _modoOffline = false;
        _cargando = false;
      });
    } catch (e) {
      final motivo = _limpiarError(e);
      final rawCache = prefs.getString(cacheKey);
      final horaCache = prefs.getString(cacheHoraKey) ?? 'Desconocida';
      if (rawCache != null) {
        final lista = jsonDecode(rawCache) as List<dynamic>;
        setState(() {
          _predicciones = lista
              .map((item) =>
                  PrediccionPunto.fromJson(item as Map<String, dynamic>))
              .toList();
          _ultimaActualizacion = horaCache;
          _modoOffline = true;
          _cargando = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 6),
              content: Text('Modo OFFLINE (caché): $motivo'),
              backgroundColor: Colors.orange.shade800,
            ),
          );
        }
      } else {
        setState(() => _cargando = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 6),
              content: Text('No se pudieron obtener datos: $motivo'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  String _iconoAlerta(NivelAlerta nivel) {
    switch (nivel) {
      case NivelAlerta.rojo:
        return '🔴';
      case NivelAlerta.naranja:
        return '🟠';
      case NivelAlerta.amarillo:
        return '🟡';
      case NivelAlerta.verde:
        return '🟢';
    }
  }

  List<String> _generarBloquesTexto() {
    final actual = _itinerarioActual;
    if (actual == null || _predicciones.isEmpty) return [];

    PrediccionPunto masFrio = _predicciones.first;
    int rojos = 0;
    int naranjas = 0;
    int amarillos = 0;

    for (final p in _predicciones) {
      if (p.tempMinMadrugada < masFrio.tempMinMadrugada) {
        masFrio = p;
      }
      if (p.nivelAlerta == NivelAlerta.rojo) rojos++;
      if (p.nivelAlerta == NivelAlerta.naranja) naranjas++;
      if (p.nivelAlerta == NivelAlerta.amarillo) amarillos++;
    }

    final String estadoGlobal;
    if (rojos > 0) {
      estadoGlobal =
          '🔴 ALERTA CRÍTICA ($rojos ubicación${rojos > 1 ? 'es' : ''} en rojo)';
    } else if (naranjas > 0) {
      estadoGlobal =
          '🟠 RIESGO DE HELADA ($naranjas ubicación${naranjas > 1 ? 'es' : ''} en naranja)';
    } else if (amarillos > 0) {
      estadoGlobal =
          '🟡 PRECAUCIÓN ($amarillos ubicación${amarillos > 1 ? 'es' : ''} en amarillo)';
    } else {
      estadoGlobal = '🟢 Sin alertas de helada ni nieve';
    }

    const int puntosPorMensaje = 20;
    final int totalBloques = (_predicciones.length / puntosPorMensaje).ceil();
    final List<String> bloques = [];

    for (int b = 0; b < totalBloques; b++) {
      final inicio = b * puntosPorMensaje;
      final fin = (inicio + puntosPorMensaje > _predicciones.length)
          ? _predicciones.length
          : inicio + puntosPorMensaje;
      final sublista = _predicciones.sublist(inicio, fin);

      final sb = StringBuffer();
      if (b == 0) {
        sb.writeln('❄️ PARTE VIALIDAD INVERNAL');
        sb.writeln(
            '🛣️ ${actual.nombre} (${_predicciones.length} ubicaciones analizadas)');
        sb.writeln('🕒 Emisión: $_ultimaActualizacion');
        sb.writeln(
            '🌙 Franja analizada: ${_formatearHora(_config.horaInicio)} (hoy) a ${_formatearHora(_config.horaFin)} h (mañana)');
        sb.writeln(
            '🌡️ Mínima más baja: ${masFrio.tempMinMadrugada.toStringAsFixed(1)} °C en ${masFrio.punto.nombre} (${masFrio.horaFechaMin})');
        sb.writeln(estadoGlobal);
        if (totalBloques > 1) {
          sb.writeln('📄 Parte escrito (1/$totalBloques)');
        }
        sb.writeln('');
      } else {
        sb.writeln(
            '❄️ PARTE VIALIDAD INVERNAL — ${actual.nombre} (Continuación ${b + 1}/$totalBloques)\n');
      }

      for (final p in sublista) {
        final horaCorta = _extraerHoraCorta(p.horaFechaMin);
        final precip = p.nieveHoraMinCm > 0
            ? ' | Nieve: ${p.nieveHoraMinCm} cm'
            : (p.lluviaHoraMinMm > 0 ? ' | Lluvia: ${p.lluviaHoraMinMm} mm' : '');

        sb.writeln('${_iconoAlerta(p.nivelAlerta)} ${p.punto.nombre}');
        sb.writeln(
            '   • Mín: ${p.tempMinMadrugada.toStringAsFixed(1)}°C (${p.horaFechaMin}) | HR: ${p.humedadRelativaMin}% | P. Rocío: ${p.puntoRocioMin.toStringAsFixed(1)}°C');
        sb.writeln(
            '   • Prev. $horaCorta: ${p.descripcionMeteoro} | Viento: ${p.rachaVientoMin.round()} km/h$precip');
        if (p.rangoNieve != null) {
          final acum = p.nieveTotalFranjaCm > 0
              ? ' (Acum.: ${p.nieveTotalFranjaCm} cm)'
              : '';
          sb.writeln('   • ❄️ Nieve: ${p.rangoNieve}$acum');
        }
        if (p.rangoLluviaEngelante != null) {
          sb.writeln('   • 🧊 Lluvia engelante: ${p.rangoLluviaEngelante}');
        }
        if (p.rangoCencellada != null) {
          sb.writeln('   • 🌫️ Cencellada: ${p.rangoCencellada}');
        }
        if (p.rangoHeladaHumeda != null) {
          final hrTxt = p.hrMaxHeladaHumeda != null
              ? ' (HR máx. ${p.hrMaxHeladaHumeda}%)'
              : '';
          sb.writeln('   • 🥶 Helada húmeda: ${p.rangoHeladaHumeda}$hrTxt');
        }
        if (p.rangoHeladaSeca != null) {
          sb.writeln('   • ❄️ Helada seca: ${p.rangoHeladaSeca}');
        }
        if (p.rangoEscarcha != null) {
          sb.writeln('   • ⚠️ Escarcha (firme frío): ${p.rangoEscarcha}');
        }
        if (p.inicioRiesgoTexto != null) {
          sb.writeln('   • ⏰ Inicio estimado de riesgo: ${p.inicioRiesgoTexto}');
        }
      }

      bloques.add(sb.toString().trim());
    }

    return bloques;
  }

  void _mostrarSelectorEnvioTelegram() {
    if (_telegramToken.isEmpty || _telegramChatId.isEmpty) {
      _mostrarDialogoTelegram();
      return;
    }
    if (_predicciones.isEmpty) return;

    final bool hayAlertasGraves = _predicciones.any(
      (p) =>
          p.nivelAlerta == NivelAlerta.naranja ||
          p.nivelAlerta == NivelAlerta.rojo,
    );
    final int totalFotos = _predicciones.length;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enviar Parte a Telegram'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: hayAlertasGraves
                    ? const Color(0xFFFFF3E0)
                    : const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: hayAlertasGraves
                      ? const Color(0xFFEF6C00)
                      : const Color(0xFF2E7D32),
                ),
              ),
              child: Text(
                hayAlertasGraves
                    ? '⚠️ Se han detectado alertas Naranja o Roja. Se recomienda enviar Fotos + Texto para mayor claridad.'
                    : '🟢 Sin alertas graves en el recorrido. Para noches tranquilas suele bastar con enviar Solo Texto.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: hayAlertasGraves
                      ? const Color(0xFFE65100)
                      : const Color(0xFF1B5E20),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (hayAlertasGraves) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0088CC),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _ejecutarEnvioTelegram(incluirFotos: true);
                },
                icon: const Icon(Icons.collections),
                label: Text('Enviar Fotos ($totalFotos) + Texto (Recomendado)'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _ejecutarEnvioTelegram(incluirFotos: false);
                },
                icon: const Icon(Icons.description_outlined),
                label: const Text('Enviar SOLO Texto'),
              ),
            ] else ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2E7D32),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _ejecutarEnvioTelegram(incluirFotos: false);
                },
                icon: const Icon(Icons.description_outlined),
                label: const Text('Enviar SOLO Texto (Recomendado)'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _ejecutarEnvioTelegram(incluirFotos: true);
                },
                icon: const Icon(Icons.collections),
                label: Text('Enviar Fotos ($totalFotos) + Texto'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }

  Future<void> _ejecutarEnvioTelegram({required bool incluirFotos}) async {
    final totalPags = _predicciones.length;

    setState(() {
      _enviandoTelegram = true;
      _estadoEnvio = incluirFotos
          ? 'Preparando imágenes (1/$totalPags)...'
          : 'Preparando parte escrito...';
    });

    try {
      final List<Uint8List> imagenesGeneradas = [];

      if (incluirFotos) {
        for (int i = 0; i < totalPags; i++) {
          setState(() {
            _puntoLaminaCaptura = _predicciones[i];
            _paginaCapturaActual = i + 1;
            _totalPaginasCaptura = totalPags;
            _estadoEnvio = 'Generando imagen ${i + 1} de $totalPags...';
          });

          await Future.delayed(const Duration(milliseconds: 120));
          await WidgetsBinding.instance.endOfFrame;

          final boundary = _claveCapturaPagina.currentContext!
              .findRenderObject() as RenderRepaintBoundary;
          final ui.Image imagen = await boundary.toImage(pixelRatio: 2.5);
          final ByteData? byteData =
              await imagen.toByteData(format: ui.ImageByteFormat.png);
          imagenesGeneradas.add(byteData!.buffer.asUint8List());
        }
      }

      final bloquesTexto = _generarBloquesTexto();

      await ServicioTelegram.enviarParteCompleto(
        token: _telegramToken,
        chatId: _telegramChatId,
        imagenesPng: imagenesGeneradas,
        bloquesTexto: bloquesTexto,
        onProgreso: (msg) {
          if (mounted) setState(() => _estadoEnvio = msg);
        },
      );

      if (mounted) {
        final resumenEnvio = incluirFotos
            ? '$totalPags imagen(es) + ${bloquesTexto.length} mensaje(s) de texto'
            : '${bloquesTexto.length} mensaje(s) de texto (sin imágenes)';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Parte enviado: $resumenEnvio'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('❌ ${_limpiarError(e)}'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _enviandoTelegram = false;
          _estadoEnvio = '';
        });
      }
    }
  }

  void _mostrarAyudaTelegram() {
    const urlApi = 'https://api.telegram.org/bot<TU_TOKEN>/getUpdates';
    const urlVideo = 'https://www.youtube.com/watch?v=9Cy1ELn4Zts&t=100s';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cómo configurar el Bot de Telegram'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '¿Qué es esto y para qué sirve?',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 4),
              const Text(
                'Para que la aplicación pueda enviar los partes a un chat o grupo de Telegram, necesita un emisario automático propio (un Bot) y el identificador del chat destino (Chat ID).',
                style: TextStyle(fontSize: 13),
              ),
              const Divider(height: 20),
              const Text(
                'Crear el bot y obtener el token con @BotFather',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 6),
              const Text(
                '1. Abre Telegram y busca @BotFather (asegúrate de que tenga la insignia de verificación oficial).\n'
                '2. Pulsa Iniciar o envía /newbot.\n'
                '3. Escribe el nombre visible que tendrá el bot.\n'
                '4. Escribe un nombre de usuario único sin espacios que termine en bot o _bot (por ejemplo, mi_aviso_bot).\n'
                '5. Copia y guarda el HTTP API token que entrega. Es un código alfanumérico muy largo. Si se pierde más adelante, entra en @BotFather, envía /mybots, elige el bot y pulsa API Token.',
                style: TextStyle(fontSize: 13),
              ),
              const Divider(height: 20),
              const Text(
                'Obtener el chat_id',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 4),
              const Text(
                'El chat_id identifica el chat (usuario, grupo o canal) al que el bot enviará los mensajes. También es necesario introducirlo en la aplicación.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 6),
              const Text(
                '1. Abre el chat del nuevo bot en Telegram y pulsa Iniciar (o envíale un mensaje como hola). Este paso es imprescindible para activar el bot.\n'
                '2. Abre en el navegador esta URL sustituyendo la parte en rojo por el token real:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F7FA),
                  border: Border.all(color: Colors.black26),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: const TextSpan(
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.black,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w600,
                        ),
                        children: [
                          TextSpan(text: 'https://api.telegram.org/bot'),
                          TextSpan(
                            text: '<TU_TOKEN>',
                            style: TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextSpan(text: '/getUpdates'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () {
                          Clipboard.setData(const ClipboardData(text: urlApi));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('URL copiada al portapapeles'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('Copiar URL',
                            style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '3. Busca en la respuesta JSON el campo "chat" y copia el valor numérico de "id" (por ejemplo, 123456789 para un chat privado, o un número negativo como -1001234567890 para un grupo o canal).\n'
                '4. Si la lista "result" aparece vacía ([]), envía otro mensaje al bot y recarga la URL.',
                style: TextStyle(fontSize: 13),
              ),
              const Divider(height: 20),
              const Text(
                'Vídeo explicativo:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 4),
              const SelectableText(
                urlVideo,
                style: TextStyle(fontSize: 12.5, color: Color(0xFF0088CC)),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () {
                    Clipboard.setData(const ClipboardData(text: urlVideo));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content:
                            Text('Enlace del vídeo copiado al portapapeles'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('Copiar enlace del vídeo',
                      style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogoTelegram() {
    final tokenCtrl = TextEditingController(text: _telegramToken);
    final chatCtrl = TextEditingController(text: _telegramChatId);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Expanded(
              child: Text('Configurar Bot de Telegram',
                  style: TextStyle(fontSize: 18)),
            ),
            IconButton(
              tooltip: 'Ayuda paso a paso',
              icon: const Icon(Icons.help_outline, color: Color(0xFF0088CC)),
              onPressed: _mostrarAyudaTelegram,
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Las claves se guardan únicamente en la memoria local del dispositivo. Pulsa el icono (?) arriba para ver la guía paso a paso.',
                style: TextStyle(fontSize: 12.5, color: Colors.black54),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: tokenCtrl,
                decoration: const InputDecoration(
                  labelText: 'Bot Token',
                  hintText: '123456789:ABCdefGhIJK...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: chatCtrl,
                keyboardType: TextInputType.text,
                decoration: const InputDecoration(
                  labelText: 'Chat ID destino',
                  hintText: '987654321 o -100...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('tg_token', tokenCtrl.text.trim());
              await prefs.setString('tg_chat_id', chatCtrl.text.trim());
              setState(() {
                _telegramToken = tokenCtrl.text.trim();
                _telegramChatId = chatCtrl.text.trim();
              });
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> _abrirGestorItinerarios() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PantallaGestorItinerarios(
          itinerarios: _itinerarios,
          telegramToken: _telegramToken,
          telegramChatId: _telegramChatId,
          onGuardar: (listaActualizada, seleccionadoId) async {
            _itinerarios = listaActualizada;
            _itinerarioSeleccionadoId = seleccionadoId;
            await _guardarItinerarios();
            setState(() {});
            await _consultarMeteorologia();
          },
        ),
      ),
    );
  }

  void _abrirAyuda() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PantallaAyuda()),
    );
  }

  void _abrirConfiguracion() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PantallaConfiguracion(
          configActual: _config,
          onAbrirItinerarios: _abrirGestorItinerarios,
          onAbrirTelegram: _mostrarDialogoTelegram,
          onAbrirAyuda: _abrirAyuda,
          onGuardarConfig: _guardarConfiguracion,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actual = _itinerarioActual;
    final textoFranja =
        'Franja: ${_formatearHora(_config.horaInicio)} (hoy) → ${_formatearHora(_config.horaFin)} h (mañana)';

    return Stack(
      children: [
        // Capa oculta de ancho fijo (420 px) para capturar láminas (1 ubicación por imagen)
        Positioned(
          left: 0,
          top: 0,
          width: 420,
          child: Material(
            color: const Color(0xFFF0F4F8),
            child: RepaintBoundary(
              key: _claveCapturaPagina,
              child: _LaminaInfografiaExportable(
                nombreItinerario: actual?.nombre ?? 'Sin ruta',
                ultimaActualizacion: _ultimaActualizacion,
                textoFranja: textoFranja,
                modoOffline: _modoOffline,
                punto: _puntoLaminaCaptura,
                paginaActual: _paginaCapturaActual,
                totalPaginas: _totalPaginasCaptura,
                umbralHrHumeda: _config.umbralHrHumeda,
              ),
            ),
          ),
        ),

        // Interfaz principal visible
        Scaffold(
          backgroundColor: const Color(0xFFF0F4F8),
          appBar: AppBar(
            backgroundColor: const Color(0xFF0F2942),
            foregroundColor: Colors.white,
            title: const Text('Vialidad Invernal',
                style: TextStyle(fontWeight: FontWeight.bold)),
            actions: [
              IconButton(
                tooltip: 'Actualizar previsión',
                icon: const Icon(Icons.refresh),
                onPressed: _cargando ? null : _consultarMeteorologia,
              ),
              IconButton(
                tooltip: 'Ayuda y Acerca de',
                icon: const Icon(Icons.help_outline),
                onPressed: _abrirAyuda,
              ),
              IconButton(
                tooltip: 'Configuración',
                icon: const Icon(Icons.settings),
                onPressed: _abrirConfiguracion,
              ),
            ],
          ),
          body: Column(
            children: [
              // Selector superior de sector / itinerario
              Container(
                color: const Color(0xFF173B5E),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    const Icon(Icons.route, color: Colors.white70, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _itinerarios.isEmpty
                          ? const Text('Sin itinerarios',
                              style: TextStyle(color: Colors.white))
                          : DropdownButton<String>(
                              value: actual?.id,
                              isExpanded: true,
                              dropdownColor: const Color(0xFF0F2942),
                              underline: const SizedBox(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                              items: _itinerarios
                                  .map((it) => DropdownMenuItem(
                                      value: it.id, child: Text(it.nombre)))
                                  .toList(),
                              onChanged: (nuevoId) async {
                                if (nuevoId != null) {
                                  setState(
                                      () => _itinerarioSeleccionadoId = nuevoId);
                                  await _guardarItinerarios();
                                  await _consultarMeteorologia();
                                }
                              },
                            ),
                    ),
                  ],
                ),
              ),

              // Vista previa en pantalla completa
              Expanded(
                child: _cargando
                    ? const Center(child: CircularProgressIndicator())
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _CabeceraCompletaInfografia(
                              nombreItinerario:
                                  actual?.nombre ?? 'Sin ruta seleccionada',
                              ultimaActualizacion: _ultimaActualizacion,
                              textoFranja: textoFranja,
                              modoOffline: _modoOffline,
                              textoPaginacion: _predicciones.isEmpty
                                  ? null
                                  : '${_predicciones.length} ubic. • ${_predicciones.length} lámina(s)',
                            ),
                            const SizedBox(height: 10),
                            if (_predicciones.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'Accede a Configuración (⚙️) para gestionar itinerarios y añadir ubicaciones.',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ..._predicciones.map(
                              (pred) => _TarjetaPuntoClima(
                                prediccion: pred,
                                umbralHrHumeda: _config.umbralHrHumeda,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),

              // Botón inferior de envío a Telegram
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0088CC),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: (_cargando ||
                              _enviandoTelegram ||
                              _predicciones.isEmpty)
                          ? null
                          : _mostrarSelectorEnvioTelegram,
                      icon: _enviandoTelegram
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.send),
                      label: Text(
                        _enviandoTelegram
                            ? _estadoEnvio
                            : 'Enviar Parte a Telegram',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CabeceraCompletaInfografia extends StatelessWidget {
  final String nombreItinerario;
  final String ultimaActualizacion;
  final String textoFranja;
  final bool modoOffline;
  final String? textoPaginacion;

  const _CabeceraCompletaInfografia({
    required this.nombreItinerario,
    required this.ultimaActualizacion,
    required this.textoFranja,
    required this.modoOffline,
    this.textoPaginacion,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F2942),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(
                child: Text(
                  '❄️ PARTE DE VIALIDAD INVERNAL',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              if (modoOffline)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.orange,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'OFFLINE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else if (textoPaginacion != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E4973),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    textoPaginacion!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            nombreItinerario,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 2),
          Text(
            'Actualizado: $ultimaActualizacion',
            style: const TextStyle(color: Colors.white60, fontSize: 11),
          ),
          Text(
            textoFranja,
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _LaminaInfografiaExportable extends StatelessWidget {
  final String nombreItinerario;
  final String ultimaActualizacion;
  final String textoFranja;
  final bool modoOffline;
  final PrediccionPunto? punto;
  final int paginaActual;
  final int totalPaginas;
  final int umbralHrHumeda;

  const _LaminaInfografiaExportable({
    required this.nombreItinerario,
    required this.ultimaActualizacion,
    required this.textoFranja,
    required this.modoOffline,
    required this.punto,
    required this.paginaActual,
    required this.totalPaginas,
    required this.umbralHrHumeda,
  });

  @override
  Widget build(BuildContext context) {
    final bool esPrimeraPagina = paginaActual == 1;

    return Container(
      color: const Color(0xFFF0F4F8),
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (esPrimeraPagina) ...[
            _CabeceraCompletaInfografia(
              nombreItinerario: nombreItinerario,
              ultimaActualizacion: ultimaActualizacion,
              textoFranja: textoFranja,
              modoOffline: modoOffline,
              textoPaginacion: 'Pág. $paginaActual/$totalPaginas',
            ),
            const SizedBox(height: 10),
          ],
          if (punto != null)
            _TarjetaPuntoClima(
              prediccion: punto!,
              umbralHrHumeda: umbralHrHumeda,
            ),
          if (!esPrimeraPagina)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0F2942),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '🛣️ $nombreItinerario',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Pág. $paginaActual/$totalPaginas',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TarjetaPuntoClima extends StatelessWidget {
  final PrediccionPunto prediccion;
  final int umbralHrHumeda;

  const _TarjetaPuntoClima({
    required this.prediccion,
    this.umbralHrHumeda = 85,
  });

  String _extraerHora(String fechaHumana) {
    if (fechaHumana.contains('a las ')) {
      return fechaHumana.split('a las ').last.trim();
    }
    return fechaHumana;
  }

  @override
  Widget build(BuildContext context) {
    final Color colorBorde;
    final Color colorFondoEtiqueta;
    final Color colorTextoEtiqueta;
    final String textoAlerta;

    switch (prediccion.nivelAlerta) {
      case NivelAlerta.rojo:
        colorBorde = const Color(0xFFD32F2F);
        colorFondoEtiqueta = const Color(0xFFFFEBEE);
        colorTextoEtiqueta = const Color(0xFFB71C1C);
        textoAlerta = 'ALERTA CRÍTICA / NIEVE';
        break;
      case NivelAlerta.naranja:
        colorBorde = const Color(0xFFEF6C00);
        colorFondoEtiqueta = const Color(0xFFFFF3E0);
        colorTextoEtiqueta = const Color(0xFFE65100);
        textoAlerta = 'RIESGO HELADA';
        break;
      case NivelAlerta.amarillo:
        colorBorde = const Color(0xFFFBC02D);
        colorFondoEtiqueta = const Color(0xFFFFFDE7);
        colorTextoEtiqueta = const Color(0xFF827717);
        textoAlerta = 'PRECAUCIÓN';
        break;
      case NivelAlerta.verde:
        colorBorde = const Color(0xFF2E7D32);
        colorFondoEtiqueta = const Color(0xFFE8F5E9);
        colorTextoEtiqueta = const Color(0xFF1B5E20);
        textoAlerta = 'NORMAL';
        break;
    }

    final horaCortaMin = _extraerHora(prediccion.horaFechaMin);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: colorBorde, width: 6)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x12000000), blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Título y etiqueta de alerta
          Row(
            children: [
              Expanded(
                child: Text(
                  prediccion.punto.nombre,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15.5),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colorFondoEtiqueta,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  textoAlerta,
                  style: TextStyle(
                    color: colorTextoEtiqueta,
                    fontWeight: FontWeight.bold,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 14),

          // Bloque térmico principal: Mínima, Humedad (HR) y Punto de Rocío
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MÍNIMA MADRUGADA',
                      style: TextStyle(
                          fontSize: 9.5,
                          color: Colors.black54,
                          fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${prediccion.tempMinMadrugada.toStringAsFixed(1)} °C',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: prediccion.nivelAlerta == NivelAlerta.verde
                            ? const Color(0xFF0F2942)
                            : colorTextoEtiqueta,
                      ),
                    ),
                    Text(
                      prediccion.horaFechaMin,
                      style:
                          const TextStyle(fontSize: 10.5, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'HUMEDAD (HR)',
                      style: TextStyle(
                          fontSize: 9.5,
                          color: Colors.black54,
                          fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${prediccion.humedadRelativaMin}%',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F2942),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'P. ROCÍO',
                      style: TextStyle(
                          fontSize: 9.5,
                          color: Colors.black54,
                          fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${prediccion.puntoRocioMin.toStringAsFixed(1)} °C',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F2942),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Previsión en la hora mínima
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F9FC),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PREVISIÓN EN HORA MÍNIMA ($horaCortaMin):',
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.black45,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        '☁️ ${prediccion.descripcionMeteoro}',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '💨 ${prediccion.rachaVientoMin.round()} km/h  '
                      '${prediccion.nieveHoraMinCm > 0 ? "❄️ ${prediccion.nieveHoraMinCm} cm" : "💧 ${prediccion.lluviaHoraMinMm} mm"}',
                      style:
                          const TextStyle(fontSize: 12, color: Colors.black87),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Minigráfica técnica nocturna
          if (prediccion.datosHorarios.length >= 2) ...[
            const SizedBox(height: 10),
            GraficaClimaNocturno(
              datos: prediccion.datosHorarios,
              umbralHrHumeda: umbralHrHumeda,
            ),
          ],

          // Cronograma de riesgos en la franja
          if (prediccion.tieneAlgunRiesgo) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: prediccion.tieneFenomenosCriticos
                    ? const Color(0xFFFFEBEE)
                    : const Color(0xFFF5F8FB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: prediccion.tieneFenomenosCriticos
                      ? const Color(0xFFEF9A9A)
                      : const Color(0xFFDDE5ED),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (prediccion.rangoNieve != null)
                    _LineaRiesgo(
                      texto:
                          '❄️ Nieve: ${prediccion.rangoNieve}${prediccion.nieveTotalFranjaCm > 0 ? " (Acum.: ${prediccion.nieveTotalFranjaCm} cm)" : ""}',
                      critico: true,
                    ),
                  if (prediccion.rangoLluviaEngelante != null)
                    _LineaRiesgo(
                      texto:
                          '🧊 Lluvia engelante: ${prediccion.rangoLluviaEngelante}',
                      critico: true,
                    ),
                  if (prediccion.rangoCencellada != null)
                    _LineaRiesgo(
                      texto: '🌫️ Cencellada: ${prediccion.rangoCencellada}',
                      critico: true,
                    ),
                  if (prediccion.rangoHeladaHumeda != null)
                    _LineaRiesgo(
                      texto:
                          '🥶 Helada húmeda: ${prediccion.rangoHeladaHumeda}${prediccion.hrMaxHeladaHumeda != null ? " (HR máx. ${prediccion.hrMaxHeladaHumeda}%)" : ""}',
                      critico: false,
                    ),
                  if (prediccion.rangoHeladaSeca != null)
                    _LineaRiesgo(
                      texto: '❄️ Helada seca: ${prediccion.rangoHeladaSeca}',
                      critico: false,
                    ),
                  if (prediccion.rangoEscarcha != null)
                    _LineaRiesgo(
                      texto:
                          '⚠️ Escarcha (firme frío): ${prediccion.rangoEscarcha}',
                      critico: false,
                    ),
                ],
              ),
            ),
          ],

          // Pie destacado: Inicio estimado de riesgo
          if (prediccion.inicioRiesgoTexto != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3E0),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFFCC80)),
              ),
              child: Text(
                '⏰ Inicio estimado de riesgo: ${prediccion.inicioRiesgoTexto}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFBF360C),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LineaRiesgo extends StatelessWidget {
  final String texto;
  final bool critico;

  const _LineaRiesgo({required this.texto, required this.critico});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: critico ? FontWeight.bold : FontWeight.w600,
          color: critico ? const Color(0xFFB71C1C) : const Color(0xFF263238),
        ),
      ),
    );
  }
}

// ============================================================================
// PANTALLA DE CONFIGURACIÓN (MENÚ ENGRANAJE)
// ============================================================================
class PantallaConfiguracion extends StatefulWidget {
  final ConfiguracionVialidad configActual;
  final Future<void> Function() onAbrirItinerarios;
  final VoidCallback onAbrirTelegram;
  final VoidCallback onAbrirAyuda;
  final Future<void> Function(ConfiguracionVialidad) onGuardarConfig;

  const PantallaConfiguracion({
    super.key,
    required this.configActual,
    required this.onAbrirItinerarios,
    required this.onAbrirTelegram,
    required this.onAbrirAyuda,
    required this.onGuardarConfig,
  });

  @override
  State<PantallaConfiguracion> createState() => _PantallaConfiguracionState();
}

class _PantallaConfiguracionState extends State<PantallaConfiguracion> {
  late int _horaInicio;
  late int _horaFin;
  late TextEditingController _verdeAmarilloCtrl;
  late TextEditingController _amarilloNaranjaCtrl;
  late TextEditingController _naranjaRojoCtrl;

  // Nuevos parámetros v4.0
  late TextEditingController _hrHumedaCtrl;
  late TextEditingController _tempSupEscarchaCtrl;
  late TextEditingController _tempInfHeladaSecaCtrl;
  late TextEditingController _margenRocioCtrl;
  late TextEditingController _lluviaPreviaCtrl;

  @override
  void initState() {
    super.initState();
    _horaInicio = widget.configActual.horaInicio;
    _horaFin = widget.configActual.horaFin;
    _verdeAmarilloCtrl = TextEditingController(
        text: widget.configActual.umbralVerdeAmarillo.toStringAsFixed(1));
    _amarilloNaranjaCtrl = TextEditingController(
        text: widget.configActual.umbralAmarilloNaranja.toStringAsFixed(1));
    _naranjaRojoCtrl = TextEditingController(
        text: widget.configActual.umbralNaranjaRojo.toStringAsFixed(1));

    _hrHumedaCtrl = TextEditingController(
        text: widget.configActual.umbralHrHumeda.toString());
    _tempSupEscarchaCtrl = TextEditingController(
        text: widget.configActual.tempSupEscarcha.toStringAsFixed(1));
    _tempInfHeladaSecaCtrl = TextEditingController(
        text: widget.configActual.tempInfHeladaSeca.toStringAsFixed(1));
    _margenRocioCtrl = TextEditingController(
        text: widget.configActual.margenPuntoRocio.toStringAsFixed(1));
    _lluviaPreviaCtrl = TextEditingController(
        text: widget.configActual.lluviaPreviaMm.toStringAsFixed(1));
  }

  @override
  void dispose() {
    _verdeAmarilloCtrl.dispose();
    _amarilloNaranjaCtrl.dispose();
    _naranjaRojoCtrl.dispose();
    _hrHumedaCtrl.dispose();
    _tempSupEscarchaCtrl.dispose();
    _tempInfHeladaSecaCtrl.dispose();
    _margenRocioCtrl.dispose();
    _lluviaPreviaCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardarParametros() async {
    final va =
        double.tryParse(_verdeAmarilloCtrl.text.replaceAll(',', '.').trim());
    final an =
        double.tryParse(_amarilloNaranjaCtrl.text.replaceAll(',', '.').trim());
    final nr =
        double.tryParse(_naranjaRojoCtrl.text.replaceAll(',', '.').trim());

    final hrHum = int.tryParse(_hrHumedaCtrl.text.trim());
    final tSup =
        double.tryParse(_tempSupEscarchaCtrl.text.replaceAll(',', '.').trim());
    final tInf = double.tryParse(
        _tempInfHeladaSecaCtrl.text.replaceAll(',', '.').trim());
    final margenRocio =
        double.tryParse(_margenRocioCtrl.text.replaceAll(',', '.').trim());
    final lluviaPrev =
        double.tryParse(_lluviaPreviaCtrl.text.replaceAll(',', '.').trim());

    if (va == null ||
        an == null ||
        nr == null ||
        hrHum == null ||
        tSup == null ||
        tInf == null ||
        margenRocio == null ||
        lluviaPrev == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Introduce valores numéricos válidos en todos los campos.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!(va > an && an > nr)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Los umbrales del semáforo deben ir en orden descendente (Verde/Amarillo > Amarillo/Naranja > Naranja/Rojo).'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (hrHum < 1 || hrHum > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El límite de HR debe estar entre 1 y 100%.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (tSup < tInf) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'La temperatura superior de escarcha debe ser mayor o igual que la de helada seca.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final nuevaConfig = ConfiguracionVialidad(
      horaInicio: _horaInicio,
      horaFin: _horaFin,
      umbralVerdeAmarillo: va,
      umbralAmarilloNaranja: an,
      umbralNaranjaRojo: nr,
      umbralHrHumeda: hrHum,
      tempSupEscarcha: tSup,
      tempInfHeladaSeca: tInf,
      margenPuntoRocio: margenRocio,
      lluviaPreviaMm: lluviaPrev,
    );

    await widget.onGuardarConfig(nuevaConfig);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Parámetros guardados y previsión actualizada'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    }
  }

  void _restaurarPorDefecto() {
    setState(() {
      _horaInicio = 22;
      _horaFin = 9;
      _verdeAmarilloCtrl.text = '2.0';
      _amarilloNaranjaCtrl.text = '0.0';
      _naranjaRojoCtrl.text = '-5.0';
      _hrHumedaCtrl.text = '85';
      _tempSupEscarchaCtrl.text = '2.0';
      _tempInfHeladaSecaCtrl.text = '0.0';
      _margenRocioCtrl.text = '1.0';
      _lluviaPreviaCtrl.text = '0.5';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F4F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F2942),
        foregroundColor: Colors.white,
        title: const Text('Configuración'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.edit_road, color: Color(0xFF0F2942)),
                  title: const Text('Itinerarios y Ubicaciones',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                      'Crear sectores, reordenar e importar/exportar archivos'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: widget.onAbrirItinerarios,
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.send_to_mobile, color: Color(0xFF0088CC)),
                  title: const Text('Configurar Bot de Telegram',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                      'Introducir Token, Chat ID y consultar guía de activación'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: widget.onAbrirTelegram,
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.help_outline, color: Color(0xFF0F2942)),
                  title: const Text('Ayuda y Acerca de',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                      'Funcionamiento, fuente de datos y licencia abierta'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: widget.onAbrirAyuda,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Franja horaria nocturna y de madrugada',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'La primera hora corresponde al día en curso (tarde-noche) y la segunda a la mañana del día siguiente oficial. Se analizará el tramo continuo entre ambas.',
                    style: TextStyle(fontSize: 12.5, color: Colors.black54),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _horaInicio,
                          decoration: const InputDecoration(
                            labelText: 'Inicio (Hoy)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: List.generate(12, (i) => i + 12)
                              .map((h) => DropdownMenuItem(
                                    value: h,
                                    child: Text(
                                        '${h.toString().padLeft(2, '0')}:00 h'),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _horaInicio = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _horaFin,
                          decoration: const InputDecoration(
                            labelText: 'Fin (Mañana)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: List.generate(16, (i) => i)
                              .map((h) => DropdownMenuItem(
                                    value: h,
                                    child: Text(
                                        '${h.toString().padLeft(2, '0')}:00 h'),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _horaFin = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 28),
                  const Text(
                    'Umbrales del semáforo de temperaturas (°C)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Define las tres temperaturas frontera. La nieve, la lluvia engelante y la cencellada en cualquier hora de la franja forzarán siempre el nivel Rojo.',
                    style: TextStyle(fontSize: 12.5, color: Colors.black54),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _verdeAmarilloCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration: const InputDecoration(
                      labelText: '🟢 / 🟡 Frontera Verde a Amarillo (°C)',
                      helperText: 'Por encima de este valor será Verde',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _amarilloNaranjaCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration: const InputDecoration(
                      labelText: '🟡 / 🟠 Frontera Amarillo a Naranja (°C)',
                      helperText:
                          'Por encima será Amarillo; igual o inferior será Naranja',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _naranjaRojoCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration: const InputDecoration(
                      labelText: '🟠 / 🔴 Frontera Naranja a Rojo (°C)',
                      helperText: 'Por debajo de este valor será Rojo',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const Divider(height: 28),
                  const Text(
                    'Parámetros de helada, escarcha y calzada mojada',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Criterios técnicos para detectar ventanas de helada húmeda, helada seca y escarcha por irradiación.',
                    style: TextStyle(fontSize: 12.5, color: Colors.black54),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _hrHumedaCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Límite HR helada húmeda / seca (%)',
                      helperText:
                          '≥ este valor = húmeda; < este valor = seca (defecto: 85)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _tempSupEscarchaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          decoration: const InputDecoration(
                            labelText: 'T. sup. escarcha (°C)',
                            helperText: 'Defecto: 2.0',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _tempInfHeladaSecaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          decoration: const InputDecoration(
                            labelText: 'T. helada seca (°C)',
                            helperText: 'Defecto: 0.0',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _margenRocioCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: false),
                          decoration: const InputDecoration(
                            labelText: 'Tª - P. Rocío ≤ (°C)',
                            helperText: 'Defecto: 1.0',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _lluviaPreviaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: false),
                          decoration: const InputDecoration(
                            labelText: 'Lluvia previa (mm)',
                            helperText: 'Calzada mojada (0.5)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: _restaurarPorDefecto,
                        child: const Text('Restaurar'),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0F2942),
                          ),
                          onPressed: _guardarParametros,
                          icon: const Icon(Icons.save),
                          label: const Text('Guardar parámetros'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// PANTALLA DE GESTIÓN DE ITINERARIOS, REORDENACIÓN E IMPORTAR / EXPORTAR
// ============================================================================
class PantallaGestorItinerarios extends StatefulWidget {
  final List<Itinerario> itinerarios;
  final String telegramToken;
  final String telegramChatId;
  final Future<void> Function(List<Itinerario>, String?) onGuardar;

  const PantallaGestorItinerarios({
    super.key,
    required this.itinerarios,
    required this.telegramToken,
    required this.telegramChatId,
    required this.onGuardar,
  });

  @override
  State<PantallaGestorItinerarios> createState() =>
      _PantallaGestorItinerariosState();
}

class _PantallaGestorItinerariosState extends State<PantallaGestorItinerarios> {
  late List<Itinerario> _lista;
  int _indiceActivo = 0;

  @override
  void initState() {
    super.initState();
    _lista = widget.itinerarios
        .map((it) => Itinerario(
            id: it.id, nombre: it.nombre, puntos: List.from(it.puntos)))
        .toList();
  }

  String _generarNombreUnico(String nombreBase) {
    final limpio = nombreBase.trim().isEmpty
        ? 'Itinerario importado'
        : nombreBase.trim();
    final existentes = _lista.map((e) => e.nombre.toLowerCase()).toSet();
    if (!existentes.contains(limpio.toLowerCase())) {
      return limpio;
    }
    int contador = 2;
    while (existentes.contains('$limpio [$contador]'.toLowerCase())) {
      contador++;
    }
    return '$limpio [$contador]';
  }

  void _crearNuevoItinerario() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuevo Itinerario'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Nombre de la carretera o sector',
            hintText: 'Ej: Sector AB-01',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                setState(() {
                  _lista.add(Itinerario(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    nombre: _generarNombreUnico(ctrl.text),
                    puntos: [],
                  ));
                  _indiceActivo = _lista.length - 1;
                });
                Navigator.pop(ctx);
              }
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmarEliminarItinerario() async {
    if (_lista.isEmpty) return;
    final actual = _lista[_indiceActivo];

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar itinerario'),
        content: Text(
            '¿Seguro que deseas eliminar «${actual.nombre}» y todas sus ubicaciones?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      setState(() {
        _lista.removeAt(_indiceActivo);
        _indiceActivo = 0;
      });
    }
  }

  Future<void> _confirmarEliminarPunto(int index) async {
    final actual = _lista[_indiceActivo];
    final punto = actual.puntos[index];

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar ubicación'),
        content: Text('¿Deseas eliminar «${punto.nombre}» del itinerario?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      setState(() {
        actual.puntos.removeAt(index);
      });
    }
  }

  void _moverPunto(int index, int delta) {
    final puntos = _lista[_indiceActivo].puntos;
    final nuevoIndex = index + delta;
    if (nuevoIndex < 0 || nuevoIndex >= puntos.length) return;
    setState(() {
      final item = puntos.removeAt(index);
      puntos.insert(nuevoIndex, item);
    });
  }

  Future<void> _importarArchivo() async {
    try {
      final archivos = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json', 'csv', 'txt'],
      );

      if (archivos.isEmpty) return;

      final archivo = archivos.single;
      final String? rutaArchivo = archivo.path;
      if (rutaArchivo == null || rutaArchivo.isEmpty) {
        throw Exception('No se pudo obtener la ruta del archivo.');
      }
      final Uint8List bytes = await File(rutaArchivo).readAsBytes();

      final contenido = utf8.decode(bytes, allowMalformed: true).trim();
      final nombreArchivoSinExt = archivo.name.replaceAll(
          RegExp(r'\.(json|csv|txt)$', caseSensitive: false), '');
      final ext = (archivo.extension ?? '').toLowerCase();

      int importados = 0;

      if (ext == 'json' ||
          contenido.startsWith('{') ||
          contenido.startsWith('[')) {
        final decoded = jsonDecode(contenido);
        final List<Itinerario> nuevos = [];

        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              nuevos.add(Itinerario.fromJson(item));
            }
          }
        } else if (decoded is Map<String, dynamic>) {
          if (decoded['itinerarios'] is List) {
            for (final item in decoded['itinerarios'] as List) {
              if (item is Map<String, dynamic>) {
                nuevos.add(Itinerario.fromJson(item));
              }
            }
          } else {
            nuevos.add(Itinerario.fromJson(decoded));
          }
        }

        if (nuevos.isEmpty) {
          throw Exception('El archivo JSON no contiene itinerarios válidos.');
        }

        setState(() {
          for (final it in nuevos) {
            final nombreFinal = _generarNombreUnico(it.nombre);
            _lista.add(Itinerario(
              id: '${DateTime.now().millisecondsSinceEpoch}_$importados',
              nombre: nombreFinal,
              puntos: it.puntos,
            ));
            importados++;
          }
          _indiceActivo = _lista.length - 1;
        });
      } else {
        final puntos = Itinerario.parsearPuntosDesdeTexto(contenido);
        if (puntos.isEmpty) {
          throw Exception(
              'No se encontraron coordenadas válidas (formato esperado: Nombre;Latitud;Longitud).');
        }

        final nombreFinal = _generarNombreUnico(nombreArchivoSinExt);
        setState(() {
          _lista.add(Itinerario(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            nombre: nombreFinal,
            puntos: puntos,
          ));
          _indiceActivo = _lista.length - 1;
          importados = 1;
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '✅ Importado correctamente ($importados itinerario${importados > 1 ? 's' : ''}). Pulsa GUARDAR para confirmar.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error al importar: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _opcionRadio({
    required bool seleccionado,
    required String titulo,
    String? subtitulo,
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        seleccionado
            ? Icons.radio_button_checked
            : Icons.radio_button_unchecked,
        color: seleccionado ? const Color(0xFF0F2942) : Colors.black45,
      ),
      title: Text(titulo, style: const TextStyle(fontSize: 13.5)),
      subtitle: subtitulo != null
          ? Text(subtitulo, style: const TextStyle(fontSize: 12))
          : null,
      onTap: onTap,
    );
  }

  void _mostrarMenuExportar() {
    if (_lista.isEmpty) return;
    final actual = _lista[_indiceActivo];

    String tipoExportacion = 'actual_csv';
    String destino = 'local';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Exportar Itinerarios'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('1. Qué exportar:',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                _opcionRadio(
                  seleccionado: tipoExportacion == 'actual_csv',
                  titulo: 'Itinerario actual en CSV («${actual.nombre}»)',
                  subtitulo: 'Compatible con Excel y Bloc de notas',
                  onTap: () =>
                      setStateDialog(() => tipoExportacion = 'actual_csv'),
                ),
                _opcionRadio(
                  seleccionado: tipoExportacion == 'actual_json',
                  titulo: 'Itinerario actual en JSON («${actual.nombre}»)',
                  subtitulo: 'Para compartir este tramo',
                  onTap: () =>
                      setStateDialog(() => tipoExportacion = 'actual_json'),
                ),
                _opcionRadio(
                  seleccionado: tipoExportacion == 'todos_json',
                  titulo:
                      'Todos los itinerarios en JSON (${_lista.length} rutas)',
                  subtitulo: 'Copia de seguridad completa',
                  onTap: () =>
                      setStateDialog(() => tipoExportacion = 'todos_json'),
                ),
                const Divider(),
                const Text('2. Destino de guardado:',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                _opcionRadio(
                  seleccionado: destino == 'local',
                  titulo: 'Guardar en Descargas / carpeta local',
                  onTap: () => setStateDialog(() => destino = 'local'),
                ),
                _opcionRadio(
                  seleccionado: destino == 'telegram',
                  titulo: 'Enviar archivo a Telegram',
                  onTap: () => setStateDialog(() => destino = 'telegram'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await _ejecutarExportacion(tipoExportacion, destino);
              },
              child: const Text('Exportar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _ejecutarExportacion(String tipo, String destino) async {
    try {
      final actual = _lista[_indiceActivo];
      final nombreLimpio = actual.nombre
          .replaceAll(RegExp(r'[^\w\s-]'), '')
          .trim()
          .replaceAll(' ', '_');

      late String contenido;
      late String nombreArchivo;
      late String ext;

      if (tipo == 'actual_csv') {
        contenido = actual.toCsv();
        nombreArchivo =
            '${nombreLimpio.isEmpty ? 'itinerario' : nombreLimpio}.csv';
        ext = 'csv';
      } else if (tipo == 'actual_json') {
        contenido = const JsonEncoder.withIndent('  ').convert(actual.toJson());
        nombreArchivo =
            '${nombreLimpio.isEmpty ? 'itinerario' : nombreLimpio}.json';
        ext = 'json';
      } else {
        contenido = const JsonEncoder.withIndent('  ')
            .convert(_lista.map((e) => e.toJson()).toList());
        final hoy = DateTime.now();
        final fecha =
            '${hoy.year}${hoy.month.toString().padLeft(2, '0')}${hoy.day.toString().padLeft(2, '0')}';
        nombreArchivo = 'copia_vialidad_itinerarios_$fecha.json';
        ext = 'json';
      }

      final bytes = Uint8List.fromList(utf8.encode(contenido));

      if (destino == 'telegram') {
        if (widget.telegramToken.isEmpty || widget.telegramChatId.isEmpty) {
          throw Exception(
              'Configura primero el Token y Chat ID de Telegram en Ajustes.');
        }
        await ServicioTelegram.enviarDocumentoItinerario(
          token: widget.telegramToken,
          chatId: widget.telegramChatId,
          bytesArchivo: bytes,
          nombreArchivo: nombreArchivo,
          descripcion: '📁 Copia de itinerarios — Vialidad Invernal',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Archivo «$nombreArchivo» enviado a Telegram'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        final rutaGuardada = await FilePicker.saveFile(
          dialogTitle: 'Guardar archivo en Descargas o carpeta',
          fileName: nombreArchivo,
          type: FileType.custom,
          allowedExtensions: [ext],
          bytes: bytes,
        );

        if (rutaGuardada != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Guardado correctamente: $nombreArchivo'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error al exportar: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  void _anadirPunto() {
    if (_lista.isEmpty) return;

    final nombreCtrl = TextEditingController();
    final latCtrl = TextEditingController();
    final lonCtrl = TextEditingController();
    final buscarCtrl = TextEditingController();
    List<ResultadoBusquedaLugar> sugerencias = [];
    bool buscando = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Añadir Ubicación al Itinerario'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('1. Buscar población o puerto por nombre:',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: buscarCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Ej: Ossa de Montiel, Munera...',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      icon: buscando
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.search),
                      onPressed: () async {
                        setStateDialog(() => buscando = true);
                        final res = await ServicioClima.buscarLugarPorNombre(
                            buscarCtrl.text);
                        setStateDialog(() {
                          sugerencias = res;
                          buscando = false;
                        });
                      },
                    ),
                  ],
                ),
                if (sugerencias.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.black26),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: sugerencias
                          .map((s) => ListTile(
                                dense: true,
                                title: Text(s.nombre),
                                subtitle: Text(
                                    '${s.region} (${s.latitud}, ${s.longitud})'),
                                onTap: () {
                                  if (nombreCtrl.text.isEmpty) {
                                    nombreCtrl.text = s.nombre;
                                  }
                                  latCtrl.text = s.latitud.toString();
                                  lonCtrl.text = s.longitud.toString();
                                  setStateDialog(() => sugerencias = []);
                                },
                              ))
                          .toList(),
                    ),
                  ),
                const Divider(height: 20),
                const Text('2. Datos de la ubicación:',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: nombreCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Etiqueta (Ej: N-430 pk 434 alto 1000 m)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: latCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true, signed: true),
                        decoration: const InputDecoration(
                          labelText: 'Latitud',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: lonCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true, signed: true),
                        decoration: const InputDecoration(
                          labelText: 'Longitud',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final lat =
                    double.tryParse(latCtrl.text.replaceAll(',', '.').trim());
                final lon =
                    double.tryParse(lonCtrl.text.replaceAll(',', '.').trim());
                if (nombreCtrl.text.trim().isNotEmpty &&
                    lat != null &&
                    lon != null) {
                  setState(() {
                    _lista[_indiceActivo].puntos.add(
                          PuntoRuta(
                            nombre: nombreCtrl.text.trim(),
                            latitud: lat,
                            longitud: lon,
                          ),
                        );
                  });
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Añadir'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actual = _lista.isNotEmpty ? _lista[_indiceActivo] : null;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F2942),
        foregroundColor: Colors.white,
        title: const Text('Itinerarios y Ubicaciones'),
        actions: [
          TextButton.icon(
            onPressed: () async {
              final idSel = actual?.id;
              await widget.onGuardar(_lista, idSel);
              if (context.mounted) Navigator.pop(context);
            },
            icon: const Icon(Icons.check, color: Colors.white),
            label: const Text('GUARDAR',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _lista.isEmpty
                      ? const Text('No hay itinerarios creados')
                      : DropdownButtonFormField<int>(
                          key: ValueKey('dd_${_lista.length}_$_indiceActivo'),
                          value: _indiceActivo,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Seleccionar itinerario',
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(),
                          ),
                          items: List.generate(
                            _lista.length,
                            (i) => DropdownMenuItem(
                              value: i,
                              child: Text(_lista[i].nombre,
                                  overflow: TextOverflow.ellipsis),
                            ),
                          ),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _indiceActivo = val);
                            }
                          },
                        ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  tooltip: 'Nuevo itinerario',
                  onPressed: _crearNuevoItinerario,
                  icon: const Icon(Icons.add),
                ),
                if (actual != null)
                  IconButton(
                    tooltip: 'Eliminar itinerario',
                    onPressed: _confirmarEliminarItinerario,
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _importarArchivo,
                    icon: const Icon(Icons.file_open_outlined, size: 18),
                    label: const Text('Importar CSV/JSON'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _lista.isEmpty ? null : _mostrarMenuExportar,
                    icon: const Icon(Icons.save_alt, size: 18),
                    label: const Text('Exportar'),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            if (actual != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Ubicaciones ordenadas (${actual.puntos.length}):',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15)),
                  FilledButton.tonalIcon(
                    onPressed: _anadirPunto,
                    icon: const Icon(Icons.add_location_alt),
                    label: const Text('Añadir'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  itemCount: actual.puntos.length,
                  onReorder: (oldIndex, newIndex) {
                    setState(() {
                      if (newIndex > oldIndex) newIndex -= 1;
                      final item = actual.puntos.removeAt(oldIndex);
                      actual.puntos.insert(newIndex, item);
                    });
                  },
                  itemBuilder: (ctx, i) {
                    final p = actual.puntos[i];
                    return Card(
                      key: ObjectKey(p),
                      margin: const EdgeInsets.only(bottom: 6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        child: Row(
                          children: [
                            ReorderableDragStartListener(
                              index: i,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 8),
                                child: Icon(Icons.drag_handle,
                                    color: Colors.black54),
                              ),
                            ),
                            CircleAvatar(
                              radius: 14,
                              child: Text('${i + 1}',
                                  style: const TextStyle(fontSize: 12)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.nombre,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14)),
                                  Text(
                                    'Lat: ${p.latitud}, Lon: ${p.longitud}',
                                    style: const TextStyle(
                                        fontSize: 11.5, color: Colors.black54),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  onTap:
                                      i > 0 ? () => _moverPunto(i, -1) : null,
                                  child: Icon(
                                    Icons.keyboard_arrow_up,
                                    size: 22,
                                    color: i > 0
                                        ? const Color(0xFF0F2942)
                                        : Colors.black26,
                                  ),
                                ),
                                InkWell(
                                  onTap: i < actual.puntos.length - 1
                                      ? () => _moverPunto(i, 1)
                                      : null,
                                  child: Icon(
                                    Icons.keyboard_arrow_down,
                                    size: 22,
                                    color: i < actual.puntos.length - 1
                                        ? const Color(0xFF0F2942)
                                        : Colors.black26,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              tooltip: 'Eliminar ubicación',
                              icon: const Icon(Icons.close,
                                  color: Colors.red, size: 20),
                              onPressed: () => _confirmarEliminarPunto(i),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}