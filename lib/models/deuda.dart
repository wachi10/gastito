/// Un préstamo o una deuda con una persona.
class Deuda {
  // Valores permitidos para "tipo" (los mismos que valida la API).
  static const String tipoMeDebe = 'me_debe'; // La persona me debe a mí.
  static const String tipoLeDebo = 'le_debo'; // Yo le debo a la persona.

  final int id;
  final int personaId;
  final String tipo;
  final double monto;
  final String concepto;
  final DateTime fecha;
  final bool pagada;

  const Deuda({
    required this.id,
    required this.personaId,
    required this.tipo,
    required this.monto,
    required this.concepto,
    required this.fecha,
    required this.pagada,
  });

  bool get meDebe => tipo == tipoMeDebe;

  /// Crea una Deuda a partir del JSON de la API (S18).
  factory Deuda.fromJson(Map<String, dynamic> json) {
    return Deuda(
      id: json['id'] as int,
      personaId: json['persona_id'] as int,
      tipo: json['tipo'] as String,
      monto: (json['monto'] as num).toDouble(),
      concepto: json['concepto'] as String,
      fecha: DateTime.parse(json['fecha'] as String), // "2026-11-29"
      pagada: json['pagada'] as bool,
    );
  }

  /// Cuerpo JSON para crear o editar una deuda (POST / PUT).
  static Map<String, dynamic> cuerpo({
    required String tipo,
    required double monto,
    required String concepto,
    required DateTime fecha,
    required bool pagada,
  }) {
    return {
      'tipo': tipo,
      'monto': monto,
      'concepto': concepto,
      'fecha': fechaParaApi(fecha),
      'pagada': pagada,
    };
  }

  /// La API espera la fecha como "AAAA-MM-DD".
  static String fechaParaApi(DateTime fecha) {
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${fecha.year}-${dos(fecha.month)}-${dos(fecha.day)}';
  }

  /// Saldo de una lista de deudas (misma regla que la API):
  /// suma lo que me deben y resta lo que debo, solo si NO están pagadas.
  static double calcularSaldo(List<Deuda> deudas) {
    double saldo = 0;
    for (final deuda in deudas) {
      if (deuda.pagada) continue;
      saldo += deuda.meDebe ? deuda.monto : -deuda.monto;
    }
    return saldo;
  }
}