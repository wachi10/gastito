import 'package:flutter/material.dart';

import '../data/api_cliente.dart';
import '../services/preferencias_service.dart';
import '../tema.dart';

/// Ajustes de la app. Por ahora: la dirección del servidor.
/// (Más adelante: cuenta, respaldo y exportar a CSV.)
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

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController();
    _cargarUrl();
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _cargarUrl() async {
    final url = await _preferencias.obtenerUrlServidor();
    if (!mounted) return;
    _urlController.text = url;
  }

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _etiqueta('Servidor'),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TemaApp.borde),
            ),
            child: Form(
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

          // PASO 10: aquí irá la sección "Cuenta" (usuario y cerrar sesión).
          // PASO 13: aquí irán "Respaldo" y "Exportar a CSV".
        ],
      ),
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