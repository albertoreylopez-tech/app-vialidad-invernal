import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

class ServicioTelegram {
  static String _extraerErrorTelegram(String body, int statusCode) {
    try {
      final jsonErr = jsonDecode(body);
      if (jsonErr is Map<String, dynamic> && jsonErr['description'] != null) {
        return jsonErr['description'].toString();
      }
    } catch (_) {}
    return 'HTTP $statusCode:$body';
  }

  static int? _extraerRetryAfterSegundos(String body, int statusCode) {
    if (statusCode != 429) return null;
    try {
      final jsonErr = jsonDecode(body);
      if (jsonErr is Map<String, dynamic>) {
        final params = jsonErr['parameters'];
        if (params is Map<String, dynamic> && params['retry_after'] is num) {
          return (params['retry_after'] as num).toInt() + 1;
        }
      }
    } catch (_) {}
    return 3;
  }

  static Future<void> _enviarFotoIndividual({
    required String token,
    required String chatId,
    required Uint8List imagenPng,
    required String nombreArchivo,
  }) async {
    final uri =
        Uri.parse('https://api.telegram.org/bot${token.trim()}/sendPhoto');

    for (int intento = 0; intento < 2; intento++) {
      final peticion = http.MultipartRequest('POST', uri);
      peticion.fields['chat_id'] = chatId.trim();
      peticion.files.add(
        http.MultipartFile.fromBytes(
          'photo',
          Uint8List.fromList(imagenPng),
          filename: nombreArchivo,
        ),
      );

      try {
        final stream =
            await peticion.send().timeout(const Duration(seconds: 35));
        final respuesta = await http.Response.fromStream(stream);

        if (respuesta.statusCode == 200) return;

        final esperaSeg =
            _extraerRetryAfterSegundos(respuesta.body, respuesta.statusCode);
        if (esperaSeg != null && intento == 0) {
          await Future.delayed(Duration(seconds: esperaSeg));
          continue;
        }

        throw Exception(
          'Error Telegram (foto): ${_extraerErrorTelegram(respuesta.body, respuesta.statusCode)}',
        );
      } on TimeoutException {
        throw Exception('Tiempo de espera agotado al enviar la foto a Telegram.');
      } on SocketException {
        throw Exception(
          'Sin conexión a internet al intentar contactar con Telegram.',
        );
      }
    }
  }

  static Future<void> _enviarAlbumFotos({
    required String token,
    required String chatId,
    required List<Uint8List> imagenesPng,
    required int indiceInicial,
    required int marcaTiempoMs,
  }) async {
    final uri =
        Uri.parse('https://api.telegram.org/bot${token.trim()}/sendMediaGroup');

    for (int intento = 0; intento < 2; intento++) {
      final peticion = http.MultipartRequest('POST', uri);
      peticion.fields['chat_id'] = chatId.trim();

      final List<dynamic> mediaItems = [];
      for (int i = 0; i < imagenesPng.length; i++) {
        final numPag = indiceInicial + i + 1;
        final fieldName = 'foto_pag_$numPag';
        mediaItems.add({
          'type': 'photo',
          'media': 'attach://$fieldName',
        });
        peticion.files.add(
          http.MultipartFile.fromBytes(
            fieldName,
            Uint8List.fromList(imagenesPng[i]),
            filename: 'parte_vialidad_${marcaTiempoMs}_pag_$numPag.png',
          ),
        );
      }

      peticion.fields['media'] = jsonEncode(mediaItems);

      try {
        final stream =
            await peticion.send().timeout(const Duration(seconds: 45));
        final respuesta = await http.Response.fromStream(stream);

        if (respuesta.statusCode == 200) return;

        final esperaSeg =
            _extraerRetryAfterSegundos(respuesta.body, respuesta.statusCode);
        if (esperaSeg != null && intento == 0) {
          await Future.delayed(Duration(seconds: esperaSeg));
          continue;
        }

        throw Exception(
          'Error Telegram (álbum): ${_extraerErrorTelegram(respuesta.body, respuesta.statusCode)}',
        );
      } on TimeoutException {
        throw Exception(
            'Tiempo de espera agotado al enviar el álbum a Telegram.');
      } on SocketException {
        throw Exception(
          'Sin conexión a internet al intentar contactar con Telegram.',
        );
      }
    }
  }

