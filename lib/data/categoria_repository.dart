import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../models/categorias.dart';
import 'database_helper.dart';
import 'movimiento_repository.dart'; // Para reutilizar DatosException.

/// Acceso a las categorías personalizadas guardadas en SQLite.
class CategoriaRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instancia;

  /// Lee todas las categorías personalizadas, ordenadas por nombre.
  Future<List<Categoria>> listar() async {
    try {
      final db = await _dbHelper.database;
      final filas = await db.query(DatabaseHelper.tablaCategorias, orderBy: 'nombre');
      return filas.map((fila) => Categoria.desdeMapa(fila)).toList();
    } on DatabaseException catch (e) {
      debugPrint('[CategoriaRepository] Error al listar: $e');
      throw DatosException('No se pudieron cargar las categorías.');
    }
  }

  /// Lee las categorías y actualiza el catálogo en memoria (Categorias).
  /// Se llama al abrir la app y después de agregar o eliminar una categoría.
  Future<void> cargarEnCatalogo() async {
    Categorias.establecerPersonalizadas(await listar());
  }

  Future<void> insertar({
    required String nombre,
    required String tipo,
    required int iconoIndice,
  }) async {
    try {
      final db = await _dbHelper.database;
      await db.insert(DatabaseHelper.tablaCategorias, {
        'nombre': nombre,
        'tipo': tipo,
        'icono': iconoIndice,
      });
    } on DatabaseException catch (e) {
      debugPrint('[CategoriaRepository] Error al insertar: $e');
      // UNIQUE (nombre, tipo): SQLite rechaza los nombres repetidos.
      if (e.isUniqueConstraintError()) {
        throw DatosException('Ya existe una categoría con ese nombre.');
      }
      throw DatosException('No se pudo guardar la categoría.');
    }
  }

  /// ¿Cuántos movimientos usan esta categoría? (Regla: si hay, no se borra.)
  Future<int> contarMovimientos({required String nombre, required String tipo}) async {
    try {
      final db = await _dbHelper.database;
      final resultado = await db.rawQuery(
        'SELECT COUNT(*) FROM ${DatabaseHelper.tablaMovimientos} '
            'WHERE categoria = ? AND tipo = ?',
        [nombre, tipo],
      );
      return Sqflite.firstIntValue(resultado) ?? 0;
    } on DatabaseException catch (e) {
      debugPrint('[CategoriaRepository] Error al contar: $e');
      throw DatosException('No se pudo revisar la categoría.');
    }
  }

  Future<void> eliminar(int id) async {
    try {
      final db = await _dbHelper.database;
      await db.delete(DatabaseHelper.tablaCategorias, where: 'id = ?', whereArgs: [id]);
    } on DatabaseException catch (e) {
      debugPrint('[CategoriaRepository] Error al eliminar: $e');
      throw DatosException('No se pudo eliminar la categoría.');
    }
  }
}