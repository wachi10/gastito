import '../models/deuda.dart';
import '../services/preferencias_service.dart';
import 'api_cliente.dart';

/// Peticiones a la API sobre las deudas.
class DeudaApi {
  final ApiCliente _api = ApiCliente.instancia;
  final PreferenciasService _preferencias = PreferenciasService();

  /// Arma "/api/v1/usuarios/{id}" con el id de la sesión guardada.
  Future<String> _rutaUsuario() async {
    final usuario = await _preferencias.obtenerSesion();
    if (usuario == null) {
      throw ApiException('Tu sesión terminó. Vuelve a iniciar sesión.');
    }
    return '/api/v1/usuarios/${usuario.id}';
  }

  /// GET -> historial de deudas de una persona (más recientes primero).
  Future<List<Deuda>> listar(int personaId) async {
    final json = await _api.get('${await _rutaUsuario()}/personas/$personaId/deudas');
    return (json as List)
        .map((elemento) => Deuda.fromJson(elemento as Map<String, dynamic>))
        .toList();
  }

  /// POST -> 201 con la deuda creada.
  Future<Deuda> crear(
      int personaId, {
        required String tipo,
        required double monto,
        required String concepto,
        required DateTime fecha,
        required bool pagada,
      }) async {
    final json = await _api.post(
      '${await _rutaUsuario()}/personas/$personaId/deudas',
      cuerpo: Deuda.cuerpo(
        tipo: tipo,
        monto: monto,
        concepto: concepto,
        fecha: fecha,
        pagada: pagada,
      ),
    );
    return Deuda.fromJson(json as Map<String, dynamic>);
  }

  /// PUT -> 200 con la deuda actualizada.
  Future<Deuda> actualizar(
      int deudaId, {
        required String tipo,
        required double monto,
        required String concepto,
        required DateTime fecha,
        required bool pagada,
      }) async {
    final json = await _api.put(
      '${await _rutaUsuario()}/deudas/$deudaId',
      cuerpo: Deuda.cuerpo(
        tipo: tipo,
        monto: monto,
        concepto: concepto,
        fecha: fecha,
        pagada: pagada,
      ),
    );
    return Deuda.fromJson(json as Map<String, dynamic>);
  }

  /// DELETE -> 204.
  Future<void> eliminar(int deudaId) async {
    await _api.delete('${await _rutaUsuario()}/deudas/$deudaId');
  }
}