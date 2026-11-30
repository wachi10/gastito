import 'package:flutter/material.dart';

import 'movimiento.dart';

/// Una categoría de movimiento (ej. "Comida") con su ícono y las
/// palabras clave que el dictado usa para reconocerla.
class Categoria {
  final int? id; // null = predeterminada (vive en el código, no en SQLite).
  final String nombre;
  final String tipo; // Movimiento.tipoIngreso o Movimiento.tipoEgreso.
  final IconData icono;

  /// Palabras en minúsculas y SIN acentos. El dictado quitará los acentos
  /// de la frase antes de comparar, así "camión" y "camion" coinciden.
  final List<String> palabrasClave;

  const Categoria({
    this.id,
    required this.nombre,
    required this.tipo,
    required this.icono,
    required this.palabrasClave,
  });

  bool get esPersonalizada => id != null;

  /// Crea una categoría personalizada a partir de una fila de SQLite.
  factory Categoria.desdeMapa(Map<String, dynamic> mapa) {
    final nombre = mapa['nombre'] as String;
    final clave = Categorias.normalizar(nombre);
    return Categoria(
      id: mapa['id'] as int,
      nombre: nombre,
      tipo: mapa['tipo'] as String,
      icono: IconosCategoria.porIndice(mapa['icono'] as int),
      // El dictado la reconoce por su nombre: "mascotas" y también "mascota".
      palabrasClave: [
        clave,
        if (clave.length > 4 && clave.endsWith('s'))
          clave.substring(0, clave.length - 1),
      ],
    );
  }
}

/// Íconos que el usuario puede elegir para sus categorías.
///
/// En SQLite se guarda la POSICIÓN del ícono en esta lista (0, 1, 2…).
/// Así los íconos siguen siendo constantes y Flutter puede optimizarlos
/// al compilar la app.
class IconosCategoria {
  static const List<IconData> disponibles = [
    Icons.pets,
    Icons.local_cafe_outlined,
    Icons.fastfood_outlined,
    Icons.shopping_cart_outlined,
    Icons.shopping_bag_outlined,
    Icons.checkroom_outlined,
    Icons.local_hospital_outlined,
    Icons.fitness_center,
    Icons.sports_esports_outlined,
    Icons.music_note_outlined,
    Icons.flight_outlined,
    Icons.home_outlined,
    Icons.phone_android_outlined,
    Icons.card_giftcard_outlined,
    Icons.savings_outlined,
    Icons.attach_money,
    Icons.local_gas_station_outlined,
    Icons.directions_bus_outlined,
    Icons.menu_book_outlined,
    Icons.child_care_outlined,
    Icons.spa_outlined,
    Icons.build_outlined,
    Icons.celebration_outlined,
    Icons.volunteer_activism_outlined,
  ];

  /// Devuelve el ícono de esa posición, o uno genérico si no existe.
  static IconData porIndice(int indice) {
    if (indice < 0 || indice >= disponibles.length) return Icons.more_horiz;
    return disponibles[indice];
  }
}

/// Catálogo de categorías: las predeterminadas (en el código) más las
/// personalizadas (en SQLite). "Otros" siempre va al final.
class Categorias {
  // ---------------- Predeterminadas ----------------

  static const List<Categoria> _egresosBase = [
    Categoria(
      nombre: 'Comida',
      tipo: Movimiento.tipoEgreso,
      icono: Icons.restaurant_outlined,
      palabrasClave: ['comida', 'tacos', 'cafe', 'desayuno', 'comer', 'cena',
        'torta', 'restaurante', 'antojo', 'refresco', 'pizza'],
    ),
    Categoria(
      nombre: 'Transporte',
      tipo: Movimiento.tipoEgreso,
      icono: Icons.directions_car_outlined,
      palabrasClave: ['uber', 'didi', 'taxi', 'camion', 'metro', 'gasolina',
        'pasaje', 'estacionamiento', 'transporte'],
    ),
    Categoria(
      nombre: 'Escuela',
      tipo: Movimiento.tipoEgreso,
      icono: Icons.school_outlined,
      palabrasClave: ['escuela', 'copias', 'libro', 'libreta', 'colegiatura',
        'universidad', 'inscripcion', 'impresiones', 'material'],
    ),
    Categoria(
      nombre: 'Entretenimiento',
      tipo: Movimiento.tipoEgreso,
      icono: Icons.movie_outlined,
      palabrasClave: ['cine', 'netflix', 'spotify', 'fiesta', 'concierto',
        'videojuego', 'juego', 'salida'],
    ),
    Categoria(
      nombre: 'Servicios',
      tipo: Movimiento.tipoEgreso,
      icono: Icons.receipt_long_outlined,
      palabrasClave: ['luz', 'agua', 'internet', 'telefono', 'recarga',
        'renta', 'gas', 'servicio'],
    ),
  ];

