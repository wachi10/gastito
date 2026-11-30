import '../models/persona.dart';
import '../services/preferencias_service.dart';
import 'api_cliente.dart';

/// Peticiones a la API sobre las personas del usuario que inició sesión.
class PersonaApi {
  final ApiCliente _api = ApiCliente.instancia;
  final PreferenciasService _preferencias = PreferenciasService();

  /// Arma "/api/v1/usuarios/{id}/personas" con el id de la sesión guardada.
  Future<String> _rutaPersonas() async {
    final usuario = await _preferencias.obtenerSesion();
    if (usuario == null) {
      throw ApiException('Tu sesión terminó. Vuelve a iniciar sesión.');
    }
    return '/api/v1/usuarios/${usuario.id}/personas';
  }

  /// GET -> lista de personas con su saldo.
  Future<List<Persona>> listar() async {
    final json = await _api.get(await _rutaPersonas());
    // La API responde una lista: cada elemento se convierte en Persona.
    return (json as List)
        .map((elemento) => Persona.fromJson(elemento as Map<String, dynamic>))
        .toList();
  }

  /// POST -> 201 con la persona creada.
  Future<Persona> crear({required String nombre, String? telefono}) async {
    final json = await _api.post(
      await _rutaPersonas(),
      cuerpo: {'nombre': nombre, 'telefono': telefono},
    );
    return Persona.fromJson(json as Map<String, dynamic>);
  }

  /// PUT -> 200 con la persona actualizada.
  Future<Persona> actualizar(
      int personaId, {
        required String nombre,
        String? telefono,
      }) async {
    final json = await _api.put(
      '${await _rutaPersonas()}/$personaId',
      cuerpo: {'nombre': nombre, 'telefono': telefono},
    );
    return Persona.fromJson(json as Map<String, dynamic>);
  }

  /// DELETE -> 204. MySQL borra también sus deudas (ON DELETE CASCADE).
  Future<void> eliminar(int personaId) async {
    await _api.delete('${await _rutaPersonas()}/$personaId');
  }

  /// POST .../saldar -> marca todas sus deudas como pagadas.
  Future<Persona> saldar(int personaId) async {
    final json = await _api.post('${await _rutaPersonas()}/$personaId/saldar');
    return Persona.fromJson(json as Map<String, dynamic>);
  }
}