  static Future<void> _enviarMensajeTexto({
    required String token,
    required String chatId,
    required String texto,
  }) async {
    final uri =
        Uri.parse('https://api.telegram.org/bot${token.trim()}/sendMessage');

    for (int intento = 0; intento < 2; intento++) {
      try {
        final respuesta = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'chat_id': chatId.trim(),
                'text': texto,
              }),
            )
            .timeout(const Duration(seconds: 25));

        if (respuesta.statusCode == 200) return;

        final esperaSeg =
            _extraerRetryAfterSegundos(respuesta.body, respuesta.statusCode);
        if (esperaSeg != null && intento == 0) {
          await Future.delayed(Duration(seconds: esperaSeg));
          continue;
        }

        throw Exception(
          'Error Telegram (texto): ${_extraerErrorTelegram(respuesta.body, respuesta.statusCode)}',
        );
      } on TimeoutException {
        throw Exception(
            'Tiempo de espera agotado al enviar el texto a Telegram.');
      } on SocketException {
        throw Exception(
          'Sin conexión a internet al intentar contactar con Telegram.',
        );
      }
    }
  }

  static Future<void> enviarParteCompleto({
    required String token,
    required String chatId,
    required List<Uint8List> imagenesPng,
    required List<String> bloquesTexto,
    void Function(String estado)? onProgreso,
  }) async {
    final int marcaTiempoMs = DateTime.now().millisecondsSinceEpoch;

    // 1. Enviar imágenes en álbumes ordenados de hasta 10 fotos
    if (imagenesPng.isNotEmpty) {
      const int maxFotosPorAlbum = 10;
      final int totalAlbumes = (imagenesPng.length / maxFotosPorAlbum).ceil();

      for (int a = 0; a < totalAlbumes; a++) {
        final inicio = a * maxFotosPorAlbum;
        final fin = (inicio + maxFotosPorAlbum > imagenesPng.length)
            ? imagenesPng.length
            : inicio + maxFotosPorAlbum;
        final loteFotos = imagenesPng.sublist(inicio, fin);

        onProgreso?.call(
          totalAlbumes > 1
              ? 'Enviando álbum ${a + 1} de$totalAlbumes...'
              : 'Enviando imágenes a Telegram...',
        );

        if (loteFotos.length == 1) {
          await _enviarFotoIndividual(
            token: token,
            chatId: chatId,
            imagenPng: loteFotos.first,
            nombreArchivo:
                'parte_vialidad_${marcaTiempoMs}_pag_${inicio + 1}.png',
          );
        } else {
          await _enviarAlbumFotos(
            token: token,
            chatId: chatId,
            imagenesPng: loteFotos,
            indiceInicial: inicio,
            marcaTiempoMs: marcaTiempoMs,
          );
        }

        await Future.delayed(const Duration(milliseconds: 800));
      }
    }

    // 2. Enviar bloques de texto independientes
    for (int t = 0; t < bloquesTexto.length; t++) {
      onProgreso?.call(
        bloquesTexto.length > 1
            ? 'Enviando parte escrito (${t + 1}/${bloquesTexto.length})...'
            : 'Enviando parte escrito...',
      );

      await _enviarMensajeTexto(
        token: token,
        chatId: chatId,
        texto: bloquesTexto[t],
      );

      if (t < bloquesTexto.length - 1) {
        await Future.delayed(const Duration(milliseconds: 800));
      }
    }
  }

  static Future<void> enviarDocumentoItinerario({
    required String token,
    required String chatId,
    required Uint8List bytesArchivo,
    required String nombreArchivo,
    String? descripcion,
  }) async {
    final uri =
        Uri.parse('https://api.telegram.org/bot${token.trim()}/sendDocument');
    final peticion = http.MultipartRequest('POST', uri);
    peticion.fields['chat_id'] = chatId.trim();
    if (descripcion != null && descripcion.isNotEmpty) {
      peticion.fields['caption'] = descripcion;
    }

    peticion.files.add(
      http.MultipartFile.fromBytes(
        'document',
        Uint8List.fromList(bytesArchivo),
        filename: nombreArchivo,
      ),
    );

    try {
      final stream = await peticion.send().timeout(const Duration(seconds: 25));
      final respuesta = await http.Response.fromStream(stream);

      if (respuesta.statusCode != 200) {
        throw Exception(
          'Error al enviar archivo a Telegram: ${_extraerErrorTelegram(respuesta.body, respuesta.statusCode)}',
        );
      }
    } on TimeoutException {
      throw Exception(
        'Tiempo de espera agotado al enviar el archivo a Telegram.',
      );
    } on SocketException {
      throw Exception(
        'Sin conexión a internet al intentar enviar el archivo.',
      );
    }
  }
}