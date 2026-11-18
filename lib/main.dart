import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'modelos.dart';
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
  final GlobalKey _claveInfografia = GlobalKey();

  List<Itinerario> _itinerarios = [];
  String? _itinerarioSeleccionadoId;
  List<PrediccionPunto> _predicciones = [];
  String _ultimaActualizacion = 'Sin datos aún';
  bool _modoOffline = false;
  bool _cargando = false;
  bool _enviandoTelegram = false;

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

  Future<void> _inicializarDatos() async {
    final prefs = await SharedPreferences.getInstance();
    _telegramToken = prefs.getString('tg_token') ?? '';
    _telegramChatId = prefs.getString('tg_chat_id') ?? '';

    final rawItinerarios = prefs.getString('itinerarios_v1');
    if (rawItinerarios != null) {
      final lista = jsonDecode(rawItinerarios) as List<dynamic>;
      _itinerarios = lista.map((e) => Itinerario.fromJson(e as Map<String, dynamic>)).toList();
    } else {
      _itinerarios = [
        Itinerario(
          id: 'ruta_demo_1',
          nombre: 'Tramo Ejemplo (Puerto de Somosierra)',
          puntos: [
            PuntoRuta(nombre: 'PK 50+000 - Base Conservación', latitud: 40.9912, longitud: -3.6358),
            PuntoRuta(nombre: 'PK 76+500 - Viaducto Buitrago', latitud: 41.0021, longitud: -3.6214),
            PuntoRuta(nombre: 'PK 91+200 - Alto de Somosierra', latitud: 41.1325, longitud: -3.5819),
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
    final cacheKey = 'cache_clima_${actual.id}';
    final cacheHoraKey = 'cache_hora_${actual.id}';

    try {
      final futuros = actual.puntos.map((p) => ServicioClima.obtenerPrediccionPunto(p));
      final resultados = await Future.wait(futuros);

      final ahora = DateTime.now();
      final marcaTiempo =
          '${ahora.day.toString().padLeft(2, '0')}/${ahora.month.toString().padLeft(2, '0')} '
          '${ahora.hour.toString().padLeft(2, '0')}:${ahora.minute.toString().padLeft(2, '0')}';

      await prefs.setString(cacheKey, jsonEncode(resultados.map((r) => r.toJson()).toList()));
      await prefs.setString(cacheHoraKey, marcaTiempo);

      setState(() {
        _predicciones = resultados;
        _ultimaActualizacion = marcaTiempo;
        _modoOffline = false;
        _cargando = false;
      });
    } catch (e) {
      final rawCache = prefs.getString(cacheKey);
      final horaCache = prefs.getString(cacheHoraKey) ?? 'Desconocida';
      if (rawCache != null) {
        final lista = jsonDecode(rawCache) as List<dynamic>;
        setState(() {
          _predicciones = lista
              .map((item) => PrediccionPunto.fromJson(item as Map<String, dynamic>))
              .toList();
          _ultimaActualizacion = horaCache;
          _modoOffline = true;
          _cargando = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Sin conexión: mostrando última previsión guardada en caché.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      } else {
        setState(() => _cargando = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error al obtener datos: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  String _generarTextoResumen() {
    final actual = _itinerarioActual;
    if (actual == null || _predicciones.isEmpty) return '';

    final sb = StringBuffer();
    sb.writeln('❄️ PARTE VIALIDAD INVERNAL');
    sb.writeln('🛣️ ${actual.nombre}');
    sb.writeln('🕒 Emisión: $_ultimaActualizacion\n');

    for (final p in _predicciones) {
      final icono = p.nivelAlerta == NivelAlerta.rojo
          ? '🔴'
          : (p.nivelAlerta == NivelAlerta.amarillo ? '🟡' : '🟢');
      sb.writeln('$icono ${p.punto.nombre}');
      sb.writeln('   • Mín: ${p.tempMinMadrugada.toStringAsFixed(1)}°C (${p.horaFechaMin}) | Máx: ${p.tempMaxJornada.toStringAsFixed(1)}°C');
      sb.writeln('   • Estado: ${p.descripcionMeteoro} | Viento: ${p.rachaVientoMax.round()} km/h');
    }
    return sb.toString();
  }

  Future<void> _capturarYEnviarTelegram() async {
    if (_telegramToken.isEmpty || _telegramChatId.isEmpty) {
      _mostrarDialogoTelegram();
      return;
    }
    if (_predicciones.isEmpty) return;

    setState(() => _enviandoTelegram = true);

    try {
      final boundary =
          _claveInfografia.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final ui.Image imagen = await boundary.toImage(pixelRatio: 2.5);
      final ByteData? byteData = await imagen.toByteData(format: ui.ImageByteFormat.png);
      final Uint8List pngBytes = byteData!.buffer.asUint8List();

      await ServicioTelegram.enviarParteConInfografia(
        token: _telegramToken,
        chatId: _telegramChatId,
        imagenPng: pngBytes,
        pieDeFoto: _generarTextoResumen(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Parte gráfico enviado correctamente a Telegram'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _enviandoTelegram = false);
    }
  }

  void _mostrarDialogoTelegram() {
    final tokenCtrl = TextEditingController(text: _telegramToken);
    final chatCtrl = TextEditingController(text: _telegramChatId);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Configurar Bot de Telegram'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Introduce los datos obtenidos en @BotFather y @userinfobot. Se guardan solo en tu teléfono.',
                style: TextStyle(fontSize: 13, color: Colors.black54),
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
                  hintText: '987654321',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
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

  @override
  Widget build(BuildContext context) {
    final actual = _itinerarioActual;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F4F8),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F2942),
        foregroundColor: Colors.white,
        title: const Text('Vialidad Invernal', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'Gestionar Itinerarios',
            icon: const Icon(Icons.edit_road),
            onPressed: _abrirGestorItinerarios,
          ),
          IconButton(
            tooltip: 'Configurar Telegram',
            icon: const Icon(Icons.send_to_mobile),
            onPressed: _mostrarDialogoTelegram,
          ),
          IconButton(
            tooltip: 'Actualizar previsión',
            icon: const Icon(Icons.refresh),
            onPressed: _cargando ? null : _consultarMeteorologia,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: const Color(0xFF173B5E),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.route, color: Colors.white70, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: _itinerarios.isEmpty
                      ? const Text('Sin itinerarios', style: TextStyle(color: Colors.white))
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
                              .map((it) => DropdownMenuItem(value: it.id, child: Text(it.nombre)))
                              .toList(),
                          onChanged: (nuevoId) async {
                            if (nuevoId != null) {
                              setState(() => _itinerarioSeleccionadoId = nuevoId);
                              await _guardarItinerarios();
                              await _consultarMeteorologia();
                            }
                          },
                        ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _cargando
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: RepaintBoundary(
                      key: _claveInfografia,
                      child: Container(
                        color: const Color(0xFFF0F4F8),
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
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
                                      const Text(
                                        '❄️ PARTE DE VIALIDAD INVERNAL',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                      ),
                                      if (_modoOffline)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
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
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    actual?.nombre ?? 'Sin ruta seleccionada',
                                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Actualizado: $_ultimaActualizacion (Hora local)',
                                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (_predicciones.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'Pulsa el icono de carretera arriba a la derecha para añadir puntos kilométricos.',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ..._predicciones.map((pred) => _TarjetaPuntoClima(prediccion: pred)),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0088CC),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: (_cargando || _enviandoTelegram || _predicciones.isEmpty)
                      ? null
                      : _capturarYEnviarTelegram,
                  icon: _enviandoTelegram
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  label: Text(
                    _enviandoTelegram
                        ? 'Generando infografía y enviando...'
                        : 'Enviar Parte Gráfico a Telegram',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaPuntoClima extends StatelessWidget {
  final PrediccionPunto prediccion;

  const _TarjetaPuntoClima({required this.prediccion});

  @override
  Widget build(BuildContext context) {
    final Color colorBorde;
    final Color colorFondoEtiqueta;
    final String textoAlerta;

    switch (prediccion.nivelAlerta) {
      case NivelAlerta.rojo:
        colorBorde = const Color(0xFFD32F2F);
        colorFondoEtiqueta = const Color(0xFFFFEBEE);
        textoAlerta = 'ALERTA HELADA / NIEVE';
        break;
      case NivelAlerta.amarillo:
        colorBorde = const Color(0xFFF57C00);
        colorFondoEtiqueta = const Color(0xFFFFF3E0);
        textoAlerta = 'PRECAUCIÓN';
        break;
      case NivelAlerta.verde:
        colorBorde = const Color(0xFF2E7D32);
        colorFondoEtiqueta = const Color(0xFFE8F5E9);
        textoAlerta = 'NORMAL';
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: colorBorde, width: 6)),
        boxShadow: const [
          BoxShadow(color: Color(0x12000000), blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  prediccion.punto.nombre,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colorFondoEtiqueta,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  textoAlerta,
                  style: TextStyle(
                    color: colorBorde,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MÍNIMA MADRUGADA',
                      style: TextStyle(fontSize: 10, color: Colors.black54, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${prediccion.tempMinMadrugada.toStringAsFixed(1)} °C',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: prediccion.tempMinMadrugada <= 0.5
                            ? const Color(0xFFD32F2F)
                            : const Color(0xFF0F2942),
                      ),
                    ),
                    Text(
                      'Local: ${prediccion.horaFechaMin}',
                      style: const TextStyle(fontSize: 11, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MÁXIMA JORNADA',
                      style: TextStyle(fontSize: 10, color: Colors.black54, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${prediccion.tempMaxJornada.toStringAsFixed(1)} °C',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    Text(
                      'Local: ${prediccion.horaFechaMax}',
                      style: const TextStyle(fontSize: 11, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F9FC),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '☁️ ${prediccion.descripcionMeteoro}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '💨 ${prediccion.rachaVientoMax.round()} km/h  '
                  '${prediccion.nieveTotalCm > 0 ? "❄️ ${prediccion.nieveTotalCm} cm" : "💧 ${prediccion.lluviaTotalMm} mm"}',
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PantallaGestorItinerarios extends StatefulWidget {
  final List<Itinerario> itinerarios;
  final Future<void> Function(List<Itinerario>, String?) onGuardar;

  const PantallaGestorItinerarios({
    super.key,
    required this.itinerarios,
    required this.onGuardar,
  });

  @override
  State<PantallaGestorItinerarios> createState() => _PantallaGestorItinerariosState();
}

class _PantallaGestorItinerariosState extends State<PantallaGestorItinerarios> {
  late List<Itinerario> _lista;
  int _indiceActivo = 0;

  @override
  void initState() {
    super.initState();
    _lista = widget.itinerarios
        .map((it) => Itinerario(id: it.id, nombre: it.nombre, puntos: List.from(it.puntos)))
        .toList();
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
            hintText: 'Ej: A-52 Tramo A Gudiña - Padornelo',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                setState(() {
                  _lista.add(Itinerario(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    nombre: ctrl.text.trim(),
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
          title: const Text('Añadir Punto al Itinerario'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('1. Buscar población o puerto por nombre:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: buscarCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Ej: Piedrafita, Pajares...',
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
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.search),
                      onPressed: () async {
                        setStateDialog(() => buscando = true);
                        final res = await ServicioClima.buscarLugarPorNombre(buscarCtrl.text);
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
                                subtitle: Text('${s.region} (${s.latitud}, ${s.longitud})'),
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
                const Text('2. Datos del punto kilométrico:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: nombreCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Etiqueta (Ej: PK 42+100 Viaducto)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: latCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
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
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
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
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final lat = double.tryParse(latCtrl.text.replaceAll(',', '.').trim());
                final lon = double.tryParse(lonCtrl.text.replaceAll(',', '.').trim());
                if (nombreCtrl.text.trim().isNotEmpty && lat != null && lon != null) {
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
        title: const Text('Itinerarios y Puntos'),
        actions: [
          TextButton.icon(
            onPressed: () async {
              final idSel = actual?.id;
              await widget.onGuardar(_lista, idSel);
              if (context.mounted) Navigator.pop(context);
            },
            icon: const Icon(Icons.check, color: Colors.white),
            label: const Text('GUARDAR', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _lista.isEmpty
                      ? const Text('No hay itinerarios creados')
                      : DropdownButtonFormField<int>(
                          value: _indiceActivo,
                          decoration: const InputDecoration(
                            labelText: 'Seleccionar itinerario',
                            border: OutlineInputBorder(),
                          ),
                          items: List.generate(
                            _lista.length,
                            (i) => DropdownMenuItem(value: i, child: Text(_lista[i].nombre)),
                          ),
                          onChanged: (val) {
                            if (val != null) setState(() => _indiceActivo = val);
                          },
                        ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Nuevo itinerario',
                  onPressed: _crearNuevoItinerario,
                  icon: const Icon(Icons.add),
                ),
                if (actual != null)
                  IconButton(
                    tooltip: 'Eliminar itinerario',
                    onPressed: () {
                      setState(() {
                        _lista.removeAt(_indiceActivo);
                        _indiceActivo = 0;
                      });
                    },
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (actual != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Puntos ordenados (${actual.puntos.length}):',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  FilledButton.tonalIcon(
                    onPressed: _anadirPunto,
                    icon: const Icon(Icons.add_location_alt),
                    label: const Text('Añadir punto'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ReorderableListView.builder(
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
                      key: ValueKey('${p.nombre}_$i'),
                      child: ListTile(
                        leading: CircleAvatar(child: Text('${i + 1}')),
                        title: Text(p.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('Lat: ${p.latitud}, Lon: ${p.longitud}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, color: Colors.red),
                          onPressed: () => setState(() => actual.puntos.removeAt(i)),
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