  static const Categoria _otrosEgreso = Categoria(
    nombre: 'Otros',
    tipo: Movimiento.tipoEgreso,
    icono: Icons.more_horiz,
    palabrasClave: [], // Es la opción por defecto si no se reconoce nada.
  );

  static const List<Categoria> _ingresosBase = [
    Categoria(
      nombre: 'Beca',
      tipo: Movimiento.tipoIngreso,
      icono: Icons.emoji_events_outlined,
      palabrasClave: ['beca'],
    ),
    Categoria(
      nombre: 'Sueldo',
      tipo: Movimiento.tipoIngreso,
      icono: Icons.work_outline,
      palabrasClave: ['sueldo', 'salario', 'quincena', 'nomina', 'trabajo'],
    ),
    Categoria(
      nombre: 'Mesada',
      tipo: Movimiento.tipoIngreso,
      icono: Icons.volunteer_activism_outlined,
      palabrasClave: ['mesada', 'domingo', 'papas', 'mama'],
    ),
    Categoria(
      nombre: 'Ventas',
      tipo: Movimiento.tipoIngreso,
      icono: Icons.storefront_outlined,
      palabrasClave: ['venta', 'vendi', 'cliente'],
    ),
  ];

  static const Categoria _otrosIngreso = Categoria(
    nombre: 'Otros',
    tipo: Movimiento.tipoIngreso,
    icono: Icons.more_horiz,
    palabrasClave: [],
  );

  // ---------------- Personalizadas (vienen de SQLite) ----------------

  /// Copia en memoria de las categorías personalizadas. Se llena al abrir
  /// la app y cada vez que se agrega o elimina una (CategoriaRepository).
  static List<Categoria> _personalizadas = [];

  static void establecerPersonalizadas(List<Categoria> lista) {
    _personalizadas = List.unmodifiable(lista);
  }

  // ---------------- Consultas ----------------

  static List<Categoria> get egresos => porTipo(Movimiento.tipoEgreso);

  static List<Categoria> get ingresos => porTipo(Movimiento.tipoIngreso);

  /// Predeterminadas + personalizadas de ese tipo + "Otros" al final.
  /// La usan el formulario, el dictado y la pantalla de categorías.
  static List<Categoria> porTipo(String tipo) {
    final esIngreso = tipo == Movimiento.tipoIngreso;
    return [
      ...(esIngreso ? _ingresosBase : _egresosBase),
      ..._personalizadas.where((categoria) => categoria.tipo == tipo),
      esIngreso ? _otrosIngreso : _otrosEgreso,
    ];
  }

  /// Busca el ícono de una categoría por su nombre.
  /// Si no la encuentra (por ejemplo, se borró), devuelve el de "Otros".
  static IconData iconoDe(String tipo, String nombre) {
    for (final categoria in porTipo(tipo)) {
      if (categoria.nombre == nombre) {
        return categoria.icono;
      }
    }
    return Icons.more_horiz;
  }

  /// ¿Ya existe una categoría con ese nombre en ese tipo?
  /// "Mascotas", "mascotas" y "Máscotas" cuentan como el mismo nombre.
  static bool existe(String tipo, String nombre) {
    final buscado = normalizar(nombre);
    return porTipo(tipo).any((categoria) => normalizar(categoria.nombre) == buscado);
  }

  /// Minúsculas, sin espacios a los lados y sin acentos.
  static String normalizar(String texto) {
    var resultado = texto.trim().toLowerCase();
    const sinAcento = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};
    sinAcento.forEach((conAcento, letra) {
      resultado = resultado.replaceAll(conAcento, letra);
    });
    return resultado;
  }
}