import 'package:flutter/material.dart';

import '../data/api_cliente.dart';
import '../data/movimiento_repository.dart'; // NUEVO (paso 16)
import '../data/respaldo_api.dart'; // NUEVO (paso 16)
import '../models/categorias.dart';
import '../models/respaldo.dart'; // NUEVO (paso 16)
import '../models/usuario.dart';
import '../rutas.dart';
import '../services/exportar_service.dart'; // NUEVO (paso 16)
import '../services/image_service.dart'; // NUEVO (paso 16)
import '../services/preferencias_service.dart';
import '../tema.dart';
import '../utils/formato.dart'; // NUEVO (paso 16)

/// Ajustes de la app: servidor, cuenta, respaldo en la nube y exportar a CSV.
class AjustesScreen extends StatefulWidget {
  const AjustesScreen({super.key});

  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  final _formKey = GlobalKey<FormState>();
  final PreferenciasService _preferencias = PreferenciasService();
  final ApiCliente _api = ApiCliente.instancia;

  // NUEVO (paso 16)
  final MovimientoRepository _movimientos = MovimientoRepository();
  final RespaldoApi _respaldoApi = RespaldoApi();
  final ExportarService _exportarService = ExportarService();
  final ImageService _imageService = ImageService();

  late final TextEditingController _urlController;

  bool _probando = false;
  bool? _conectado; // null = todavía no se ha probado.
  String _mensajeEstado = '';

  Usuario? _usuario; // La sesión actual (null si no hay).

