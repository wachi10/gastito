import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/categoria_repository.dart';
import 'data/database_helper.dart';
import 'rutas.dart';
import 'screens/ajustes_screen.dart';
import 'screens/categoria_form_screen.dart';
import 'screens/categorias_screen.dart';
import 'screens/detalle_movimiento_screen.dart';
import 'screens/deuda_form_screen.dart';
import 'screens/lista_movimientos_screen.dart';
import 'screens/login_screen.dart';
import 'screens/nuevo_movimiento_screen.dart';
import 'screens/persona_detalle_screen.dart';
import 'screens/persona_form_screen.dart';
import 'screens/personas_screen.dart';
import 'screens/presupuesto_form_screen.dart'; // NUEVO (paso 14)
import 'screens/presupuestos_screen.dart'; // NUEVO (paso 14)
import 'screens/resumen_screen.dart';
import 'services/preferencias_service.dart';
import 'tema.dart';

/// Punto de entrada de Gastito.
Future<void> main() async {
  // Necesario para usar SharedPreferences y SQLite antes de runApp.
  WidgetsFlutterBinding.ensureInitialized();

  // 1. ¿Hay una sesión guardada? (SharedPreferences)
  final sesion = await PreferenciasService().obtenerSesion();

  // 2. Si la hay, preparamos los datos de esa cuenta en SQLite.
  //    (Aquí también se ejecuta la migración de versión la primera vez.)
  if (sesion != null) {
    try {
      // Los datos de antes de la versión 3 pasan a ser de esta cuenta.
      await DatabaseHelper.instancia.asignarDatosSinUsuario(sesion.id);
      // Sus categorías personalizadas.
      await CategoriaRepository().cargarEnCatalogo();
    } catch (error) {
      // Si fallara, la app sigue funcionando con las categorías predeterminadas.
      debugPrint('[main] No se pudieron preparar los datos locales: $error');
    }
  }

  runApp(GastitoApp(haySesion: sesion != null));
}

class GastitoApp extends StatelessWidget {
  final bool haySesion;

  const GastitoApp({super.key, required this.haySesion});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gastito',
      debugShowCheckedModeBanner: false, // Quita la etiqueta "DEBUG".
      theme: TemaApp.tema,

      // App en español (calendario, botones del sistema, etc.).
      locale: const Locale('es', 'MX'),
      supportedLocales: const [Locale('es', 'MX')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      // La primera pantalla depende de si hay sesión.
      initialRoute: haySesion ? Rutas.inicio : Rutas.login,

      // Por defecto, si la ruta inicial es '/login', Flutter abre también
      // '/' DEBAJO de ella, y con "Atrás" se podría entrar sin sesión.
      // Aquí indicamos que se abra SOLO la pantalla que corresponde.
      onGenerateInitialRoutes: (rutaInicial) {
        final pantalla = rutaInicial == Rutas.login
            ? const LoginScreen()
            : const ListaMovimientosScreen();
        return [
          MaterialPageRoute(
            builder: (context) => pantalla,
            settings: RouteSettings(name: rutaInicial),
          ),
        ];
      },

      // Mapa de rutas con nombre (S17): cada nombre construye su pantalla.
      routes: {
        Rutas.inicio: (context) => const ListaMovimientosScreen(),
        Rutas.nuevo: (context) => const NuevoMovimientoScreen(),
        Rutas.detalle: (context) => const DetalleMovimientoScreen(),
        Rutas.resumen: (context) => const ResumenScreen(),
        Rutas.ajustes: (context) => const AjustesScreen(),
        Rutas.login: (context) => const LoginScreen(),
        Rutas.personas: (context) => const PersonasScreen(),
        Rutas.personaForm: (context) => const PersonaFormScreen(),
        Rutas.personaDetalle: (context) => const PersonaDetalleScreen(),
        Rutas.deudaForm: (context) => const DeudaFormScreen(),
        Rutas.categorias: (context) => const CategoriasScreen(),
        Rutas.categoriaForm: (context) => const CategoriaFormScreen(),
        // NUEVO (paso 14)
        Rutas.presupuestos: (context) => const PresupuestosScreen(),
        Rutas.presupuestoForm: (context) => const PresupuestoFormScreen(),
      },
    );
  }
}