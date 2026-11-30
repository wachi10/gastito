import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Se encarga de abrir la base de datos SQLite y crear sus tablas.
///
/// Usa el patrón Singleton (visto en S20): existe UNA sola instancia
/// en toda la app, así nunca se abren dos conexiones al mismo archivo,
/// lo que podría bloquear o corromper la base de datos.
class DatabaseHelper {
  static const String _nombreBaseDatos = 'gastito.db';

  // Versión 1: tabla movimientos.
  // Versión 2 (paso 12): tablas categorias y presupuestos.
  // Cuando sube este número, SQLite ejecuta onUpgrade en los celulares
  // que ya tenían la versión anterior (S20: migraciones).
  static const int _version = 2;

  static const String tablaMovimientos = 'movimientos';
  static const String tablaCategorias = 'categorias';
  static const String tablaPresupuestos = 'presupuestos';

  // --- Singleton ---
  // 1. Constructor privado: nadie fuera de esta clase puede hacer DatabaseHelper().
  DatabaseHelper._privado();

  // 2. La única instancia, creada una sola vez.
  static final DatabaseHelper instancia = DatabaseHelper._privado();

  // 3. La conexión se guarda aquí después de abrirse por primera vez.
  static Database? _database;

  /// Devuelve la conexión. Si aún no existe, la abre; si ya existe, la reutiliza.
  Future<Database> get database async {
    _database ??= await _abrirBaseDatos(); // "??=" asigna solo si es null.
    return _database!;
  }

  Future<Database> _abrirBaseDatos() async {
    // Carpeta privada de la app donde Android guarda las bases de datos.
    final carpeta = await getDatabasesPath();
    final ruta = join(carpeta, _nombreBaseDatos);

    return openDatabase(
      ruta,
      version: _version,
      onCreate: _crearTablas, // Instalación nueva: crea TODO desde cero.
      onUpgrade: _actualizar, // Ya existía una versión vieja: migra.
    );
  }

  /// Se ejecuta solo la primera vez (cuando el archivo no existe).
  Future<void> _crearTablas(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tablaMovimientos (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        tipo        TEXT    NOT NULL,
        monto       REAL    NOT NULL,
        categoria   TEXT    NOT NULL,
        descripcion TEXT    NOT NULL,
        fecha       TEXT    NOT NULL,
        ruta_imagen TEXT,
        latitud     REAL,
        longitud    REAL
      )
    ''');
    await _crearTablasVersion2(db);
  }

  /// Migración: se ejecuta cuando el celular tenía una versión anterior.
  /// NO toca la tabla movimientos, así que no se pierde ningún dato.
  Future<void> _actualizar(Database db, int versionAnterior, int versionNueva) async {
    if (versionAnterior < 2) {
      await _crearTablasVersion2(db);
    }
  }

  /// Tablas que se agregaron en la versión 2.
  Future<void> _crearTablasVersion2(Database db) async {
    // Categorías creadas por el usuario (las predeterminadas viven en el código).
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tablaCategorias (
        id      INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre  TEXT    NOT NULL,
        tipo    TEXT    NOT NULL,
        icono   INTEGER NOT NULL,
        UNIQUE (nombre, tipo)
      )
    ''');

    // Presupuesto: límite de gasto de una categoría en un mes ("2026-11").
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tablaPresupuestos (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        categoria  TEXT    NOT NULL,
        mes        TEXT    NOT NULL,
        limite     REAL    NOT NULL,
        UNIQUE (categoria, mes)
      )
    ''');
  }
}