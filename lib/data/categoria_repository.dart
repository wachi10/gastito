import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../models/categorias.dart';
import '../services/preferencias_service.dart';
import 'database_helper.dart';
import 'movimiento_repository.dart'; // Para reutilizar DatosException.

/// Acceso a las categorías personalizadas de la cuenta actual (SQLite).
class CategoriaRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instancia;
  final PreferenciasService _preferencias = PreferenciasService();

  Future<int> _usuarioId() async {
    final id = await _preferencias.obtenerUsuarioId();
    if (id == null) {
      throw DatosException('No hay una sesión iniciada.');
    }
    return id;
  }

  /// Lee las categorías personalizadas de la cuenta actual.
  Future<List<Categoria>> listar() async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;
      final filas = await db.query(
        DatabaseHelper.tablaCategorias,
        where: 'usuario_id = ?',
        whereArgs: [usuarioId],
        orderBy: 'nombre',
      );
      return filas.map((fila) => Categoria.desdeMapa(fila)).toList();
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e) {
      debugPrint('[CategoriaRepository] Error al listar: $e');
      throw DatosException('No se pudieron cargar las categorías.');
    }
  }

  /// Lee las categorías y actualiza el catálogo en memoria (Categorias).
  /// Se llama al abrir la app, al iniciar sesión y al agregar o eliminar una.
  Future<void> cargarEnCatalogo() async {
    Categorias.establecerPersonalizadas(await listar());
  }

  Future<void> insertar({
    required String nombre,
    required String tipo,
    required int iconoIndice,
  }) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;
      await db.insert(DatabaseHelper.tablaCategorias, {
        'usuario_id': usuarioId,
        'nombre': nombre,
        'tipo': tipo,
        'icono': iconoIndice,
      });
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e) {
      debugPrint('[CategoriaRepository] Error al insertar: $e');
      // UNIQUE (usuario_id, nombre, tipo): SQLite rechaza los nombres repetidos.
      if (e.isUniqueConstraintError()) {
        throw DatosException('Ya existe una categoría con ese nombre.');
      }
      throw DatosException('No se pudo guardar la categoría.');
    }
  }

  /// ¿Cuántos movimientos de la cuenta usan esta categoría?
  /// (Regla de negocio: si hay alguno, no se puede eliminar.)
  Future<int> contarMovimientos({required String nombre, required String tipo}) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;
      final resultado = await db.rawQuery(
        'SELECT COUNT(*) FROM ${DatabaseHelper.tablaMovimientos} '
            'WHERE usuario_id = ? AND categoria = ? AND tipo = ?',
        [usuarioId, nombre, tipo],
      );
      return Sqflite.firstIntValue(resultado) ?? 0;
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e) {
      debugPrint('[CategoriaRepository] Error al contar: $e');
      throw DatosException('No se pudo revisar la categoría.');
    }
  }

  Future<void> eliminar(int id) async {
    try {
      final usuarioId = await _usuarioId();
      final db = await _dbHelper.database;
      await db.delete(
        DatabaseHelper.tablaCategorias,
        where: 'id = ? AND usuario_id = ?',
        whereArgs: [id, usuarioId],
      );
    } on DatosException {
      rethrow;
    } on DatabaseException catch (e) {
      debugPrint('[CategoriaRepository] Error al eliminar: $e');
      throw DatosException('No se pudo eliminar la categoría.');
    }
  }
}