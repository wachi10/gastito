/// Una persona con la que el usuario tiene préstamos o deudas (ej. Carlos).
///
/// Llega desde la API (MySQL) con su saldo ya calculado:
///   saldo > 0 -> la persona me debe   |   saldo < 0 -> yo le debo
class Persona {
  final int id;
  final String nombre;
  final String? telefono; // Opcional.
  final double saldo;
  final int deudasPendientes;

  const Persona({
    required this.id,
    required this.nombre,
    this.telefono,
    required this.saldo,
    required this.deudasPendientes,
  });

  /// Crea una Persona a partir del JSON de la API (S18).
  factory Persona.fromJson(Map<String, dynamic> json) {
    return Persona(
      id: json['id'] as int,
      nombre: json['nombre'] as String,
      telefono: json['telefono'] as String?,
      saldo: (json['saldo'] as num).toDouble(),
      deudasPendientes: json['deudas_pendientes'] as int,
    );
  }
}