import 'package:flutter/material.dart';

import 'rutas.dart';
import 'screens/ajustes_screen.dart';
import 'screens/detalle_movimiento_screen.dart';
import 'screens/lista_movimientos_screen.dart';
import 'screens/login_screen.dart'; // NUEVO (paso 10)
import 'screens/nuevo_movimiento_screen.dart';
import 'screens/resumen_screen.dart';
import 'services/preferencias_service.dart'; // NUEVO (paso 10)
import 'tema.dart';

/// Punto de entrada de Gastito.
///
/// NUEVO (paso 10): antes de abrir la app revisamos si hay una sesión
/// guardada, para decidir si se muestra el login o la lista.
Future<void> main() async {
  // Necesario para usar SharedPreferences antes de runApp.
  WidgetsFlutterBinding.ensureInitialized();

  final sesion = await PreferenciasService().obtenerSesion();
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

      // NUEVO (paso 10): la primera pantalla depende de si hay sesión.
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
        Rutas.login: (context) => const LoginScreen(), // NUEVO (paso 10)
      },
    );
  }
}