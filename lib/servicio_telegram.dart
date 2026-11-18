import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

class ServicioTelegram {
  static Future<void> enviarParteConInfografia({
    required String token,
    required String chatId,
    required Uint8List imagenPng,
    required String pieDeFoto,
  }) async {
    final uri = Uri.parse('https://api.telegram.org/bot${token.trim()}/sendPhoto');
    final peticion = http.MultipartRequest('POST', uri);

    peticion.fields['chat_id'] = chatId.trim();
    peticion.fields['caption'] = pieDeFoto.length > 1000
        ? '${pieDeFoto.substring(0, 995)}...'
        : pieDeFoto;

    peticion.files.add(
      http.MultipartFile.fromBytes(
        'photo',
        imagenPng,
        filename: 'parte_vialidad.png',
      ),
    );

    final respuestaStream = await peticion.send().timeout(const Duration(seconds: 25));
    final respuesta = await http.Response.fromStream(respuestaStream);

    if (respuesta.statusCode != 200) {
      String detalle = respuesta.body;
      try {
        final jsonErr = jsonDecode(respuesta.body);
        detalle = jsonErr['description'] ?? respuesta.body;
      } catch (_) {}
      throw Exception('Error de Telegram: $detalle');
    }
  }
}