  // NUEVO (paso 16): estado del respaldo y de la exportación.
  String _estadoRespaldo = 'Consultando…';
  bool _trabajandoRespaldo = false;
  bool _exportando = false;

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
    if (usuario != null) {
      _consultarRespaldo(); // NUEVO (paso 16)
    }
  }

  void _mostrarMensaje(String texto) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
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
      if (_usuario != null) _consultarRespaldo();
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
    // Olvidamos las categorías de esta cuenta.
    Categorias.establecerPersonalizadas(const []);

    if (!mounted) return;
    // Volvemos al login y borramos la pila: "Atrás" ya no regresa a la app.
    Navigator.pushNamedAndRemoveUntil(context, Rutas.login, (ruta) => false);
  }

  // ---------------- NUEVO (paso 16): Respaldo ----------------

  /// Pregunta al servidor cuándo fue el último respaldo.
  Future<void> _consultarRespaldo() async {
    setState(() => _estadoRespaldo = 'Consultando…');
    try {
      final respaldo = await _respaldoApi.obtener();
      if (!mounted) return;
      setState(() => _estadoRespaldo = _describirRespaldo(respaldo));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _estadoRespaldo = e.mensaje);
    }
  }

  String _describirRespaldo(Respaldo respaldo) {
    final fecha = respaldo.respaldadoEn;
    if (fecha == null) return 'Aún no has hecho ningún respaldo.';
    return 'Último respaldo: ${Formato.fechaHora(fecha)} · '
        '${respaldo.total} movimiento(s)';
  }

  /// Sube todos los movimientos del celular al servidor (MySQL).
  Future<void> _respaldar() async {
    setState(() => _trabajandoRespaldo = true);
    try {
      final movimientos = await _movimientos.listarTodos();
      if (movimientos.isEmpty) {
        _mostrarMensaje('No tienes movimientos para respaldar.');
        return;
      }
      final respaldo = await _respaldoApi.subir(movimientos);
      if (!mounted) return;
      setState(() => _estadoRespaldo = _describirRespaldo(respaldo));
      _mostrarMensaje('Se respaldaron ${respaldo.total} movimientos.');
    } on ApiException catch (e) {
      if (mounted) _mostrarMensaje(e.mensaje);
    } on DatosException catch (e) {
      if (mounted) _mostrarMensaje(e.mensaje);
    } finally {
      if (mounted) setState(() => _trabajandoRespaldo = false);
    }
  }

  /// Reemplaza los movimientos del celular por los del respaldo.
  Future<void> _restaurar() async {
    setState(() => _trabajandoRespaldo = true);
    try {
      // 1. Descargar el respaldo y ver cuántos movimientos hay en el celular.
      final respaldo = await _respaldoApi.obtener();
      if (respaldo.total == 0) {
        _mostrarMensaje('No hay ningún respaldo en el servidor.');
        return;
      }
      final actuales = await _movimientos.listarTodos();
      if (!mounted) return;

      // 2. Confirmar: esta acción reemplaza los datos del celular.
      final confirmado = await showDialog<bool>(
        context: context,
        builder: (contextoDialogo) => AlertDialog(
          title: const Text('¿Restaurar respaldo?'),
          content: Text(
            'Tus ${actuales.length} movimiento(s) de este celular se reemplazarán '
                'por los ${respaldo.total} del respaldo.\n\n'
                'Las fotos de los tickets no se guardan en el respaldo.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(contextoDialogo, false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(contextoDialogo, true),
              style: TextButton.styleFrom(foregroundColor: TemaApp.rojoSuave),
              child: const Text('Restaurar'),
            ),
          ],
        ),
      );
      if (confirmado != true) return;

      // 3. Reemplazar en SQLite (en una transacción).
      await _movimientos.reemplazarTodos(respaldo.movimientos);

      // 4. Borrar las fotos de los movimientos que se reemplazaron.
      for (final movimiento in actuales) {
        if (movimiento.tieneImagen) {
          await _imageService.eliminarImagen(movimiento.rutaImagen);
        }
      }

      if (!mounted) return;
      _mostrarMensaje('Se restauraron ${respaldo.total} movimientos.');
      // Volvemos a la lista, que se carga de nuevo con los datos restaurados.
      Navigator.pushNamedAndRemoveUntil(context, Rutas.inicio, (ruta) => false);
    } on ApiException catch (e) {
      if (mounted) _mostrarMensaje(e.mensaje);
    } on DatosException catch (e) {
      if (mounted) _mostrarMensaje(e.mensaje);
    } finally {
      if (mounted) setState(() => _trabajandoRespaldo = false);
    }
  }

  // ---------------- NUEVO (paso 16): Exportar ----------------

  /// Crea el archivo CSV y abre el menú "Compartir".
  Future<void> _exportar() async {
    setState(() => _exportando = true);
    try {
      final movimientos = await _movimientos.listarTodos();
      if (movimientos.isEmpty) {
        _mostrarMensaje('No tienes movimientos para exportar.');
        return;
      }
      final archivo = await _exportarService.guardarCsv(movimientos);
      await _exportarService.compartir(archivo);
    } on DatosException catch (e) {
      if (mounted) _mostrarMensaje(e.mensaje);
    } on ExportarException catch (e) {
      if (mounted) _mostrarMensaje(e.mensaje);
    } finally {
      if (mounted) setState(() => _exportando = false);
    }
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

          // --- NUEVO (paso 16): solo con sesión iniciada ---
          if (_usuario != null) ...[
            const SizedBox(height: 24),
            _etiqueta('Respaldo en la nube'),
            _tarjeta(_seccionRespaldo()),
            const SizedBox(height: 24),
            _etiqueta('Exportar'),
            _tarjeta(_seccionExportar()),
          ],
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

  /// NUEVO (paso 16)
  Widget _seccionRespaldo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.cloud_outlined, color: TemaApp.textoSecundario),
            const SizedBox(width: 8),
            Expanded(child: Text(_estadoRespaldo)),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Guarda tus movimientos en el servidor. Las fotos de los tickets no se incluyen.',
          style: TextStyle(color: TemaApp.textoSecundario, fontSize: 12),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _trabajandoRespaldo ? null : _respaldar,
          icon: _trabajandoRespaldo
              ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
              : const Icon(Icons.cloud_upload_outlined),
          label: const Text('Respaldar ahora'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _trabajandoRespaldo ? null : _restaurar,
          icon: const Icon(Icons.cloud_download_outlined),
          label: const Text('Restaurar respaldo'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ],
    );
  }

  /// NUEVO (paso 16)
  Widget _seccionExportar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Crea un archivo CSV con todos tus movimientos para abrirlo en Excel.',
          style: TextStyle(color: TemaApp.textoSecundario),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _exportando ? null : _exportar,
          icon: _exportando
              ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
              : const Icon(Icons.table_view_outlined),
          label: const Text('Exportar a Excel (CSV)'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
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