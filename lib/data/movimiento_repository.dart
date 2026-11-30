import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../models/movimiento.dart';
import '../services/preferencias_service.dart';
import 'database_helper.dart';

/// Error "amigable" de la capa de datos.
///
/// Las pantallas no necesitan saber qué falló dentro de SQLite;
/// solo reciben un mensaje claro para mostrarle al usuario (S18:
/// aislar la capa de datos de la capa de presentación).
class DatosException implements Exception {
  final String mensaje;

  DatosException(this.mensaje);

  @override
  String toString() => mensaje;
}

/// Único punto de acceso a los movimientos guardados en el celular.
///
/// Las pantallas NUNCA usan SQLite directamente: le piden todo a esta clase.
/// Paso 13: cada consulta filtra por la cuenta que inició sesión, así que
/// cada usuario ve solo sus movimientos aunque compartan el celular.
class MovimientoRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instancia;
  final PreferenciasService _preferencias = PreferenciasService();

  /// Id de la cuenta actual (guardado en SharedPreferences al iniciar sesión).
  Future<int> _usuarioId() async {
    final id = await _preferencias.obtenerUsuarioId();
    if (id == null) {
      throw DatosException('No hay una sesión iniciada.');
    }
    return id;
  }

  /// Guarda un movimiento nuevo de la cuenta actual y devuelve su id.
  Future<int> insertar(Movimiento movimiento) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;
      final fila = movimiento.toMap();
      fila['usuario_id'] = usuarioId; // El movimiento pertenece a esta cuenta.
      return await db.insert(DatabaseHelper.tablaMovimientos, fila);
    } on DatosException {
      rethrow; // Ya trae un mensaje claro (ej. sin sesión).
    } on DatabaseException catch (e, stackTrace) {
      _registrarError('insertar', e, stackTrace);
      throw DatosException('No se pudo guardar el movimiento.');
    } catch (e, stackTrace) {
      _registrarError('insertar', e, stackTrace);
      throw DatosException('Ocurrió un error inesperado al guardar.');
    }
  }

  /// NUEVO (paso 15): guarda los cambios de un movimiento existente.
  Future<void> actualizar(Movimiento movimiento) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;

      final fila = movimiento.toMap();
      fila.remove('id'); // El id nunca cambia.
      fila['usuario_id'] = usuarioId;

      // UPDATE ... WHERE id = ? AND usuario_id = ?
      // (solo se puede editar un movimiento de la cuenta actual).
      final cambiados = await db.update(
        DatabaseHelper.tablaMovimientos,
        fila,
        where: 'id = ? AND usuario_id = ?',
        whereArgs: [movimiento.id, usuarioId],
      );
      if (cambiados == 0) {
        throw DatosException('El movimiento ya no existe.');
      }
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e, stackTrace) {
      _registrarError('actualizar', e, stackTrace);
      throw DatosException('No se pudo actualizar el movimiento.');
    } catch (e, stackTrace) {
      _registrarError('actualizar', e, stackTrace);
      throw DatosException('Ocurrió un error inesperado al actualizar.');
    }
  }

  /// NUEVO (paso 16): todos los movimientos de la cuenta (para respaldar o exportar).
  Future<List<Movimiento>> listarTodos() async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;
      final filas = await db.query(
        DatabaseHelper.tablaMovimientos,
        where: 'usuario_id = ?',
        whereArgs: [usuarioId],
        orderBy: 'fecha DESC',
      );
      return filas.map((fila) => Movimiento.fromMap(fila)).toList();
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e, stackTrace) {
      _registrarError('listarTodos', e, stackTrace);
      throw DatosException('No se pudieron leer los movimientos.');
    }
  }

  /// NUEVO (paso 16): reemplaza TODOS los movimientos de la cuenta por otros
  /// (al restaurar un respaldo). Va en una transacción: si algo falla a la
  /// mitad, no se borra nada.
  Future<void> reemplazarTodos(List<Movimiento> movimientos) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;

      await db.transaction((txn) async {
        await txn.delete(
          DatabaseHelper.tablaMovimientos,
          where: 'usuario_id = ?',
          whereArgs: [usuarioId],
        );
        for (final movimiento in movimientos) {
          final fila = movimiento.toMap();
          fila.remove('id'); // SQLite les asigna ids nuevos.
          fila['usuario_id'] = usuarioId;
          await txn.insert(DatabaseHelper.tablaMovimientos, fila);
        }
      });
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e, stackTrace) {
      _registrarError('reemplazarTodos', e, stackTrace);
      throw DatosException('No se pudo restaurar el respaldo.');
    }
  }

  /// Devuelve los movimientos de un mes, del más reciente al más antiguo.
  Future<List<Movimiento>> obtenerPorMes(DateTime mes) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;
      final (inicio, fin) = _rangoDelMes(mes);

      final filas = await db.query(
        DatabaseHelper.tablaMovimientos,
        // Los "?" se reemplazan por los valores de whereArgs. Así SQLite
        // nunca mezcla datos con instrucciones (evita inyección SQL).
        where: 'usuario_id = ? AND fecha >= ? AND fecha < ?',
        whereArgs: [usuarioId, inicio, fin],
        orderBy: 'fecha DESC',
      );

      return filas.map((fila) => Movimiento.fromMap(fila)).toList();
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e, stackTrace) {
      _registrarError('obtenerPorMes', e, stackTrace);
      throw DatosException('No se pudieron cargar los movimientos.');
    } catch (e, stackTrace) {
      _registrarError('obtenerPorMes', e, stackTrace);
      throw DatosException('Ocurrió un error inesperado al cargar los datos.');
    }
  }

  /// Elimina un movimiento (solo si es de la cuenta actual).
  Future<void> eliminar(int id) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;
      await db.delete(
        DatabaseHelper.tablaMovimientos,
        where: 'id = ? AND usuario_id = ?',
        whereArgs: [id, usuarioId],
      );
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e, stackTrace) {
      _registrarError('eliminar', e, stackTrace);
      throw DatosException('No se pudo eliminar el movimiento.');
    } catch (e, stackTrace) {
      _registrarError('eliminar', e, stackTrace);
      throw DatosException('Ocurrió un error inesperado al eliminar.');
    }
  }

  /// Suma los montos de un mes agrupados por categoría.
  /// Ejemplo de resultado: {'Comida': 450.0, 'Transporte': 120.0}
  Future<Map<String, double>> totalesPorCategoria(DateTime mes, String tipo) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;
      final (inicio, fin) = _rangoDelMes(mes);

      final filas = await db.rawQuery(
        'SELECT categoria, SUM(monto) AS total '
            'FROM ${DatabaseHelper.tablaMovimientos} '
            'WHERE usuario_id = ? AND tipo = ? AND fecha >= ? AND fecha < ? '
            'GROUP BY categoria '
            'ORDER BY total DESC',
        [usuarioId, tipo, inicio, fin],
      );

      final totales = <String, double>{};
      for (final fila in filas) {
        totales[fila['categoria'] as String] = (fila['total'] as num).toDouble();
      }
      return totales;
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e, stackTrace) {
      _registrarError('totalesPorCategoria', e, stackTrace);
      throw DatosException('No se pudo calcular el resumen.');
    } catch (e, stackTrace) {
      _registrarError('totalesPorCategoria', e, stackTrace);
      throw DatosException('Ocurrió un error inesperado en el resumen.');
    }
  }

  // --- Métodos privados de apoyo ---

  /// Inicio del mes y del mes siguiente, como texto ISO.
  /// Dart ajusta solo el año: el mes 13 de 2026 se convierte en enero de 2027.
  (String, String) _rangoDelMes(DateTime mes) {
    final inicio = DateTime(mes.year, mes.month, 1);
    final fin = DateTime(mes.year, mes.month + 1, 1);
    return (inicio.toIso8601String(), fin.toIso8601String());
  }

  /// Escribe el error y su traza en la consola de depuración (S18: StackTrace).
  void _registrarError(String operacion, Object error, StackTrace stackTrace) {
    debugPrint('[MovimientoRepository] Error en $operacion: $error');
    debugPrint(stackTrace.toString());
  }
}