import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'grafica_clima.dart';
import 'modelos.dart';
import 'pantalla_ayuda.dart';
import 'servicio_clima.dart';
import 'servicio_telegram.dart';

const String kVersionApp = 'v.6.1.0';

void main() {
  runApp(const VialidadApp());
}

class VialidadApp extends StatefulWidget {
  const VialidadApp({super.key});

  @override
  State<VialidadApp> createState() => _VialidadAppState();
}

class _VialidadAppState extends State<VialidadApp> {
  bool _mostrarBienvenida = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _mostrarBienvenida = false);
      }
    });
  }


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
      home: _mostrarBienvenida
          ? _PantallaBienvenida(
              onContinuar: () {
                if (mounted) {
                  setState(() => _mostrarBienvenida = false);
                }
              },
            )
          : const PantallaPrincipal(),
    );
  }
}

class _PantallaBienvenida extends StatefulWidget {
  final VoidCallback onContinuar;

  const _PantallaBienvenida({required this.onContinuar});

  @override
  State<_PantallaBienvenida> createState() => _PantallaBienvenidaState();
}

class _PantallaBienvenidaState extends State<_PantallaBienvenida> {
  bool _puedeContinuar = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() => _puedeContinuar = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _puedeContinuar ? widget.onContinuar : null,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: Image.asset(
                          'assets/icono_app.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'VIALIDAD INVERNAL',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.black87,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    kVersionApp,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Aplicación para la previsión del empleo de fundentes y riesgo de hielo y/o nieve en carreteras, de acuerdo con las previsiones meteorológicas de la siguiente noche-madrugada',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '(c) Alberto Rey López',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (_puedeContinuar)
                    const Text(
                      'Toque pantalla para continuar',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F2942),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PantallaPrincipal extends StatefulWidget {
  const PantallaPrincipal({super.key});

  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal> {
  GlobalKey _claveCapturaPagina = GlobalKey();

  List<Itinerario> _itinerarios = [];
  String? _itinerarioSeleccionadoId;
  List<PrediccionPunto> _predicciones = [];
  ConfiguracionVialidad _config = const ConfiguracionVialidad();
  String _ultimaActualizacion = 'Sin datos aún';
  bool _modoOffline = false;
  bool _cargando = false;
  bool _enviandoTelegram = false;
  bool _capturandoLaminas = false;
  String _tituloProceso = 'Procesando parte...';
  String _estadoEnvio = '';

  // Estado temporal para renderizar cada lámina (1 ubicación por imagen) con clave única
  PrediccionPunto? _puntoLaminaCaptura;
  int _paginaCapturaActual = 1;
  int _totalPaginasCaptura = 1;
  int _semillaCaptura = 0;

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

    final rawConfig = prefs.getString('config_vialidad_v5') ??
        prefs.getString('config_vialidad_v3');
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
              longitud: -3.6358,
            ),
            PuntoRuta(
              nombre: 'PK 76+500 - Viaducto Buitrago',
              latitud: 41.0021,
              longitud: -3.6214,
              esEstructura: true,
              esVaguada: true,
            ),
            PuntoRuta(
              nombre: 'PK 91+200 - Alto de Somosierra',
              latitud: 41.1325,
              longitud: -3.5819,
              esUmbria: true,
            ),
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
        'config_vialidad_v5', jsonEncode(nuevaConfig.toJson()));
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
    final cacheKey = 'cache_clima_v5_${actual.id}';
    final cacheHoraKey = 'cache_hora_v5_${actual.id}';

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

String _negritaUnicode(String texto) {
    const mapa = {
      'A': '𝗔', 'B': '𝗕', 'C': '𝗖', 'D': '𝗗', 'E': '𝗘', 'F': '𝗙', 'G': '𝗚',
      'H': '𝗛', 'I': '𝗜', 'J': '𝗝', 'K': '𝗞', 'L': '𝗟', 'M': '𝗠', 'N': '𝗡',
      'O': '𝗢', 'P': '𝗣', 'Q': '𝗤', 'R': '𝗥', 'S': '𝗦', 'T': '𝗧', 'U': '𝗨',
      'V': '𝗩', 'W': '𝗪', 'X': '𝗫', 'Y': '𝗬', 'Z': '𝗭',
      'a': '𝗮', 'b': '𝗯', 'c': '𝗰', 'd': '𝗱', 'e': '𝗲', 'f': '𝗳', 'g': '𝗴',
      'h': '𝗵', 'i': '𝗶', 'j': '𝗷', 'k': '𝗸', 'l': '𝗹', 'm': '𝗺', 'n': '𝗻',
      'o': '𝗼', 'p': '𝗽', 'q': '𝗾', 'r': '𝗿', 's': '𝘀', 't': '𝘁', 'u': '𝘂',
      'v': '𝘃', 'w': '𝘄', 'x': '𝘅', 'y': '𝘆', 'z': '𝘇',
      '0': '𝟬', '1': '𝟭', '2': '𝟮', '3': '𝟯', '4': '𝟰',
      '5': '𝟱', '6': '𝟲', '7': '𝟳', '8': '𝟴', '9': '𝟵',
    };
    final sb = StringBuffer();
    for (final rune in texto.runes) {
      final ch = String.fromCharCode(rune);
      sb.write(mapa[ch] ?? ch);
    }
    return sb.toString();
  }


  List<String> _generarBloquesTexto({bool dividirParaTelegram = true}) {
    final actual = _itinerarioActual;
    if (actual == null || _predicciones.isEmpty) return [];

    PrediccionPunto masFrioAire = _predicciones.first;
    PrediccionPunto masFrioFirme = _predicciones.first;
    int rojos = 0;
    int naranjas = 0;
    int amarillosHumedos = 0;
    int amarillosSecos = 0;

    for (final p in _predicciones) {
      if (p.tempMinMadrugada < masFrioAire.tempMinMadrugada) {
        masFrioAire = p;
      }
      if (p.tempFirmeMin < masFrioFirme.tempFirmeMin) {
        masFrioFirme = p;
      }
      if (p.nivelAlerta == NivelAlerta.rojo) rojos++;
      if (p.nivelAlerta == NivelAlerta.naranja) naranjas++;
      if (p.nivelAlerta == NivelAlerta.amarillo) {
        if (p.esHeladaSecaPura) {
          amarillosSecos++;
        } else {
          amarillosHumedos++;
        }
      }
    }

    final String estadoGlobal;
    if (rojos > 0) {
      estadoGlobal =
          '🔴 ${_negritaUnicode('ALERTA CRÍTICA ($rojos ubicación${rojos > 1 ? 'es' : ''} en rojo)')}';
    } else if (naranjas > 0) {
      estadoGlobal =
          '🟠 ${_negritaUnicode('RIESGO DE PLACA / HELADA ($naranjas ubicación${naranjas > 1 ? 'es' : ''} en naranja)')}';
    } else if (amarillosHumedos > 0) {
      estadoGlobal =
          '🟡 ${_negritaUnicode('PRECAUCIÓN HUMEDAD ($amarillosHumedos ubicación${amarillosHumedos > 1 ? 'es' : ''} en vigilancia)')}';
    } else if (amarillosSecos > 0) {
      estadoGlobal =
          '🟡 ${_negritaUnicode('HELADA SECA SIN PLACA ($amarillosSecos ubicación${amarillosSecos > 1 ? 'es' : ''} bajo cero en seco)')}';
    } else {
      estadoGlobal = '🟢 ${_negritaUnicode('Sin alertas de hielo ni nieve')}';
    }

    final cabeceraPrincipal = StringBuffer()
      ..writeln('❄️ ${_negritaUnicode('PARTE VIALIDAD INVERNAL')}')
      ..writeln(
          '🛣️ ${_negritaUnicode(actual.nombre)} (${_predicciones.length} ubicaciones analizadas)')
      ..writeln('🕒 Emisión: $_ultimaActualizacion')
      ..writeln(
          '🌙 Franja base: ${_formatearHora(_config.horaInicio)} (hoy) a ${_formatearHora(_config.horaFin)} h (mañana)')
      ..writeln(
          '🌡️ Mín. Aire: ${_negritaUnicode('${masFrioAire.tempMinMadrugada.toStringAsFixed(1)} °C')} en ${masFrioAire.punto.nombre}')
      ..writeln(
          '🛣️ Mín. Firme est.: ${_negritaUnicode('${masFrioFirme.tempFirmeMin.toStringAsFixed(1)} °C')} en ${masFrioFirme.punto.nombre} (${masFrioFirme.horaFechaFirmeMin})')
      ..writeln(estadoGlobal)
      ..writeln('');

    String construirFichaTexto(PrediccionPunto p) {
      final horaCorta = _extraerHoraCorta(p.horaFechaFirmeMin);
      final tagTerreno = p.punto.tieneEspecialExposicion
          ? ' [${p.punto.resumenTerrenoCorto}]'
          : '';
      final precip = p.nieveHoraMinCm > 0
          ? ' | Nieve: ${_negritaUnicode('${p.nieveHoraMinCm} cm')}'
          : (p.lluviaHoraMinMm > 0
              ? ' | Lluvia: ${_negritaUnicode('${p.lluviaHoraMinMm} mm')}'
              : '');

      final f = StringBuffer()
        ..writeln(
            '${_iconoAlerta(p.nivelAlerta)} ${_negritaUnicode(p.punto.nombre)}$tagTerreno — ${_negritaUnicode(p.etiquetaAlerta)}')
        ..writeln(
            '   • Aire mín: ${_negritaUnicode('${p.tempMinMadrugada.toStringAsFixed(1)}°C')} | Firme est.: ${_negritaUnicode('${p.tempFirmeMin.toStringAsFixed(1)}°C')} ($horaCorta) | HR: ${_negritaUnicode('${p.humedadRelativaMin}%')} | P. Escarcha: ${_negritaUnicode('${p.puntoEscarchaMin.toStringAsFixed(1)}°C')}')
        ..writeln(
            '   • Prev. $horaCorta: ${p.descripcionMeteoro} (Nub. ef.: ${p.nubosidadEfectivaMin}% [B:${p.nubosidadBajaMin} M:${p.nubosidadMediaMin} A:${p.nubosidadAltaMin}]) | Viento: ${p.vientoMedioMin.round()} km/h (rachas ${p.rachaVientoMin.round()})$precip');
      if (p.tieneCalzadaMojadaPrevia) {
        f.writeln(
            '   • 💧 Lluvia acum.: tarde previa ${p.lluviaPreviaVespertinaMm} mm | noche ${p.lluviaNocturnaAcumuladaMm} mm');
      }
      if (p.rangoNieve != null) {
        final acum = p.nieveTotalFranjaCm > 0
            ? ' (Acum.: ${p.nieveTotalFranjaCm} cm)'
            : '';
        f.writeln('   • ❄️ ${_negritaUnicode('Nieve: ${p.rangoNieve}$acum')}');
      }
      if (p.rangoLluviaEngelante != null) {
        f.writeln(
            '   • 🧊 ${_negritaUnicode('Lluvia engelante: ${p.rangoLluviaEngelante}')}');
      }
      if (p.rangoCencellada != null) {
        f.writeln(
            '   • 🌫️ ${_negritaUnicode('Cencellada: ${p.rangoCencellada}')}');
      }
      if (p.rangoPlacaAguaPrevia != null) {
        f.writeln(
            '   • ⚠️ ${_negritaUnicode('Placa por calzada mojada: ${p.rangoPlacaAguaPrevia}')}');
      }
      if (p.rangoHeladaHumeda != null) {
        final hrTxt = p.hrMaxHeladaHumeda != null
            ? ' (HR máx. ${p.hrMaxHeladaHumeda}%)'
            : '';
        f.writeln(
            '   • 🥶 Helada húmeda / escarcha: ${p.rangoHeladaHumeda}$hrTxt');
      }
      if (p.rangoHeladaSeca != null) {
        f.writeln('   • ❄️ Helada seca (sin placa): ${p.rangoHeladaSeca}');
      }
      if (p.rangoEscarcha != null) {
        f.writeln('   • 👁️ Vigilancia firme húmedo: ${p.rangoEscarcha}');
      }
      if (p.inicioRiesgoTexto != null) {
        f.writeln(
            '   • ⏰ ${_negritaUnicode('Inicio estimado de riesgo: ${p.inicioRiesgoTexto}')}');
      }
      if (p.recomendacionFundente != null) {
        f.writeln('   • ${p.recomendacionFundente}');
      }
      return f.toString().trimRight();
    }

    const int maxCaracteresPorMensaje = 3400;
    final List<String> bloques = [];
    StringBuffer actualSb = StringBuffer()..write(cabeceraPrincipal.toString());

    for (int i = 0; i < _predicciones.length; i++) {
      final fichaStr = construirFichaTexto(_predicciones[i]);
      final separador = actualSb.toString().endsWith('\n\n') || actualSb.isEmpty
          ? ''
          : '\n\n';
      final candidatoLen =
          actualSb.length + separador.length + fichaStr.length;

      if (dividirParaTelegram &&
          candidatoLen > maxCaracteresPorMensaje &&
          actualSb.toString().trim().isNotEmpty) {
        bloques.add(actualSb.toString().trim());
        actualSb = StringBuffer()
          ..writeln(
              '❄️ ${_negritaUnicode('PARTE VIALIDAD INVERNAL — ${actual.nombre}')} (Continuación)\n')
          ..write(fichaStr);
      } else {
        actualSb
          ..write(separador)
          ..write(fichaStr);
      }
    }

    if (actualSb.toString().trim().isNotEmpty) {
      bloques.add(actualSb.toString().trim());
    }

    return bloques;
  }

  /// Texto íntegro continuo (sin cortes de paginación de Telegram) para portapapeles, WhatsApp y correo.
  String _obtenerTextoCompletoParte() {
    return _generarBloquesTexto(dividirParaTelegram: false).join('\n\n').trim();
  }

  /// Marca de tiempo congelada de 12 dígitos: AAAAMMDDHHMM (ej. 202612141155).
  String _construirMarcaTiempoArchivo(DateTime dt) {
    final anio = dt.year.toString().padLeft(4, '0');
    final mes = dt.month.toString().padLeft(2, '0');
    final dia = dt.day.toString().padLeft(2, '0');
    final hora = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$anio$mes$dia$hora$min';
  }

  /// Índice 1-based del recorrido actual dentro de la lista guardada (rec01, rec02...).
  int _obtenerNumeroRecorridoActual() {
    final actual = _itinerarioActual;
    if (actual == null || _itinerarios.isEmpty) return 1;
    final idx = _itinerarios.indexWhere((it) => it.id == actual.id);
    return idx >= 0 ? idx + 1 : 1;
  }

  /// Nombres biunívocos congelados: AAAAMMDDHHMM_recXX_ubYY.png (sin coletillas).
  List<String> _generarNombresArchivosLote(
      DateTime instanteCongelado, int cantidadUbicaciones) {
    final marca = _construirMarcaTiempoArchivo(instanteCongelado);
    final recStr = _obtenerNumeroRecorridoActual().toString().padLeft(2, '0');
    return List<String>.generate(
      cantidadUbicaciones,
      (i) =>
          '${marca}_rec${recStr}_ub${(i + 1).toString().padLeft(2, '0')}.png',
    );
  }

  /// Asunto automático para clientes de correo electrónico (Gmail, Outlook, Mail...).
  String _construirAsuntoCorreo(DateTime instanteCongelado) {
    final nombreRuta = _itinerarioActual?.nombre ?? 'Itinerario';
    final dia = instanteCongelado.day.toString().padLeft(2, '0');
    final mes = instanteCongelado.month.toString().padLeft(2, '0');
    final anio = instanteCongelado.year;
    final hora = instanteCongelado.hour.toString().padLeft(2, '0');
    final min = instanteCongelado.minute.toString().padLeft(2, '0');
    return 'Parte Vialidad Invernal - $nombreRuta ($dia/$mes/$anio $hora:$min)';
  }

  Future<void> _copiarTextoPartePortapapeles({bool mostrarAviso = true}) async {
    final texto = _obtenerTextoCompletoParte();
    if (texto.isEmpty) return;
    try {
      await Clipboard.setData(ClipboardData(text: texto));
      if (mostrarAviso && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                '✅ Texto resumen copiado al portapapeles. Ya puedes pegarlo donde quieras.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (_) {
      if (mostrarAviso && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo acceder automáticamente al portapapeles.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  void _mostrarSelectorDifusionParte() {
    if (_predicciones.isEmpty) return;

    final bool hayAlertasGraves = _predicciones.any(
      (p) =>
          p.nivelAlerta == NivelAlerta.naranja ||
          p.nivelAlerta == NivelAlerta.rojo,
    );
    final int totalFotos = _predicciones.length;
    final bool telegramConfigurado =
        _telegramToken.isNotEmpty && _telegramChatId.isNotEmpty;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enviar y/o Descargar Parte'),
        content: SingleChildScrollView(
          child: Column(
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
                      ? '⚠️ Alertas Naranja o Roja detectadas en pavimento. Se recomienda compartir o enviar Fichas + Texto.'
                      : '🟢 Sin riesgo de placa deslizante ni nieve. Para noches tranquilas o helada seca suele bastar Solo Texto.',
                  style: TextStyle(
                    fontSize: 12.2,
                    color: hayAlertasGraves
                        ? const Color(0xFFE65100)
                        : const Color(0xFF1B5E20),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // VÍA 1: COMPARTIR CON OTRAS APPS (WHATSAPP, CORREO, ETC.)
              const Text(
                '1. Compartir (WhatsApp, Correo, otras Apps)',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F2942),
                ),
              ),
              const SizedBox(height: 6),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0F2942),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _ejecutarCompartirParte(incluirFotos: true);
                },
                icon: const Icon(Icons.share),
                label: Text('Compartir Fichas ($totalFotos) + Texto'),
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _ejecutarCompartirParte(incluirFotos: false);
                },
                icon: const Icon(Icons.short_text),
                label: const Text('Compartir SOLO Texto Informe'),
              ),

              const Divider(height: 22),

              // VÍA 2: DESCARGA LOCAL Y PORTAPAPELES
              const Text(
                '2. Guardar en dispositivo y Corta-Pega',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F2942),
                ),
              ),
              const SizedBox(height: 6),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _ejecutarDescargaFichasMovil();
                },
                icon: const Icon(Icons.download),
                label: Text('Descargar fichas al móvil ($totalFotos PNG)'),
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _copiarTextoPartePortapapeles(mostrarAviso: true);
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copiar texto resumen al portapapeles'),
              ),

              const Divider(height: 22),

              // VÍA 3: BOT AUTOMÁTICO DE TELEGRAM
              const Text(
                '3. Envío automático a Canal de Telegram',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0088CC),
                ),
              ),
              const SizedBox(height: 6),
              if (!telegramConfigurado)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _mostrarDialogoTelegram();
                  },
                  icon: const Icon(Icons.settings_outlined,
                      color: Color(0xFF0088CC)),
                  label: const Text('Configurar Bot de Telegram (opcional)'),
                )
              else if (hayAlertasGraves) ...[
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0088CC),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _ejecutarEnvioTelegram(incluirFotos: true);
                  },
                  icon: const Icon(Icons.collections),
                  label:
                      Text('Telegram: Fotos ($totalFotos) + Texto (Recom.)'),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _ejecutarEnvioTelegram(incluirFotos: false);
                  },
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Telegram: Enviar SOLO Texto'),
                ),
              ] else ...[
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2E7D32),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _ejecutarEnvioTelegram(incluirFotos: false);
                  },
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Telegram: SOLO Texto (Recomendado)'),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _ejecutarEnvioTelegram(incluirFotos: true);
                  },
                  icon: const Icon(Icons.collections),
                  label: Text('Telegram: Fotos ($totalFotos) + Texto'),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  /// Espera garantizada a que Flutter construya y pinte el fotograma real en GPU.
  Future<void> _esperarPintadoCompleto() async {
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    await Future.delayed(const Duration(milliseconds: 60));
  }

  /// Motor común de renderizado PNG de alta resolución (1 lámina por ubicación).
  Future<List<Uint8List>> _renderizarFichasPng(
      List<PrediccionPunto> listaSnapshot) async {
    final int totalPags = listaSnapshot.length;
    final List<Uint8List> imagenesGeneradas = [];

    for (int i = 0; i < totalPags; i++) {
      setState(() {
        _puntoLaminaCaptura = null;
        _estadoEnvio =
            'Preparando ficha ${i + 1} de $totalPags (${listaSnapshot[i].punto.nombre})...';
      });
      await _esperarPintadoCompleto();

      setState(() {
        _puntoLaminaCaptura = listaSnapshot[i];
        _paginaCapturaActual = i + 1;
        _totalPaginasCaptura = totalPags;
        _semillaCaptura++;
        _estadoEnvio =
            'Generando ficha ${i + 1} de $totalPags (${listaSnapshot[i].punto.nombre})...';
      });

      await _esperarPintadoCompleto();
      await Future.delayed(const Duration(milliseconds: 150));

      RenderRepaintBoundary? boundary = _claveCapturaPagina.currentContext
          ?.findRenderObject() as RenderRepaintBoundary?;

      if (boundary != null) {
        boundary.markNeedsPaint();
      }

      await _esperarPintadoCompleto();
      await Future.delayed(const Duration(milliseconds: 80));

      boundary = _claveCapturaPagina.currentContext
          ?.findRenderObject() as RenderRepaintBoundary?;

      int reintentos = 0;
      while ((boundary == null ||
              boundary.debugNeedsPaint ||
              boundary.size.isEmpty) &&
          reintentos < 10) {
        await _esperarPintadoCompleto();
        await Future.delayed(const Duration(milliseconds: 90));
        boundary = _claveCapturaPagina.currentContext
            ?.findRenderObject() as RenderRepaintBoundary?;
        reintentos++;
      }

      if (boundary == null || boundary.size.isEmpty) {
        throw Exception(
            'No se pudo renderizar la ficha ${i + 1} (${listaSnapshot[i].punto.nombre}).');
      }

      final ui.Image imagen = await boundary.toImage(pixelRatio: 2.5);
      try {
        final ByteData? byteData =
            await imagen.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) {
          throw Exception('Error al codificar PNG de la ficha ${i + 1}.');
        }
        final bytesCopia = Uint8List.fromList(
          byteData.buffer.asUint8List(
            byteData.offsetInBytes,
            byteData.lengthInBytes,
          ),
        );
        imagenesGeneradas.add(bytesCopia);
      } finally {
        imagen.dispose();
      }
    }

    if (mounted) {
      setState(() {
        _puntoLaminaCaptura = null;
        _capturandoLaminas = false;
      });
    }

    return imagenesGeneradas;
  }

  /// Guarda las imágenes localmente en orden natural (ub01 -> ubN) con pausa de 1.1 s
  /// para evitar adelantamientos de escritura en galería y bloqueos del navegador en lotes grandes (50+).
  Future<int> _guardarFichasEnDispositivo(
      List<Uint8List> imagenes, List<String> nombres) async {
    int guardadas = 0;
    for (int i = 0; i < imagenes.length; i++) {
      if (mounted) {
        setState(() {
          _estadoEnvio =
              'Guardando ${nombres[i]} (${i + 1}/${imagenes.length})...';
        });
      }
      final resultado = await FilePicker.saveFile(
        dialogTitle: 'Guardar ficha ${i + 1} de ${imagenes.length}',
        fileName: nombres[i],
        bytes: imagenes[i],
      );
      if (!kIsWeb && resultado == null) {
        // Si el usuario cancela el diálogo nativo en Android APK, detenemos el lote
        break;
      }
      guardadas++;
      if (i < imagenes.length - 1) {
        // Pausa de 2200 ms: garantiza segundos distintos en MediaStore de Android (sin empates de parejas en Galería)
        await Future.delayed(const Duration(milliseconds: 2200));      }
    }
    return guardadas;
  }

  /// Panel interactivo de envío por álbumes (bloques de máx. 10 imágenes).
  /// Evita el límite duro de 10 archivos de Chrome Web Share API, evita la caducidad del clic (>5 s)
  /// y jamás fuerza descargas no deseadas al intentar compartir en el móvil.
  void _mostrarPanelAlbumesCompartir({
    required List<Uint8List> imagenes,
    required List<String> nombres,
    required String asunto,
    required String textoCompleto,
  }) {
    if (!mounted) return;

    const int tamanoMaxAlbum = 10;
    final int totalFotos = imagenes.length;
    final int totalAlbumes = (totalFotos / tamanoMaxAlbum).ceil();
    final Set<int> albumesEnviados = <int>{};
    bool textoCompartido = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: Text('✅ Fichas listas ($totalFotos ubic.)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  totalAlbumes > 1
                      ? 'Para enviar más de 10 fichas sin recortes del navegador, compártelas en $totalAlbumes álbumes consecutivos y envía o copia el resumen escrito:'
                      : 'Pulsa para abrir la bandeja de WhatsApp, Correo u otra aplicación con las fichas generadas:',
                  style: const TextStyle(fontSize: 13, color: Colors.black87),
                ),
                const SizedBox(height: 12),

                // Botones dinámicos por cada álbum de hasta 10 fichas (soporta 12, 30, 50+ ubicaciones)
                for (int idx = 0; idx < totalAlbumes; idx++) ...[
                  Builder(
                    builder: (_) {
                      final int inicio = idx * tamanoMaxAlbum;
                      final int fin = (inicio + tamanoMaxAlbum > totalFotos)
                          ? totalFotos
                          : inicio + tamanoMaxAlbum;
                      final bool yaEnviado = albumesEnviados.contains(idx);

                      final String etiquetaBoton = totalAlbumes == 1
                          ? (yaEnviado
                              ? 'Volver a compartir Fichas ($totalFotos)'
                              : 'Compartir Fichas ($totalFotos)')
                          : 'Álbum ${idx + 1}/$totalAlbumes (Ubic. ${inicio + 1} a $fin)';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: yaEnviado
                                ? const Color(0xFF2E7D32)
                                : const Color(0xFF0F2942),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          onPressed: () async {
                            final subImgs = imagenes.sublist(inicio, fin);
                            final subNombres = nombres.sublist(inicio, fin);
                            final archivosX = List<XFile>.generate(
                              subImgs.length,
                              (j) => XFile.fromData(
                                subImgs[j],
                                mimeType: 'image/png',
                              ),
                            );

                            final asuntoLote = totalAlbumes > 1
                                ? '$asunto [Álbum ${idx + 1}/$totalAlbumes]'
                                : asunto;

                            try {
                              await SharePlus.instance.share(
                                ShareParams(
                                  files: archivosX,
                                  fileNameOverrides: subNombres,
                                  subject: asuntoLote,
                                  title: asuntoLote,
                                  // Si cabe en 1 solo álbum adjuntamos también texto para clientes de Correo
                                  text: totalAlbumes == 1 ? textoCompleto : null,
                                ),
                              );
                              setStateDialog(() => albumesEnviados.add(idx));
                            } catch (err) {
                              final msg = err.toString();
                              // Si el usuario simplemente cerró la bandeja sin elegir app (AbortError), no es error
                              if (msg.contains('AbortError') ||
                                  msg.contains('canceled') ||
                                  msg.contains('cancelled')) {
                                return;
                              }
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    duration: Duration(seconds: 5),
                                    content: Text(
                                        '⚠️ Este navegador (ej. PC escritorio) no admite compartir archivos directos. Usa el botón «Guardar PNGs» de abajo.'),
                                    backgroundColor: Colors.orange,
                                  ),
                                );
                              }
                            }
                          },
                          icon: Icon(
                              yaEnviado ? Icons.check_circle : Icons.collections),
                          label: Text(etiquetaBoton),
                        ),
                      );
                    },
                  ),
                ],

                const Divider(height: 18),
                const Text(
                  'Texto resumen del parte (íntegro):',
                  style: TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F2942),
                  ),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: () async {
                    try {
                      await SharePlus.instance.share(
                        ShareParams(
                          subject: asunto,
                          title: asunto,
                          text: textoCompleto,
                        ),
                      );
                      setStateDialog(() => textoCompartido = true);
                    } catch (_) {
                      await _copiarTextoPartePortapapeles(mostrarAviso: true);
                    }
                  },
                  icon: Icon(
                    textoCompartido ? Icons.check : Icons.short_text,
                    color: const Color(0xFF0F2942),
                  ),
                  label: const Text('Compartir Texto Resumen Informe'),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: () =>
                      _copiarTextoPartePortapapeles(mostrarAviso: true),
                  icon: const Icon(Icons.copy),
                  label: const Text('Copiar Texto al portapapeles'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _ejecutarDescargaListaPrevia(imagenes, nombres);
              },
              icon: const Icon(Icons.download, size: 18),
              label: const Text('Guardar PNGs'),
            ),
            FilledButton.tonal(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
  }

  /// Permite guardar en dispositivo fichas ya renderizadas en memoria (respaldo manual para PC).
  Future<void> _ejecutarDescargaListaPrevia(
      List<Uint8List> imagenes, List<String> nombres) async {
    setState(() {
      _enviandoTelegram = true;
      _capturandoLaminas = false;
      _tituloProceso = 'Guardando fichas en dispositivo';
      _estadoEnvio = 'Iniciando guardado...';
    });
    try {
      final guardadas = await _guardarFichasEnDispositivo(imagenes, nombres);
      if (mounted && guardadas > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: Text(
                '✅ $guardadas ficha(s) guardada(s) en Descargas (${nombres.first}${guardadas > 1 ? '...' : ''})'),
            backgroundColor: Colors.green,
          ),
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

  /// VÍA 1: Compartir con WhatsApp / Correo (con Asunto) / Otras Apps.
  /// Sin tocar el portapapeles de antemano para no disparar la burbuja truncada de Android/Motorola.
  Future<void> _ejecutarCompartirParte({required bool incluirFotos}) async {
    final instanteLote = DateTime.now();
    final asunto = _construirAsuntoCorreo(instanteLote);
    final textoCompleto = _obtenerTextoCompletoParte();

    if (!incluirFotos) {
      // Llamada limpia e inmediata en el mismo toque del usuario (sin Clipboard previo)
      try {
        await SharePlus.instance.share(
          ShareParams(
            subject: asunto,
            title: asunto,
            text: textoCompleto,
          ),
        );
      } catch (err) {
        final msg = err.toString();
        if (msg.contains('AbortError') ||
            msg.contains('canceled') ||
            msg.contains('cancelled')) {
          return;
        }
        await _copiarTextoPartePortapapeles(mostrarAviso: false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  '📋 Menú compartir no disponible en este navegador: texto copiado íntegro al portapapeles.'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
      return;
    }

    final listaSnapshot = List<PrediccionPunto>.from(_predicciones);
    final totalPags = listaSnapshot.length;

    setState(() {
      _enviandoTelegram = true;
      _capturandoLaminas = true;
      _tituloProceso = 'Preparando fichas para compartir';
      _estadoEnvio = 'Preparando fichas (1/$totalPags)...';
    });

    List<Uint8List> imagenesGeneradas = [];
    List<String> nombresArchivos = [];

    try {
      imagenesGeneradas = await _renderizarFichasPng(listaSnapshot);
      nombresArchivos =
          _generarNombresArchivosLote(instanteLote, imagenesGeneradas.length);

      if (mounted) {
        setState(() {
          _enviandoTelegram = false;
          _capturandoLaminas = false;
          _puntoLaminaCaptura = null;
          _estadoEnvio = '';
        });
      }

      // En APK nativa con <= 10 fichas se puede abrir la bandeja directamente sin caducidad de clic;
      // en Web/PWA o con > 10 fichas abrimos el panel de álbumes para un envío 100 % fiable.
      if (!kIsWeb && imagenesGeneradas.length <= 10) {
        final archivosX = List<XFile>.generate(
          imagenesGeneradas.length,
          (i) => XFile.fromData(
            imagenesGeneradas[i],
            mimeType: 'image/png',
          ),
        );
        await SharePlus.instance.share(
          ShareParams(
            files: archivosX,
            fileNameOverrides: nombresArchivos,
            subject: asunto,
            title: asunto,
            text: textoCompleto,
          ),
        );
      } else {
        _mostrarPanelAlbumesCompartir(
          imagenes: imagenesGeneradas,
          nombres: nombresArchivos,
          asunto: asunto,
          textoCompleto: textoCompleto,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _enviandoTelegram = false;
          _capturandoLaminas = false;
          _puntoLaminaCaptura = null;
          _estadoEnvio = '';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ${_limpiarError(e)}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted && _enviandoTelegram) {
        setState(() {
          _enviandoTelegram = false;
          _capturandoLaminas = false;
          _puntoLaminaCaptura = null;
          _estadoEnvio = '';
        });
      }
    }
  }
  /// VÍA 2: Descargar fichas al dispositivo con nomenclatura exacta AAAAMMDDHHMM_recXX_ubYY.png.
  Future<void> _ejecutarDescargaFichasMovil() async {
    final instanteLote = DateTime.now();
    final listaSnapshot = List<PrediccionPunto>.from(_predicciones);
    final totalPags = listaSnapshot.length;

    setState(() {
      _enviandoTelegram = true;
      _capturandoLaminas = true;
      _tituloProceso = 'Generando y descargando fichas';
      _estadoEnvio = 'Preparando fichas (1/$totalPags)...';
    });

    try {
      final imagenesGeneradas = await _renderizarFichasPng(listaSnapshot);
      final nombresArchivos =
          _generarNombresArchivosLote(instanteLote, imagenesGeneradas.length);

      final guardadas =
          await _guardarFichasEnDispositivo(imagenesGeneradas, nombresArchivos);

      if (mounted && guardadas > 0) {
        final ejemplo = nombresArchivos.first;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: Text(
                '✅ $guardadas ficha(s) guardada(s) en Descargas ($ejemplo${guardadas > 1 ? '...' : ''})'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ${_limpiarError(e)}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _enviandoTelegram = false;
          _capturandoLaminas = false;
          _puntoLaminaCaptura = null;
          _estadoEnvio = '';
        });
      }
    }
  }

  /// VÍA 3: Envío automático a Telegram mediante Bot.
  Future<void> _ejecutarEnvioTelegram({required bool incluirFotos}) async {
    if (_telegramToken.isEmpty || _telegramChatId.isEmpty) {
      _mostrarDialogoTelegram();
      return;
    }

    final listaSnapshot = List<PrediccionPunto>.from(_predicciones);
    final totalPags = listaSnapshot.length;

    setState(() {
      _enviandoTelegram = true;
      _capturandoLaminas = incluirFotos;
      _tituloProceso = 'Procesando envío a Telegram';
      _estadoEnvio = incluirFotos
          ? 'Preparando fichas (1/$totalPags)...'
          : 'Preparando parte escrito...';
    });

    try {
      final List<Uint8List> imagenesGeneradas =
          incluirFotos ? await _renderizarFichasPng(listaSnapshot) : [];

      final bloquesTexto = _generarBloquesTexto(dividirParaTelegram: true);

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
            ? '${imagenesGeneradas.length} imagen(es) + ${bloquesTexto.length} mensaje(s) de texto'
            : '${bloquesTexto.length} mensaje(s) de texto (sin imágenes)';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Parte enviado a Telegram: $resumenEnvio'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ${_limpiarError(e)}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _enviandoTelegram = false;
          _capturandoLaminas = false;
          _puntoLaminaCaptura = null;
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
        // 1. Interfaz principal visible
        Scaffold(
          backgroundColor: const Color(0xFFF0F4F8),
          appBar: AppBar(
            backgroundColor: const Color(0xFF0F2942),
            foregroundColor: Colors.white,
            title: Row(
              children: [
                const Flexible(
                  child: Text(
                    'Vialidad Invernal',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E4973),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    kVersionApp,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Actualizar previsión',
                icon: const Icon(Icons.refresh),
                onPressed:
                    (_cargando || _enviandoTelegram) ? null : _consultarMeteorologia,
              ),
              IconButton(
                tooltip: 'Ayuda y Acerca de',
                icon: const Icon(Icons.help_outline),
                onPressed: _enviandoTelegram ? null : _abrirAyuda,
              ),
              IconButton(
                tooltip: 'Configuración',
                icon: const Icon(Icons.settings),
                onPressed: _enviandoTelegram ? null : _abrirConfiguracion,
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
                              onChanged: _enviandoTelegram
                                  ? null
                                  : (nuevoId) async {
                                      if (nuevoId != null) {
                                        setState(() =>
                                            _itinerarioSeleccionadoId = nuevoId);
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
                                umbralHrSaturacion: _config.umbralHrSaturacion,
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
                          : _mostrarSelectorDifusionParte,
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
                            : 'Enviar y/o Descargar Parte',
                        overflow: TextOverflow.ellipsis,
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

        // 2. Lienzo activo en primer plano para renderizar cada lámina sin fallos de caché GPU
        if (_capturandoLaminas && _puntoLaminaCaptura != null)
          Positioned(
            left: 0,
            top: 0,
            width: 420,
            child: IgnorePointer(
              child: Material(
                color: const Color(0xFFF0F4F8),
                child: RepaintBoundary(
                  key: _claveCapturaPagina,
                  child: _LaminaInfografiaExportable(
                    key: ValueKey('lamina_${_paginaCapturaActual}_$_semillaCaptura'),
                    nombreItinerario: actual?.nombre ?? 'Sin ruta',
                    ultimaActualizacion: _ultimaActualizacion,
                    textoFranja: textoFranja,
                    modoOffline: _modoOffline,
                    punto: _puntoLaminaCaptura,
                    paginaActual: _paginaCapturaActual,
                    totalPaginas: _totalPaginasCaptura,
                    umbralHrSaturacion: _config.umbralHrSaturacion,
                  ),
                ),
              ),
            ),
          ),

        // 3. Cortina limpia de progreso mientras se generan y envían las láminas
        if (_enviandoTelegram)
          Positioned.fill(
            child: Material(
              color: const Color(0xD90F2942),
              child: Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 32),
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(
                        color: Color(0xFF0088CC),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _tituloProceso,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFF0F2942),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _estadoEnvio,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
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
  final int umbralHrSaturacion;

  const _LaminaInfografiaExportable({
    super.key,
    required this.nombreItinerario,
    required this.ultimaActualizacion,
    required this.textoFranja,
    required this.modoOffline,
    required this.punto,
    required this.paginaActual,
    required this.totalPaginas,
    required this.umbralHrSaturacion,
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
              umbralHrSaturacion: umbralHrSaturacion,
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
  final int umbralHrSaturacion;

  const _TarjetaPuntoClima({
    required this.prediccion,
    this.umbralHrSaturacion = 95,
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

    switch (prediccion.nivelAlerta) {
      case NivelAlerta.rojo:
        colorBorde = const Color(0xFFD32F2F);
        colorFondoEtiqueta = const Color(0xFFFFEBEE);
        colorTextoEtiqueta = const Color(0xFFB71C1C);
        break;
      case NivelAlerta.naranja:
        colorBorde = const Color(0xFFEF6C00);
        colorFondoEtiqueta = const Color(0xFFFFF3E0);
        colorTextoEtiqueta = const Color(0xFFE65100);
        break;
      case NivelAlerta.amarillo:
        colorBorde = const Color(0xFFFBC02D);
        colorFondoEtiqueta = const Color(0xFFFFFDE7);
        colorTextoEtiqueta = const Color(0xFF827717);
        break;
      case NivelAlerta.verde:
        colorBorde = const Color(0xFF2E7D32);
        colorFondoEtiqueta = const Color(0xFFE8F5E9);
        colorTextoEtiqueta = const Color(0xFF1B5E20);
        break;
    }

    final horaCortaFirme = _extraerHora(prediccion.horaFechaFirmeMin);
    final tagsTerreno = prediccion.punto.etiquetasTerreno;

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
            crossAxisAlignment: CrossAxisAlignment.start,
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
                  prediccion.etiquetaAlerta,
                  style: TextStyle(
                    color: colorTextoEtiqueta,
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),

          // Chips de emplazamiento (Estructura / Vaguada / Umbría) y ventana ampliada
          if (tagsTerreno.isNotEmpty || prediccion.ventanaAmpliadaTexto != null) ...[
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                ...tagsTerreno.map(
                  (t) => Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8EEF5),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: const Color(0xFFCFD8DC)),
                    ),
                    child: Text(
                      t,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E3A5F),
                      ),
                    ),
                  ),
                ),
                if (prediccion.ventanaAmpliadaTexto != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF8E1),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: const Color(0xFFFFE082)),
                    ),
                    child: Text(
                      '⏱️ ${prediccion.ventanaAmpliadaTexto}',
                      style: const TextStyle(
                        fontSize: 9.8,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF795548),
                      ),
                    ),
                  ),
              ],
            ),
          ],

          const Divider(height: 14),

          // Bloque térmico de 4 columnas: Mín. Aire, Mín. Firme Est., HR y P. Escarcha
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MÍN. AIRE (2m)',
                      style: TextStyle(
                          fontSize: 9.2,
                          color: Colors.black54,
                          fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${prediccion.tempMinMadrugada.toStringAsFixed(1)} °C',
                      style: const TextStyle(
                        fontSize: 18.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1565C0),
                      ),
                    ),
                    Text(
                      _extraerHora(prediccion.horaFechaMin),
                      style:
                          const TextStyle(fontSize: 10, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MÍN. FIRME EST.',
                      style: TextStyle(
                          fontSize: 9.2,
                          color: Colors.black54,
                          fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${prediccion.tempFirmeMin.toStringAsFixed(1)} °C',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: prediccion.nivelAlerta == NivelAlerta.verde
                            ? const Color(0xFF111827)
                            : colorTextoEtiqueta,
                      ),
                    ),
                    Text(
                      prediccion.horaFechaFirmeMin,
                      style:
                          const TextStyle(fontSize: 9.8, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'HR',
                      style: TextStyle(
                          fontSize: 9.2,
                          color: Colors.black54,
                          fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${prediccion.humedadRelativaMin}%',
                      style: const TextStyle(
                        fontSize: 18,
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
                      'P. ESCARCHA',
                      style: TextStyle(
                          fontSize: 9.2,
                          color: Colors.black54,
                          fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${prediccion.puntoEscarchaMin.toStringAsFixed(1)} °C',
                      style: const TextStyle(
                        fontSize: 18,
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

          // Previsión atmosférica en la hora mínima del firme + lluvia previa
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
                  'CONDICIÓN EN MÍNIMA DE FIRME ($horaCortaFirme):',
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
                        '☁️ ${prediccion.descripcionMeteoro} (nub. ef. ${prediccion.nubosidadEfectivaMin}% · B${prediccion.nubosidadBajaMin}/M${prediccion.nubosidadMediaMin}/A${prediccion.nubosidadAltaMin})',
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '💨 ${prediccion.vientoMedioMin.round()} km/h (r. ${prediccion.rachaVientoMin.round()})',
                      style: const TextStyle(
                          fontSize: 11.2, color: Colors.black87),
                    ),
                  ],
                ),
                if (prediccion.tieneCalzadaMojadaPrevia ||
                    prediccion.nieveHoraMinCm > 0 ||
                    prediccion.lluviaHoraMinMm > 0) ...[
                  const SizedBox(height: 3),
                  Text(
                    '💧 Agua acum.: tarde previa ${prediccion.lluviaPreviaVespertinaMm} mm · noche ${prediccion.lluviaNocturnaAcumuladaMm} mm'
                    '${prediccion.nieveHoraMinCm > 0 ? " · ❄️ ${prediccion.nieveHoraMinCm} cm" : ""}',
                    style: const TextStyle(
                      fontSize: 10.8,
                      color: Color(0xFF1565C0),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Minigráfica técnica nocturna con doble curva (Aire azul + Firme negro)
          if (prediccion.datosHorarios.length >= 2) ...[
            const SizedBox(height: 10),
            GraficaClimaNocturno(
              datos: prediccion.datosHorarios,
              umbralHrSaturacion: umbralHrSaturacion,
            ),
          ],

          // Cronograma de riesgos en la ventana analizada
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
                  if (prediccion.rangoPlacaAguaPrevia != null)
                    _LineaRiesgo(
                      texto:
                          '⚠️ Placa por calzada mojada: ${prediccion.rangoPlacaAguaPrevia}',
                      critico: true,
                    ),
                  if (prediccion.rangoHeladaHumeda != null)
                    _LineaRiesgo(
                      texto:
                          '🥶 Helada húmeda / escarcha: ${prediccion.rangoHeladaHumeda}${prediccion.hrMaxHeladaHumeda != null ? " (HR máx. ${prediccion.hrMaxHeladaHumeda}%)" : ""}',
                      critico: false,
                    ),
                  if (prediccion.rangoHeladaSeca != null)
                    _LineaRiesgo(
                      texto:
                          '❄️ Helada seca (sin placa): ${prediccion.rangoHeladaSeca}',
                      critico: false,
                    ),
                  if (prediccion.rangoEscarcha != null)
                    _LineaRiesgo(
                      texto:
                          '👁️ Vigilancia firme húmedo (>0°C): ${prediccion.rangoEscarcha}',
                      critico: false,
                    ),
                ],
              ),
            ),
          ],

          // Pie destacado: Inicio estimado de riesgo deslizante/meteoro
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
                  fontSize: 11.8,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFBF360C),
                ),
              ),
            ),
          ],

          // Recomendación operativa de fundentes
          if (prediccion.recomendacionFundente != null) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: prediccion.esHeladaSecaPura
                    ? const Color(0xFFE8F5E9)
                    : const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: prediccion.esHeladaSecaPura
                      ? const Color(0xFFA5D6A7)
                      : const Color(0xFFBFDBFE),
                ),
              ),
              child: Text(
                prediccion.recomendacionFundente!,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: prediccion.esHeladaSecaPura
                      ? const Color(0xFF1B5E20)
                      : const Color(0xFF1E3A8A),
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
// PANTALLA DE CONFIGURACIÓN (MENÚ ENGRANAJE - v5.0)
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
  late int _horasExtraUmbria;

  late TextEditingController _verdeAmarilloCtrl;
  late TextEditingController _amarilloNaranjaCtrl;
  late TextEditingController _naranjaRojoCtrl;

  late TextEditingController _caidaCalzadaCtrl;
  late TextEditingController _caidaEstructuraCtrl;
  late TextEditingController _supVaguadaCtrl;
  late TextEditingController _supUmbriaCtrl;
  late TextEditingController _topeAcumuladoCtrl;

  late TextEditingController _vientoFrenoCtrl;
  late TextEditingController _nubesFrenoCtrl;
  late TextEditingController _pesoBajasCtrl;
  late TextEditingController _pesoMediasCtrl;
  late TextEditingController _pesoAltasCtrl;

  late TextEditingController _inerciaCalzadaCtrl;
  late TextEditingController _inerciaEstructuraCtrl;
  late TextEditingController _gananciaSolarCtrl;

  late TextEditingController _margenEscarchaCtrl;
  late TextEditingController _hrSaturacionCtrl;
  late TextEditingController _horasLluviaPrevCtrl;
  late TextEditingController _lluviaDiurnaCtrl;
  late TextEditingController _lluviaNocturnaCtrl;

  @override
  void initState() {
    super.initState();
    final c = widget.configActual;
    _horaInicio = c.horaInicio;
    _horaFin = c.horaFin;
    _horasExtraUmbria = c.horasExtraUmbria;

    _verdeAmarilloCtrl =
        TextEditingController(text: c.umbralVerdeAmarillo.toStringAsFixed(1));
    _amarilloNaranjaCtrl =
        TextEditingController(text: c.umbralAmarilloNaranja.toStringAsFixed(1));
    _naranjaRojoCtrl =
        TextEditingController(text: c.umbralNaranjaRojo.toStringAsFixed(1));

    _caidaCalzadaCtrl =
        TextEditingController(text: c.caidaMaxCalzada.toStringAsFixed(1));
    _caidaEstructuraCtrl =
        TextEditingController(text: c.caidaMaxEstructura.toStringAsFixed(1));
    _supVaguadaCtrl =
        TextEditingController(text: c.suplementoVaguada.toStringAsFixed(1));
    _supUmbriaCtrl =
        TextEditingController(text: c.suplementoUmbria.toStringAsFixed(1));
    _topeAcumuladoCtrl =
        TextEditingController(text: c.topeCaidaAcumulada.toStringAsFixed(1));

    _vientoFrenoCtrl = TextEditingController(
        text: c.vientoFrenoRadiativoKmh.toStringAsFixed(0));
    _nubesFrenoCtrl =
        TextEditingController(text: c.nubesFrenoRadiativoPct.toString());
    _pesoBajasCtrl =
        TextEditingController(text: c.pesoNubesBajasPct.toString());
    _pesoMediasCtrl =
        TextEditingController(text: c.pesoNubesMediasPct.toString());
    _pesoAltasCtrl =
        TextEditingController(text: c.pesoNubesAltasPct.toString());

    _inerciaCalzadaCtrl =
        TextEditingController(text: c.inerciaCalzadaHoras.toStringAsFixed(1));
    _inerciaEstructuraCtrl = TextEditingController(
        text: c.inerciaEstructuraHoras.toStringAsFixed(1));
    _gananciaSolarCtrl =
        TextEditingController(text: c.gananciaSolarMaxC.toStringAsFixed(1));

    _margenEscarchaCtrl =
        TextEditingController(text: c.margenPuntoEscarcha.toStringAsFixed(1));
    _hrSaturacionCtrl =
        TextEditingController(text: c.umbralHrSaturacion.toString());
    _horasLluviaPrevCtrl =
        TextEditingController(text: c.horasLluviaPrevia.toString());
    _lluviaDiurnaCtrl =
        TextEditingController(text: c.lluviaPreviaDiurnaMm.toStringAsFixed(1));
    _lluviaNocturnaCtrl =
        TextEditingController(text: c.lluviaNocturnaMm.toStringAsFixed(1));
  }

  @override
  void dispose() {
    _verdeAmarilloCtrl.dispose();
    _amarilloNaranjaCtrl.dispose();
    _naranjaRojoCtrl.dispose();
    _caidaCalzadaCtrl.dispose();
    _caidaEstructuraCtrl.dispose();
    _supVaguadaCtrl.dispose();
    _supUmbriaCtrl.dispose();
    _topeAcumuladoCtrl.dispose();
    _vientoFrenoCtrl.dispose();
    _nubesFrenoCtrl.dispose();
    _pesoBajasCtrl.dispose();
    _pesoMediasCtrl.dispose();
    _pesoAltasCtrl.dispose();
    _inerciaCalzadaCtrl.dispose();
    _inerciaEstructuraCtrl.dispose();
    _gananciaSolarCtrl.dispose();
    _margenEscarchaCtrl.dispose();
    _hrSaturacionCtrl.dispose();
    _horasLluviaPrevCtrl.dispose();
    _lluviaDiurnaCtrl.dispose();
    _lluviaNocturnaCtrl.dispose();
    super.dispose();
  }

  double? _parseDouble(TextEditingController ctrl) =>
      double.tryParse(ctrl.text.replaceAll(',', '.').trim());

  int? _parseInt(TextEditingController ctrl) => int.tryParse(ctrl.text.trim());

  Future<void> _guardarParametros() async {
    final va = _parseDouble(_verdeAmarilloCtrl);
    final an = _parseDouble(_amarilloNaranjaCtrl);
    final nr = _parseDouble(_naranjaRojoCtrl);

    final cCalz = _parseDouble(_caidaCalzadaCtrl);
    final cEstr = _parseDouble(_caidaEstructuraCtrl);
    final sVag = _parseDouble(_supVaguadaCtrl);
    final sUmb = _parseDouble(_supUmbriaCtrl);
    final tope = _parseDouble(_topeAcumuladoCtrl);

    final vFreno = _parseDouble(_vientoFrenoCtrl);
    final nFreno = _parseInt(_nubesFrenoCtrl);
    final pBajas = _parseInt(_pesoBajasCtrl);
    final pMedias = _parseInt(_pesoMediasCtrl);
    final pAltas = _parseInt(_pesoAltasCtrl);

    final tauCalz = _parseDouble(_inerciaCalzadaCtrl);
    final tauEstr = _parseDouble(_inerciaEstructuraCtrl);
    final gSolar = _parseDouble(_gananciaSolarCtrl);

    final mEsc = _parseDouble(_margenEscarchaCtrl);
    final hrSat = _parseInt(_hrSaturacionCtrl);
    final hLluvia = _parseInt(_horasLluviaPrevCtrl);
    final llDiurna = _parseDouble(_lluviaDiurnaCtrl);
    final llNoct = _parseDouble(_lluviaNocturnaCtrl);

    if ([
      va,
      an,
      nr,
      cCalz,
      cEstr,
      sVag,
      sUmb,
      tope,
      vFreno,
      nFreno,
      pBajas,
      pMedias,
      pAltas,
      tauCalz,
      tauEstr,
      gSolar,
      mEsc,
      hrSat,
      hLluvia,
      llDiurna,
      llNoct
    ].contains(null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Introduce valores numéricos válidos en todos los campos.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!(va! > an! && an > nr!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Los umbrales del semáforo deben ir en orden descendente (Verde/Amarillo > Amarillo/Naranja > Naranja/Rojo).'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (hrSat! < 60 ||
        hrSat > 100 ||
        nFreno! < 10 ||
        nFreno > 100 ||
        pBajas! < 0 ||
        pBajas > 100 ||
        pMedias! < 0 ||
        pMedias > 100 ||
        pAltas! < 0 ||
        pAltas > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Revisa los porcentajes: HR (60–100%), freno nubosidad efectiva (10–100%) y pesos de nubes (0–100%).'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (tauCalz! < 0.3 ||
        tauCalz > 12.0 ||
        tauEstr! < 0.3 ||
        tauEstr > 12.0 ||
        gSolar! < 0.0 ||
        gSolar > 20.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Revisa la inercia térmica (entre 0.3 y 12.0 h) y la ganancia solar diurna (0 a 20 °C).'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final nuevaConfig = ConfiguracionVialidad(
      horaInicio: _horaInicio,
      horaFin: _horaFin,
      horasExtraUmbria: _horasExtraUmbria,
      umbralVerdeAmarillo: va,
      umbralAmarilloNaranja: an,
      umbralNaranjaRojo: nr,
      caidaMaxCalzada: cCalz!,
      caidaMaxEstructura: cEstr!,
      suplementoVaguada: sVag!,
      suplementoUmbria: sUmb!,
      topeCaidaAcumulada: tope!,
      vientoFrenoRadiativoKmh: vFreno!,
      nubesFrenoRadiativoPct: nFreno,
      pesoNubesBajasPct: pBajas,
      pesoNubesMediasPct: pMedias,
      pesoNubesAltasPct: pAltas,
      inerciaCalzadaHoras: tauCalz,
      inerciaEstructuraHoras: tauEstr,
      gananciaSolarMaxC: gSolar,
      margenPuntoEscarcha: mEsc!,
      umbralHrSaturacion: hrSat,
      horasLluviaPrevia: hLluvia!.clamp(1, 18),
      lluviaPreviaDiurnaMm: llDiurna!,
      lluviaNocturnaMm: llNoct!,
    );

    await widget.onGuardarConfig(nuevaConfig);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Parámetros guardados y previsión recalculada'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    }
  }

  void _restaurarRecomendados() {
    setState(() {
      _horaInicio = 22;
      _horaFin = 9;
      _horasExtraUmbria = 1;
      _verdeAmarilloCtrl.text = '2.0';
      _amarilloNaranjaCtrl.text = '0.0';
      _naranjaRojoCtrl.text = '-5.0';
      _caidaCalzadaCtrl.text = '0.5';
      _caidaEstructuraCtrl.text = '2.5';
      _supVaguadaCtrl.text = '1.0';
      _supUmbriaCtrl.text = '1.0';
      _topeAcumuladoCtrl.text = '3.0';
      _vientoFrenoCtrl.text = '16';
      _nubesFrenoCtrl.text = '70';
      _pesoBajasCtrl.text = '100';
      _pesoMediasCtrl.text = '55';
      _pesoAltasCtrl.text = '20';
      _inerciaCalzadaCtrl.text = '3.5';
      _inerciaEstructuraCtrl.text = '1.2';
      _gananciaSolarCtrl.text = '7.0';
      _margenEscarchaCtrl.text = '0.3';
      _hrSaturacionCtrl.text = '95';
      _horasLluviaPrevCtrl.text = '6';
      _lluviaDiurnaCtrl.text = '0.5';
      _lluviaNocturnaCtrl.text = '0.2';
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
                  leading:
                      const Icon(Icons.edit_road, color: Color(0xFF0F2942)),
                  title: const Text('Itinerarios y Ubicaciones',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                      'Crear, editar tipo de terreno (puente/vaguada/umbría) e importar/exportar'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: widget.onAbrirItinerarios,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.send_to_mobile,
                      color: Color(0xFF0088CC)),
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
                      'Modelo físico de pavimento, criterios de salmuera y licencia'),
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
                    '1. Horario nocturno y persistencia en umbrías',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Si aparece nieve, lluvia engelante o cencellada antes de la hora de inicio, la ventana se adelantará automáticamente a la hora actual.',
                    style: TextStyle(fontSize: 12.2, color: Colors.black54),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _horaInicio,
                          decoration: const InputDecoration(
                            labelText: 'Inicio (Hoy)',
                            helperText: 'Recomendado: 22:00',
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
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _horaFin,
                          decoration: const InputDecoration(
                            labelText: 'Fin (Mañana)',
                            helperText: 'Recomendado: 09:00',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: List.generate(15, (i) => i)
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
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    value: _horasExtraUmbria,
                    decoration: const InputDecoration(
                      labelText: 'Horas extra tras amanecer en puntos con Umbría',
                      helperText: 'Recomendado: +1 h',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [0, 1, 2, 3]
                        .map((h) => DropdownMenuItem(
                              value: h,
                              child: Text(h == 0 ? 'Sin ampliación (0 h)' : '+$h h'),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _horasExtraUmbria = v);
                    },
                  ),

                  const Divider(height: 28),
                  const Text(
                    '2. Umbrales del semáforo sobre Tª de Firme (°C)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Se evalúan sobre la temperatura estimada de la calzada cuando existe humedad o lluvia previa. La helada seca pura queda en Amarillo informativo.',
                    style: TextStyle(fontSize: 12.2, color: Colors.black54),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _verdeAmarilloCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration: const InputDecoration(
                      labelText: '🟢 / 🟡 Frontera Verde a Amarillo (°C)',
                      helperText: 'Recomendado: 2.0 °C',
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
                      labelText: '🟡 / 🟠 Punto de congelación en firme (°C)',
                      helperText: 'Recomendado: 0.0 °C',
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
                      labelText: '🟠 / 🔴 Helada severa / límite NaCl solo (°C)',
                      helperText: 'Recomendado: -5.0 °C',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),

                  const Divider(height: 28),
                  const Text(
                    '3. Enfriamiento radiativo por tipo de terreno (°C)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Caída térmica máxima del pavimento bajo cielo despejado y viento en calma.',
                    style: TextStyle(fontSize: 12.2, color: Colors.black54),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _caidaCalzadaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Calzada normal (°C)',
                            helperText: 'Recomendado: 0.5',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _caidaEstructuraCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Estructura / Puente (°C)',
                            helperText: 'Recomendado: 2.5',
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
                          controller: _supVaguadaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Supl. Vaguada (°C)',
                            helperText: 'Recomendado: 1.0',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _supUmbriaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Supl. Umbría (°C)',
                            helperText: 'Recomendado: 1.0',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _topeAcumuladoCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Tope máximo caída acumulada simultánea (°C)',
                      helperText: 'Recomendado: 3.0 °C',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),

                  const Divider(height: 28),
                  const Text(
                    '4. Inercia térmica del pavimento y recarga solar diurna',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Integra la memoria térmica desde el amanecer previo. La ganancia solar se anula automáticamente en puntos marcados como Umbría.',
                    style: TextStyle(fontSize: 12.2, color: Colors.black54),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _inerciaCalzadaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Inercia calzada (h)',
                            helperText: 'Recomendado: 3.5',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _inerciaEstructuraCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Inercia puente (h)',
                            helperText: 'Recomendado: 1.2',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _gananciaSolarCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Recarga sol (°C)',
                            helperText: 'Recomendado: 7.0',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const Divider(height: 28),
                  const Text(
                    '5. Freno atmosférico (nubes 3 capas), escarcha y lluvia',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pesos de efecto manta infrarroja por altura nubosa para calcular la Nubosidad Efectiva (%).',
                    style: TextStyle(fontSize: 12.2, color: Colors.black54),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pesoBajasCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Peso N. Bajas (%)',
                            helperText: 'Recom.: 100',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _pesoMediasCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Peso N. Medias (%)',
                            helperText: 'Recom.: 55',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _pesoAltasCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Peso N. Altas (%)',
                            helperText: 'Recom.: 20',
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
                          controller: _vientoFrenoCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Viento freno rad. (km/h)',
                            helperText: 'Recomendado: 16',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _nubesFrenoCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Nub. efectiva freno (%)',
                            helperText: 'Recomendado: 70',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _nubesFrenoCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Nubes bajas freno (%)',
                            helperText: 'Recomendado: 70',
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
                          controller: _margenEscarchaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Margen P. Escarcha (°C)',
                            helperText: 'Recomendado: 0.3',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _hrSaturacionCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'HR saturación (%)',
                            helperText: 'Recomendado: 95',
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
                          controller: _horasLluviaPrevCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Ventana tarde (h)',
                            helperText: 'Recomendado: 6',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _lluviaDiurnaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Lluvia tarde (mm)',
                            helperText: 'Recomendado: 0.5',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _lluviaNocturnaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Lluvia noche (mm)',
                            helperText: 'Recomendado: 0.2',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: _restaurarRecomendados,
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
// PANTALLA DE GESTIÓN DE ITINERARIOS, EDICIÓN DE PUNTOS E IMPORTAR / EXPORTAR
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
            hintText: 'Ej: Sector AB-1',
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

  void _renombrarItinerarioActual() {
    if (_lista.isEmpty) return;
    final actual = _lista[_indiceActivo];
    final ctrl = TextEditingController(text: actual.nombre);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renombrar Itinerario'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Nombre del sector o ruta',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final nuevo = ctrl.text.trim();
              if (nuevo.isNotEmpty) {
                setState(() {
                  _lista[_indiceActivo] = Itinerario(
                    id: actual.id,
                    nombre: nuevo,
                    puntos: actual.puntos,
                  );
                });
                Navigator.pop(ctx);
              }
            },
            child: const Text('Guardar'),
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
      final Uint8List bytes = await archivo.readAsBytes();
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
                  subtitulo: 'Incluye tipo de terreno (compatible con Excel)',
                  onTap: () =>
                      setStateDialog(() => tipoExportacion = 'actual_csv'),
                ),
                _opcionRadio(
                  seleccionado: tipoExportacion == 'actual_json',
                  titulo: 'Itinerario actual en JSON («${actual.nombre}»)',
                  subtitulo: 'Para compartir este tramo completo',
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

  /// Diálogo unificado para Añadir (indiceEditar == null) o Editar una ubicación existente.
  void _mostrarDialogoPunto({int? indiceEditar}) {
    if (_lista.isEmpty) return;

    final PuntoRuta? existente =
        indiceEditar != null ? _lista[_indiceActivo].puntos[indiceEditar] : null;

    final nombreCtrl = TextEditingController(text: existente?.nombre ?? '');
    final latCtrl = TextEditingController(
        text: existente != null ? existente.latitud.toString() : '');
    final lonCtrl = TextEditingController(
        text: existente != null ? existente.longitud.toString() : '');
    final buscarCtrl = TextEditingController();

    bool esEstructura = existente?.esEstructura ?? false;
    bool esVaguada = existente?.esVaguada ?? false;
    bool esUmbria = existente?.esUmbria ?? false;

    List<ResultadoBusquedaLugar> sugerencias = [];
    bool buscando = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: Text(existente == null
              ? 'Añadir Ubicación'
              : 'Editar Ubicación'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('1. Buscar población o referencia (opcional):',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: buscarCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Ej: Ossa de Montiel, Hellín...',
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
                const Text('2. Nombre y coordenadas:',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: nombreCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Etiqueta (Ej: Hellín viaducto Minateda pk 66)',
                    border: OutlineInputBorder(),
                    isDense: true,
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
                          isDense: true,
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
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),
                const Text('3. Tipo de soporte (calzada vs. estructura):',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                _opcionRadio(
                  seleccionado: !esEstructura,
                  titulo: '🛣️ Calzada normal (terreno natural)',
                  subtitulo: 'Apoyada sobre suelo con mayor inercia térmica',
                  onTap: () => setStateDialog(() => esEstructura = false),
                ),
                _opcionRadio(
                  seleccionado: esEstructura,
                  titulo: '🌉 Estructura (puente / viaducto / paso sup.)',
                  subtitulo: 'Enfriamiento rápido por cara superior e inferior',
                  onTap: () => setStateDialog(() => esEstructura = true),
                ),
                const SizedBox(height: 6),
                const Text('4. Condicionantes adicionales (combinables):',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: esVaguada,
                  title: const Text('🏔️ Isla fría — Vaguada / fondo de valle',
                      style: TextStyle(fontSize: 13)),
                  subtitle: const Text('Acumulación nocturna de aire frío denso',
                      style: TextStyle(fontSize: 11.5)),
                  onChanged: (v) =>
                      setStateDialog(() => esVaguada = v ?? false),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: esUmbria,
                  title: const Text('🌑 Isla fría — Umbría',
                      style: TextStyle(fontSize: 13)),
                  subtitle: const Text(
                      'Menor insolación diurna y deshielo tardío',
                      style: TextStyle(fontSize: 11.5)),
                  onChanged: (v) => setStateDialog(() => esUmbria = v ?? false),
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
                  final nuevoPunto = PuntoRuta(
                    nombre: nombreCtrl.text.trim(),
                    latitud: lat,
                    longitud: lon,
                    esEstructura: esEstructura,
                    esVaguada: esVaguada,
                    esUmbria: esUmbria,
                  );
                  setState(() {
                    if (indiceEditar == null) {
                      _lista[_indiceActivo].puntos.add(nuevoPunto);
                    } else {
                      _lista[_indiceActivo].puntos[indiceEditar] = nuevoPunto;
                    }
                  });
                  Navigator.pop(ctx);
                }
              },
              child: Text(existente == null ? 'Añadir' : 'Guardar cambios'),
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
                          key: ValueKey(
                              'dd_${_lista.length}_${_indiceActivo}_${actual?.nombre}'),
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
                const SizedBox(width: 4),
                IconButton.filled(
                  tooltip: 'Nuevo itinerario',
                  onPressed: _crearNuevoItinerario,
                  icon: const Icon(Icons.add),
                ),
                if (actual != null) ...[
                  IconButton(
                    tooltip: 'Renombrar itinerario',
                    onPressed: _renombrarItinerarioActual,
                    icon: const Icon(Icons.edit_outlined,
                        color: Color(0xFF0F2942)),
                  ),
                  IconButton(
                    tooltip: 'Eliminar itinerario',
                    onPressed: _confirmarEliminarItinerario,
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                  ),
                ],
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
                    onPressed: () => _mostrarDialogoPunto(),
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
                            horizontal: 6, vertical: 6),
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
                              radius: 13,
                              child: Text('${i + 1}',
                                  style: const TextStyle(fontSize: 11.5)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.nombre,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.8)),
                                  Text(
                                    '${p.resumenTerrenoCorto} · (${p.latitud}, ${p.longitud})',
                                    style: TextStyle(
                                      fontSize: 11.2,
                                      color: p.tieneEspecialExposicion
                                          ? const Color(0xFF1565C0)
                                          : Colors.black54,
                                      fontWeight: p.tieneEspecialExposicion
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                    ),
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
                                    size: 21,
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
                                    size: 21,
                                    color: i < actual.puntos.length - 1
                                        ? const Color(0xFF0F2942)
                                        : Colors.black26,
                                  ),
                                ),
                              ],
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Editar ubicación y tipo de terreno',
                              icon: const Icon(Icons.edit_outlined,
                                  color: Color(0xFF0F2942), size: 20),
                              onPressed: () =>
                                  _mostrarDialogoPunto(indiceEditar: i),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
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
