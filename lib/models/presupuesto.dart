/// Límite de gasto de una categoría en un mes.
/// Ejemplo: Comida, "2026-11", 1500.0
class Presupuesto {
  final int id;
  final String categoria;
  final String mes; // Formato "AAAA-MM", ej. "2026-11".
  final double limite;

  const Presupuesto({
    required this.id,
    required this.categoria,
    required this.mes,
    required this.limite,
  });

  /// Crea un Presupuesto a partir de una fila de SQLite.
  factory Presupuesto.fromMap(Map<String, dynamic> mapa) {
    return Presupuesto(
      id: mapa['id'] as int,
      categoria: mapa['categoria'] as String,
      mes: mapa['mes'] as String,
      limite: (mapa['limite'] as num).toDouble(),
    );
  }

  /// Convierte una fecha en la clave del mes: noviembre 2026 -> "2026-11".
  static String claveMes(DateTime fecha) {
    return '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}';
  }
}

/// Un presupuesto junto con lo que realmente se ha gastado en ese mes.
/// Aquí viven las reglas de "cerca del límite" y "excedido".
class AvancePresupuesto {
  final Presupuesto presupuesto;
  final double gastado;

  const AvancePresupuesto({required this.presupuesto, required this.gastado});

  /// 0.5 = la mitad del presupuesto, 1.0 = todo, 1.2 = 20 % de más.
  double get proporcion =>
      presupuesto.limite == 0 ? 0 : gastado / presupuesto.limite;

  int get porcentaje => (proporcion * 100).round();

  /// Lo que queda. Si es negativo, es cuánto te pasaste.
  double get restante => presupuesto.limite - gastado;

  bool get excedido => gastado > presupuesto.limite;

  /// Entre el 80 % y el 100 %: momento de tener cuidado.
  bool get cercaDelLimite => !excedido && proporcion >= 0.8;
}