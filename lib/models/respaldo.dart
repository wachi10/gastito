import 'movimiento.dart';

/// Respaldo de movimientos guardado en el servidor (MySQL).
class Respaldo {
  final int total;
  final DateTime? respaldadoEn; // null si nunca se ha hecho un respaldo.
  final List<Movimiento> movimientos;

  const Respaldo({
    required this.total,
    required this.respaldadoEn,
    required this.movimientos,
  });

  /// Crea un Respaldo a partir del JSON que responde la API.
  factory Respaldo.fromJson(Map<String, dynamic> json) {
    final fecha = json['respaldado_en'];
    return Respaldo(
      total: json['total'] as int,
      respaldadoEn: fecha == null ? null : DateTime.parse(fecha as String),
      movimientos: (json['movimientos'] as List)
          .map((elemento) => _movimientoDesdeJson(elemento as Map<String, dynamic>))
          .toList(),
    );
  }

  /// Un movimiento del respaldo. No trae foto: las fotos no se respaldan.
  static Movimiento _movimientoDesdeJson(Map<String, dynamic> json) {
    return Movimiento(
      tipo: json['tipo'] as String,
      monto: (json['monto'] as num).toDouble(),
      categoria: json['categoria'] as String,
      descripcion: (json['descripcion'] as String?) ?? '',
      fecha: DateTime.parse(json['fecha'] as String),
      latitud: (json['latitud'] as num?)?.toDouble(),
      longitud: (json['longitud'] as num?)?.toDouble(),
    );
  }

  /// Convierte un movimiento del celular al JSON que espera la API
  /// (MovimientoRespaldoDTO en schemas.py).
  static Map<String, dynamic> movimientoAJson(Movimiento movimiento) {
    return {
      'id_local': movimiento.id ?? 0,
      'tipo': movimiento.tipo,
      'monto': movimiento.monto,
      'categoria': movimiento.categoria,
      'descripcion': movimiento.descripcion,
      'fecha': movimiento.fecha.toIso8601String(),
      'latitud': movimiento.latitud,
      'longitud': movimiento.longitud,
    };
  }
}