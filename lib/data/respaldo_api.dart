import '../models/movimiento.dart';
import '../models/respaldo.dart';
import '../services/preferencias_service.dart';
import 'api_cliente.dart';

/// Peticiones a la API para subir y descargar el respaldo de movimientos.
class RespaldoApi {
  final ApiCliente _api = ApiCliente.instancia;
  final PreferenciasService _preferencias = PreferenciasService();

  /// Arma "/api/v1/usuarios/{id}/respaldo" con el id de la sesión guardada.
  Future<String> _ruta() async {
    final usuario = await _preferencias.obtenerSesion();
    if (usuario == null) {
      throw ApiException('Tu sesión terminó. Vuelve a iniciar sesión.');
    }
    return '/api/v1/usuarios/${usuario.id}/respaldo';
  }

  /// POST -> 201. Sube todos los movimientos (reemplaza el respaldo anterior).
  Future<Respaldo> subir(List<Movimiento> movimientos) async {
    final json = await _api.post(
      await _ruta(),
      cuerpo: {
        'movimientos': movimientos.map(Respaldo.movimientoAJson).toList(),
      },
    );
    return Respaldo.fromJson(json as Map<String, dynamic>);
  }

  /// GET -> 200. Descarga el último respaldo.
  Future<Respaldo> obtener() async {
    final json = await _api.get(await _ruta());
    return Respaldo.fromJson(json as Map<String, dynamic>);
  }
}