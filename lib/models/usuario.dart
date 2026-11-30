/// Usuario que inició sesión en la app.
///
/// Llega desde la API como JSON: {"id": 1, "nombre": "Pablo", "correo": "..."}
class Usuario {
  final int id;
  final String nombre;
  final String correo;

  const Usuario({required this.id, required this.nombre, required this.correo});

  /// Crea un Usuario a partir del JSON que responde la API (S18).
  factory Usuario.fromJson(Map<String, dynamic> json) {
    return Usuario(
      id: json['id'] as int,
      nombre: json['nombre'] as String,
      correo: json['correo'] as String,
    );
  }
}