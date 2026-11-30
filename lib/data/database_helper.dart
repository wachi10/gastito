import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Se encarga de abrir la base de datos SQLite y crear sus tablas.
///
/// Usa el patrón Singleton (visto en S20): existe UNA sola instancia
/// en toda la app, así nunca se abren dos conexiones al mismo archivo,
/// lo que podría bloquear o corromper la base de datos.
class DatabaseHelper {
  static const String _nombreBaseDatos = 'gastito.db';

  // Historial de versiones (S20: migraciones):
  //   1: tabla movimientos.
  //   2: tablas categorias y presupuestos.
  //   3: columna usuario_id en todas las tablas (cada cuenta ve sus datos).
  static const int _version = 3;

  static const String tablaMovimientos = 'movimientos';
  static const String tablaCategorias = 'categorias';
  static const String tablaPresupuestos = 'presupuestos';

  // --- Singleton ---
  DatabaseHelper._privado();
  static final DatabaseHelper instancia = DatabaseHelper._privado();
  static Database? _database;

  /// Devuelve la conexión. Si aún no existe, la abre; si ya existe, la reutiliza.
  Future<Database> get database async {
    _database ??= await _abrirBaseDatos();
    return _database!;
  }

  Future<Database> _abrirBaseDatos() async {
    final carpeta = await getDatabasesPath();
    final ruta = join(carpeta, _nombreBaseDatos);

    return openDatabase(
      ruta,
      version: _version,
      onCreate: _crearTablas, // Instalación nueva: crea todo en su versión final.
      onUpgrade: _actualizar, // Ya había una versión vieja: la migra.
      // sqflite ejecuta onCreate y onUpgrade dentro de una transacción:
      // si algo falla a la mitad, no se aplica nada.
    );
  }

  // ---------------- Instalación nueva ----------------

  Future<void> _crearTablas(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tablaMovimientos (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        usuario_id  INTEGER,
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
    await _crearTablaCategorias(db);
    await _crearTablaPresupuestos(db);
  }

  Future<void> _crearTablaCategorias(Database db) async {
    // Categorías creadas por el usuario (las predeterminadas viven en el código).
    // UNIQUE con usuario_id: dos cuentas distintas sí pueden tener "Mascotas".
    await db.execute('''
      CREATE TABLE $tablaCategorias (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        usuario_id  INTEGER,
        nombre      TEXT    NOT NULL,
        tipo        TEXT    NOT NULL,
        icono       INTEGER NOT NULL,
        UNIQUE (usuario_id, nombre, tipo)
      )
    ''');
  }

  Future<void> _crearTablaPresupuestos(Database db) async {
    // Presupuesto: límite de gasto de una categoría en un mes ("2026-11").
    await db.execute('''
      CREATE TABLE $tablaPresupuestos (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        usuario_id  INTEGER NOT NULL,
        categoria   TEXT    NOT NULL,
        mes         TEXT    NOT NULL,
        limite      REAL    NOT NULL,
        UNIQUE (usuario_id, categoria, mes)
      )
    ''');
  }

  // ---------------- Migraciones ----------------

  /// Se ejecuta cuando el celular tenía una versión anterior.
  /// Los movimientos NUNCA se borran: solo se les agrega la columna nueva.
  Future<void> _actualizar(Database db, int versionAnterior, int versionNueva) async {
    if (versionAnterior < 2) {
      // Venía de la versión 1: solo tenía movimientos.
      await db.execute('ALTER TABLE $tablaMovimientos ADD COLUMN usuario_id INTEGER');
      await _crearTablaCategorias(db);
      await _crearTablaPresupuestos(db);
      return;
    }

    if (versionAnterior < 3) {
      // Venía de la versión 2.
      // 1. Movimientos: se agrega la columna (los datos se quedan igual).
      await db.execute('ALTER TABLE $tablaMovimientos ADD COLUMN usuario_id INTEGER');

      // 2. Categorías: SQLite no permite cambiar un UNIQUE, así que se crea la
      //    tabla nueva, se copian los datos y se borra la vieja.
      await db.execute('ALTER TABLE $tablaCategorias RENAME TO categorias_v2');
      await _crearTablaCategorias(db);
      await db.execute('''
        INSERT INTO $tablaCategorias (id, nombre, tipo, icono)
        SELECT id, nombre, tipo, icono FROM categorias_v2
      ''');
      await db.execute('DROP TABLE categorias_v2');

      // 3. Presupuestos: todavía no se usaba, se vuelve a crear con usuario_id.
      await db.execute('DROP TABLE IF EXISTS $tablaPresupuestos');
      await _crearTablaPresupuestos(db);
    }
  }

  /// Los datos que existían antes de la versión 3 no tienen dueño
  /// (usuario_id vacío). Se asignan a la cuenta que inicia sesión.
  Future<void> asignarDatosSinUsuario(int usuarioId) async {
    final db = await database;
    // Una transacción: se actualizan las dos tablas o ninguna.
    await db.transaction((txn) async {
      await txn.update(tablaMovimientos, {'usuario_id': usuarioId},
          where: 'usuario_id IS NULL');
      await txn.update(tablaCategorias, {'usuario_id': usuarioId},
          where: 'usuario_id IS NULL');
    });
  }
}