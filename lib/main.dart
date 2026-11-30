import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart'; // NUEVO (paso 11)

import 'rutas.dart';
import 'screens/ajustes_screen.dart';
import 'screens/detalle_movimiento_screen.dart';
import 'screens/deuda_form_screen.dart'; // NUEVO (paso 11)
import 'screens/lista_movimientos_screen.dart';
import 'screens/login_screen.dart';
import 'screens/nuevo_movimiento_screen.dart';
import 'screens/persona_detalle_screen.dart'; // NUEVO (paso 11)
import 'screens/persona_form_screen.dart'; // NUEVO (paso 11)
import 'screens/personas_screen.dart'; // NUEVO (paso 11)
import 'screens/resumen_screen.dart';
import 'services/preferencias_service.dart';
import 'tema.dart';

/// Punto de entrada de Gastito.
///
/// Antes de abrir la app revisamos si hay una sesión guardada,
/// para decidir si se muestra el login o la lista.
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

      // NUEVO (paso 11): app en español (calendario, botones del sistema, etc.).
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
        // NUEVO (paso 11)
        Rutas.personas: (context) => const PersonasScreen(),
        Rutas.personaForm: (context) => const PersonaFormScreen(),
        Rutas.personaDetalle: (context) => const PersonaDetalleScreen(),
        Rutas.deudaForm: (context) => const DeudaFormScreen(),
      },
    );
  }
}