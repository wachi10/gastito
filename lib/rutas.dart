/// Nombres de las rutas de la app (Named Routes, S17).
///
/// Se guardan en constantes para no escribir '/detalle' a mano en cada
/// pantalla: si hay un error de dedo, Dart lo marca antes de correr la app.
class Rutas {
  static const String inicio = '/';
  static const String nuevo = '/nuevo';
  static const String detalle = '/detalle';
  static const String resumen = '/resumen';
  static const String ajustes = '/ajustes';
  static const String login = '/login';

  // Personas y deudas (paso 11).
  static const String personas = '/personas';
  static const String personaForm = '/personas/formulario';
  static const String personaDetalle = '/personas/detalle';
  static const String deudaForm = '/deudas/formulario';

  // Categorías (paso 12).
  static const String categorias = '/categorias';
  static const String categoriaForm = '/categorias/formulario';

  // NUEVO (paso 14): presupuestos.
  static const String presupuestos = '/presupuestos';
  static const String presupuestoForm = '/presupuestos/formulario';
}