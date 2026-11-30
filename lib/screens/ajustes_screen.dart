import 'package:flutter/material.dart';

import '../data/api_cliente.dart';
import '../models/categorias.dart'; // NUEVO (paso 13)
import '../models/usuario.dart';
import '../rutas.dart';
import '../services/preferencias_service.dart';
import '../tema.dart';

/// Ajustes de la app: dirección del servidor y cuenta.
/// (Más adelante: respaldo y exportar a CSV.)
class AjustesScreen extends StatefulWidget {
  const AjustesScreen({super.key});

  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  final _formKey = GlobalKey<FormState>();
  final PreferenciasService _preferencias = PreferenciasService();
  final ApiCliente _api = ApiCliente.instancia;

  late final TextEditingController _urlController;

  bool _probando = false;
  bool? _conectado; // null = todavía no se ha probado.
  String _mensajeEstado = '';

  Usuario? _usuario; // La sesión actual (null si no hay).

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController();
    _cargarDatos();
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  /// Lee de SharedPreferences la dirección del servidor y la sesión.
  Future<void> _cargarDatos() async {
    final url = await _preferencias.obtenerUrlServidor();
    final usuario = await _preferencias.obtenerSesion();
    if (!mounted) return;
    setState(() {
      _urlController.text = url;
      _usuario = usuario;
    });
  }

  // ---------------- Servidor ----------------

  String? _validarUrl(String? texto) {
    if (texto == null || texto.trim().isEmpty) {
      return 'Escribe la dirección del servidor';
    }
    final uri = Uri.tryParse(PreferenciasService.normalizarUrl(texto));
    if (uri == null || uri.host.isEmpty) {
      return 'La dirección no es válida';
    }
    return null;
  }

  Future<void> _guardarYProbar() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _probando = true;
      _conectado = null;
    });

    // Guardamos la dirección ya limpia y la mostramos así en el campo.
    final url = PreferenciasService.normalizarUrl(_urlController.text);
    _urlController.text = url;
    await _preferencias.guardarUrlServidor(url);

    try {
      final mensaje = await _api.probarConexion();
      if (!mounted) return;
      setState(() {
        _conectado = true;
        _mensajeEstado = mensaje;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _conectado = false;
        _mensajeEstado = e.mensaje;
      });
    } finally {
      if (mounted) setState(() => _probando = false);
    }
  }

  // ---------------- Cuenta ----------------

  Future<void> _cerrarSesion() async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text(
            'Tus movimientos guardados en este celular no se borran.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contextoDialogo, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(contextoDialogo, true),
            style: TextButton.styleFrom(foregroundColor: TemaApp.rojoSuave),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;

    await _preferencias.cerrarSesion();
    // NUEVO (paso 13): olvidamos las categorías de esta cuenta.
    Categorias.establecerPersonalizadas(const []);

    if (!mounted) return;
    // Volvemos al login y borramos la pila: "Atrás" ya no regresa a la app.
    Navigator.pushNamedAndRemoveUntil(context, Rutas.login, (ruta) => false);
  }

  // ---------------- Interfaz ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // --- Servidor ---
          _etiqueta('Servidor'),
          _tarjeta(
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Dirección de la API de Gastito (la IP de la laptop y el puerto 8000).',
                    style: TextStyle(color: TemaApp.textoSecundario),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _urlController,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      hintText: 'http://192.168.1.70:8000',
                      prefixIcon: Icon(Icons.dns_outlined),
                    ),
                    validator: _validarUrl,
                    onFieldSubmitted: (_) => _guardarYProbar(),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _probando ? null : _guardarYProbar,
                    child: _probando
                        ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                        : const Text('Guardar y probar conexión'),
                  ),
                  if (_conectado != null) ...[
                    const SizedBox(height: 12),
                    _estadoConexion(),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // --- Cuenta ---
          _etiqueta('Cuenta'),
          _tarjeta(_seccionCuenta()),

          // PASO 16: aquí irán "Respaldo" y "Exportar a CSV".
        ],
      ),
    );
  }

  Widget _seccionCuenta() {
    final usuario = _usuario;
    if (usuario == null) {
      return const Text(
        'No has iniciado sesión.',
        style: TextStyle(color: TemaApp.textoSecundario),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            // Círculo con la inicial del nombre.
            CircleAvatar(
              radius: 24,
              backgroundColor: TemaApp.verde.withValues(alpha: 0.12),
              child: Text(
                usuario.nombre.isNotEmpty ? usuario.nombre[0].toUpperCase() : '?',
                style: const TextStyle(
                  color: TemaApp.verde,
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    usuario.nombre,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: TemaApp.textoPrincipal,
                    ),
                  ),
                  Text(
                    usuario.correo,
                    style: const TextStyle(color: TemaApp.textoSecundario),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _cerrarSesion,
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión'),
          style: OutlinedButton.styleFrom(
            foregroundColor: TemaApp.rojoSuave,
            side: const BorderSide(color: TemaApp.borde),
            minimumSize: const Size.fromHeight(48),
          ),
        ),
      ],
    );
  }

  /// Mensaje verde (conectado) o rojo (error).
  Widget _estadoConexion() {
    final ok = _conectado == true;
    final color = ok ? TemaApp.verde : TemaApp.rojoSuave;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(ok ? Icons.check_circle_outline : Icons.error_outline, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(_mensajeEstado, style: TextStyle(color: color))),
      ],
    );
  }

  Widget _tarjeta(Widget hijo) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TemaApp.borde),
      ),
      child: hijo,
    );
  }

  Widget _etiqueta(String texto) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: TemaApp.textoSecundario,
        ),
      ),
    );
  }
}