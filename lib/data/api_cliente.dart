import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../services/preferencias_service.dart';

/// Error "amigable" al hablar con la API, listo para mostrar al usuario.
class ApiException implements Exception {
  final String mensaje;
  final int? codigoHttp; // null si ni siquiera hubo respuesta (sin conexión).

  ApiException(this.mensaje, {this.codigoHttp});

  @override
  String toString() => mensaje;
}

/// Cliente HTTP de la app (S19).
///
/// - Usa UNA sola instancia de http.Client (Singleton) para reutilizar la
///   conexión con el servidor (Keep-Alive), como recomienda S19.
/// - Convierte los objetos a JSON y las respuestas JSON a Map/List (dart:convert).
/// - Pone un tiempo límite para que la app no se quede esperando para siempre.
/// - Traduce cualquier error en una ApiException con un mensaje claro.
class ApiCliente {
  ApiCliente._privado();
  static final ApiCliente instancia = ApiCliente._privado();

  final http.Client _cliente = http.Client();
  final PreferenciasService _preferencias = PreferenciasService();

  static const Duration _tiempoLimite = Duration(seconds: 10);
  static const Map<String, String> _encabezados = {
    'Content-Type': 'application/json; charset=utf-8',
    'Accept': 'application/json',
  };

  // ---------------- Métodos públicos ----------------

  Future<dynamic> get(String ruta) => _enviar('GET', ruta);

  Future<dynamic> post(String ruta, {Object? cuerpo}) =>
      _enviar('POST', ruta, cuerpo: cuerpo);

  Future<dynamic> put(String ruta, {Object? cuerpo}) =>
      _enviar('PUT', ruta, cuerpo: cuerpo);

  Future<dynamic> delete(String ruta) => _enviar('DELETE', ruta);

  /// Llama a la ruta "/" de la API. Devuelve su mensaje si responde.
  Future<String> probarConexion() async {
    final respuesta = await get('/');
    if (respuesta is Map && respuesta['mensaje'] is String) {
      return respuesta['mensaje'] as String;
    }
    return 'Servidor conectado';
  }

  // ---------------- Funcionamiento interno ----------------

  Future<dynamic> _enviar(String metodo, String ruta, {Object? cuerpo}) async {
    final base = await _preferencias.obtenerUrlServidor();
    if (base.isEmpty) {
      throw ApiException('Configura la dirección del servidor en Ajustes.');
    }

    final uri = Uri.parse('$base$ruta');
    final cuerpoJson = cuerpo == null ? null : jsonEncode(cuerpo);
    debugPrint('[API] $metodo $uri');

    http.Response respuesta;
    try {
      if (metodo == 'GET') {
        respuesta = await _cliente.get(uri, headers: _encabezados).timeout(_tiempoLimite);
      } else if (metodo == 'POST') {
        respuesta = await _cliente
            .post(uri, headers: _encabezados, body: cuerpoJson)
            .timeout(_tiempoLimite);
      } else if (metodo == 'PUT') {
        respuesta = await _cliente
            .put(uri, headers: _encabezados, body: cuerpoJson)
            .timeout(_tiempoLimite);
      } else {
        respuesta = await _cliente.delete(uri, headers: _encabezados).timeout(_tiempoLimite);
      }
    } on TimeoutException {
      throw ApiException(
          'El servidor tardó demasiado en responder. Revisa que esté encendido.');
    } on SocketException {
      throw ApiException('No se pudo conectar con el servidor. Revisa que estés '
          'en la misma red Wi-Fi y que el servidor esté encendido.');
    } on http.ClientException {
      throw ApiException('No se pudo conectar con el servidor.');
    } on FormatException {
      throw ApiException('La dirección del servidor no es válida.');
    }

    return _procesar(respuesta);
  }

  /// Revisa el código HTTP: 2xx = éxito; cualquier otro = error.
  dynamic _procesar(http.Response respuesta) {
    // utf8.decode respeta los acentos y la ñ.
    final texto = utf8.decode(respuesta.bodyBytes);
    debugPrint('[API] Respuesta ${respuesta.statusCode}');

    if (respuesta.statusCode >= 200 && respuesta.statusCode < 300) {
      if (texto.isEmpty) return null; // Ej. 204 No Content al eliminar.
      return jsonDecode(texto);
    }

    throw ApiException(
      _mensajeDeError(respuesta.statusCode, texto),
      codigoHttp: respuesta.statusCode,
    );
  }

  /// La API manda los errores como {"detail": "mensaje"}.
  /// Los errores de validación (422) mandan una lista en "detail".
  String _mensajeDeError(int codigo, String texto) {
    try {
      final json = jsonDecode(texto);
      final detalle = json['detail'];
      if (detalle is String) return detalle;
      if (detalle is List && detalle.isNotEmpty) {
        return 'Datos inválidos: ${detalle.first['msg']}';
      }
    } catch (_) {
      // La respuesta no era JSON: usamos un mensaje general.
    }

    if (codigo == 404) return 'No se encontró la información.';
    if (codigo >= 500) return 'Ocurrió un error en el servidor.';
    return 'Ocurrió un error inesperado ($codigo).';
  }
}