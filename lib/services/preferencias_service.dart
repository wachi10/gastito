import 'package:shared_preferences/shared_preferences.dart';

import '../models/usuario.dart';

/// Guarda datos pequeños de configuración con SharedPreferences (S20):
/// la dirección del servidor y la sesión del usuario.
///
/// SharedPreferences guarda pares clave-valor. Es ideal para ajustes,
/// no para registros grandes (para eso usamos SQLite).
class PreferenciasService {
  // Claves con las que se guarda cada dato.
  static const String _claveUrl = 'url_servidor';
  static const String _claveUsuarioId = 'usuario_id';
  static const String _claveNombre = 'usuario_nombre';
  static const String _claveCorreo = 'usuario_correo';

  // ---------------- Dirección del servidor ----------------

  Future<String> obtenerUrlServidor() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_claveUrl) ?? '';
  }

  Future<void> guardarUrlServidor(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveUrl, normalizarUrl(url));
  }

  /// Limpia lo que escribió el usuario:
  /// "192.168.1.70:8000/" -> "http://192.168.1.70:8000"
  static String normalizarUrl(String url) {
    var limpia = url.trim();
    if (limpia.isEmpty) return limpia;
    if (!limpia.startsWith('http://') && !limpia.startsWith('https://')) {
      limpia = 'http://$limpia';
    }
    while (limpia.endsWith('/')) {
      limpia = limpia.substring(0, limpia.length - 1);
    }
    return limpia;
  }

  // ---------------- Sesión ----------------

  Future<void> guardarSesion(Usuario usuario) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_claveUsuarioId, usuario.id);
    await prefs.setString(_claveNombre, usuario.nombre);
    await prefs.setString(_claveCorreo, usuario.correo);
  }

  /// Devuelve el usuario guardado, o null si nadie ha iniciado sesión.
  Future<Usuario?> obtenerSesion() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getInt(_claveUsuarioId);
    if (id == null) return null;
    return Usuario(
      id: id,
      nombre: prefs.getString(_claveNombre) ?? '',
      correo: prefs.getString(_claveCorreo) ?? '',
    );
  }

  /// Solo el id del usuario que inició sesión (o null si no hay sesión).
  /// Lo usan los repositorios de SQLite para filtrar los datos por cuenta.
  Future<int?> obtenerUsuarioId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_claveUsuarioId);
  }

  Future<void> cerrarSesion() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_claveUsuarioId);
    await prefs.remove(_claveNombre);
    await prefs.remove(_claveCorreo);
  }
}