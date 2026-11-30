import '../models/usuario.dart';
import 'api_cliente.dart';

/// Peticiones a la API relacionadas con las cuentas de usuario.
///
/// Solo arma la ruta y el cuerpo de cada petición; el envío, el tiempo
/// límite y los errores los maneja ApiCliente.
class UsuarioApi {
  final ApiCliente _api = ApiCliente.instancia;

  /// POST /api/v1/usuarios/registro  ->  201 con el usuario creado.
  Future<Usuario> registrar({
    required String nombre,
    required String correo,
    required String password,
  }) async {
    final json = await _api.post(
      '/api/v1/usuarios/registro',
      cuerpo: {'nombre': nombre, 'correo': correo, 'password': password},
    );
    return Usuario.fromJson(json as Map<String, dynamic>);
  }

  /// POST /api/v1/usuarios/login  ->  200 con el usuario, o 401 si no coincide.
  Future<Usuario> iniciarSesion({
    required String correo,
    required String password,
  }) async {
    final json = await _api.post(
      '/api/v1/usuarios/login',
      cuerpo: {'correo': correo, 'password': password},
    );
    return Usuario.fromJson(json as Map<String, dynamic>);
  }
}