import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../models/movimiento.dart';
import '../models/presupuesto.dart';
import '../services/preferencias_service.dart';
import 'database_helper.dart';
import 'movimiento_repository.dart'; // Para reutilizar DatosException.

/// Acceso a los presupuestos de la cuenta actual (SQLite).
class PresupuestoRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instancia;
  final PreferenciasService _preferencias = PreferenciasService();

  Future<int> _usuarioId() async {
    final id = await _preferencias.obtenerUsuarioId();
    if (id == null) {
      throw DatosException('No hay una sesión iniciada.');
    }
    return id;
  }

  /// Presupuestos de un mes, cada uno con lo que se lleva gastado.
  Future<List<AvancePresupuesto>> avancesDelMes(DateTime mes) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;

      final filas = await db.query(
        DatabaseHelper.tablaPresupuestos,
        where: 'usuario_id = ? AND mes = ?',
        whereArgs: [usuarioId, Presupuesto.claveMes(mes)],
        orderBy: 'categoria',
      );
      final gastos = await _gastosPorCategoria(db, usuarioId, mes);

      return filas.map((fila) {
        final presupuesto = Presupuesto.fromMap(fila);
        return AvancePresupuesto(
          presupuesto: presupuesto,
          gastado: gastos[presupuesto.categoria] ?? 0,
        );
      }).toList();
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e) {
      debugPrint('[PresupuestoRepository] Error al listar: $e');
      throw DatosException('No se pudieron cargar los presupuestos.');
    }
  }

  /// Avance del presupuesto de UNA categoría en el mes de esa fecha.
  /// Devuelve null si esa categoría no tiene presupuesto ese mes.
  /// Lo usa el formulario de movimientos para avisar al guardar un gasto.
  Future<AvancePresupuesto?> avanceDe({
    required String categoria,
    required DateTime fecha,
  }) async {
    final usuarioId = await _usuarioId();
    final db = await _dbHelper.database;
    final mes = DateTime(fecha.year, fecha.month, 1);

    final filas = await db.query(
      DatabaseHelper.tablaPresupuestos,
      where: 'usuario_id = ? AND mes = ? AND categoria = ?',
      whereArgs: [usuarioId, Presupuesto.claveMes(mes), categoria],
      limit: 1,
    );
    if (filas.isEmpty) return null;

    final gastos = await _gastosPorCategoria(db, usuarioId, mes);
    return AvancePresupuesto(
      presupuesto: Presupuesto.fromMap(filas.first),
      gastado: gastos[categoria] ?? 0,
    );
  }

  Future<void> crear({
    required String categoria,
    required DateTime mes,
    required double limite,
  }) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;
      await db.insert(DatabaseHelper.tablaPresupuestos, {
        'usuario_id': usuarioId,
        'categoria': categoria,
        'mes': Presupuesto.claveMes(mes),
        'limite': limite,
      });
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e) {
      debugPrint('[PresupuestoRepository] Error al crear: $e');
      // UNIQUE (usuario_id, categoria, mes): un presupuesto por categoría y mes.
      if (e.isUniqueConstraintError()) {
        throw DatosException('Esa categoría ya tiene presupuesto este mes.');
      }
      throw DatosException('No se pudo guardar el presupuesto.');
    }
  }

  Future<void> actualizar({
    required int id,
    required String categoria,
    required double limite,
  }) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;
      await db.update(
        DatabaseHelper.tablaPresupuestos,
        {'categoria': categoria, 'limite': limite},
        where: 'id = ? AND usuario_id = ?',
        whereArgs: [id, usuarioId],
      );
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e) {
      debugPrint('[PresupuestoRepository] Error al actualizar: $e');
      if (e.isUniqueConstraintError()) {
        throw DatosException('Esa categoría ya tiene presupuesto este mes.');
      }
      throw DatosException('No se pudo actualizar el presupuesto.');
    }
  }

  Future<void> eliminar(int id) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;
      await db.delete(
        DatabaseHelper.tablaPresupuestos,
        where: 'id = ? AND usuario_id = ?',
        whereArgs: [id, usuarioId],
      );
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e) {
      debugPrint('[PresupuestoRepository] Error al eliminar: $e');
      throw DatosException('No se pudo eliminar el presupuesto.');
    }
  }

  // ---------------- Apoyo ----------------

  /// Cuánto se gastó en cada categoría del mes (solo egresos), con
  /// SUM + GROUP BY: SQLite hace las cuentas.
  Future<Map<String, double>> _gastosPorCategoria(
      Database db, int usuarioId, DateTime mes) async {
    final inicio = DateTime(mes.year, mes.month, 1).toIso8601String();
    final fin = DateTime(mes.year, mes.month + 1, 1).toIso8601String();

    final filas = await db.rawQuery(
      'SELECT categoria, SUM(monto) AS total '
          'FROM ${DatabaseHelper.tablaMovimientos} '
          'WHERE usuario_id = ? AND tipo = ? AND fecha >= ? AND fecha < ? '
          'GROUP BY categoria',
      [usuarioId, Movimiento.tipoEgreso, inicio, fin],
    );

    final gastos = <String, double>{};
    for (final fila in filas) {
      gastos[fila['categoria'] as String] = (fila['total'] as num).toDouble();
    }
    return gastos;
  }
}