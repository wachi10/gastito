import 'package:flutter/material.dart';

import '../data/api_cliente.dart';
import '../data/categoria_repository.dart'; // NUEVO (paso 13)
import '../data/database_helper.dart'; // NUEVO (paso 13)
import '../data/usuario_api.dart';
import '../rutas.dart';
import '../services/preferencias_service.dart';
import '../tema.dart';

/// Pantalla para iniciar sesión o crear una cuenta.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final UsuarioApi _usuarioApi = UsuarioApi();
  final PreferenciasService _preferencias = PreferenciasService();

  // Controladores: se crean en initState y se liberan en dispose (S10).
  late final TextEditingController _nombreController;
  late final TextEditingController _correoController;
  late final TextEditingController _passwordController;

  bool _modoRegistro = false; // false = Iniciar sesión, true = Crear cuenta.
  bool _cargando = false;
  bool _verPassword = false;

  @override
  void initState() {
    super.initState();
    _nombreController = TextEditingController();
    _correoController = TextEditingController();
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _correoController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ---------------- Validaciones (las mismas reglas que la API) ----------------

  String? _validarNombre(String? texto) {
    if (texto == null || texto.trim().length < 2) {
      return 'Escribe tu nombre (mínimo 2 letras)';
    }
    return null;
  }

  String? _validarCorreo(String? texto) {
    final correo = texto?.trim() ?? '';
    if (correo.isEmpty) return 'Escribe tu correo';
    if (!correo.contains('@') || !correo.contains('.')) {
      return 'Escribe un correo válido';
    }
    return null;
  }

  String? _validarPassword(String? texto) {
    if (texto == null || texto.isEmpty) return 'Escribe tu contraseña';
    if (_modoRegistro && texto.length < 6) {
      return 'La contraseña debe tener al menos 6 caracteres';
    }
    return null;
  }

  // ---------------- Acciones ----------------

  void _cambiarModo() {
    setState(() => _modoRegistro = !_modoRegistro);
  }

  Future<void> _enviar() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _cargando = true);

    try {
      final usuario = _modoRegistro
          ? await _usuarioApi.registrar(
        nombre: _nombreController.text.trim(),
        correo: _correoController.text.trim(),
        password: _passwordController.text,
      )
          : await _usuarioApi.iniciarSesion(
        correo: _correoController.text.trim(),
        password: _passwordController.text,
      );

      // Guardamos la sesión en SharedPreferences para no pedirla otra vez.
      await _preferencias.guardarSesion(usuario);

      // NUEVO (paso 13): preparamos los datos locales de ESTA cuenta.
      try {
        // Los datos de antes de la versión 3 pasan a ser de esta cuenta.
        await DatabaseHelper.instancia.asignarDatosSinUsuario(usuario.id);
        // Cargamos sus categorías personalizadas.
        await CategoriaRepository().cargarEnCatalogo();
      } catch (error) {
        debugPrint('[Login] No se pudieron preparar los datos locales: $error');
      }

      if (!mounted) return;
      // pushNamedAndRemoveUntil abre la lista y BORRA la pila anterior:
      // así el botón "Atrás" no regresa al login.
      Navigator.pushNamedAndRemoveUntil(context, Rutas.inicio, (ruta) => false);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.mensaje),
          // Si ni siquiera hubo respuesta (sin conexión), ofrecemos ir a Ajustes.
          action: e.codigoHttp == null
              ? SnackBarAction(
            label: 'Ajustes',
            onPressed: () => Navigator.pushNamed(context, Rutas.ajustes),
          )
              : null,
        ),
      );
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  // ---------------- Interfaz ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          // SingleChildScrollView: permite hacer scroll si el teclado tapa los campos.
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- Encabezado ---
                  Center(
                    child: Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        color: TemaApp.verde.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 44,
                        color: TemaApp.verde,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Gastito',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: TemaApp.textoPrincipal,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _modoRegistro ? 'Crea tu cuenta' : 'Inicia sesión para continuar',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: TemaApp.textoSecundario),
                  ),
                  const SizedBox(height: 32),

                  // --- Nombre (solo al crear cuenta) ---
                  if (_modoRegistro) ...[
                    TextFormField(
                      controller: _nombreController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nombre',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: _validarNombre,
                    ),
                    const SizedBox(height: 16),
                  ],

                  // --- Correo ---
                  TextFormField(
                    controller: _correoController,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Correo',
                      prefixIcon: Icon(Icons.mail_outline),
                    ),
                    validator: _validarCorreo,
                  ),
                  const SizedBox(height: 16),

                  // --- Contraseña ---
                  TextFormField(
                    controller: _passwordController,
                    obscureText: !_verPassword, // Muestra puntos en vez de letras.
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: _verPassword ? 'Ocultar' : 'Mostrar',
                        icon: Icon(_verPassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined),
                        onPressed: () => setState(() => _verPassword = !_verPassword),
                      ),
                    ),
                    validator: _validarPassword,
                    onFieldSubmitted: (_) => _enviar(),
                  ),
                  const SizedBox(height: 24),

                  // --- Botón principal ---
                  ElevatedButton(
                    onPressed: _cargando ? null : _enviar,
                    child: _cargando
                        ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                        : Text(_modoRegistro ? 'Crear cuenta' : 'Iniciar sesión'),
                  ),
                  const SizedBox(height: 8),

                  // --- Cambiar entre iniciar sesión y crear cuenta ---
                  TextButton(
                    onPressed: _cargando ? null : _cambiarModo,
                    child: Text(_modoRegistro
                        ? '¿Ya tienes cuenta? Inicia sesión'
                        : '¿No tienes cuenta? Crea una'),
                  ),

                  const SizedBox(height: 24),
                  // --- Configurar el servidor ---
                  TextButton.icon(
                    onPressed: () => Navigator.pushNamed(context, Rutas.ajustes),
                    icon: const Icon(Icons.dns_outlined, size: 18),
                    label: const Text('Configurar servidor'),
                    style: TextButton.styleFrom(
                      foregroundColor: TemaApp.textoSecundario,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}