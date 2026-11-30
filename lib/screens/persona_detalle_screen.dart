import 'package:flutter/material.dart';

import '../data/api_cliente.dart';
import '../data/deuda_api.dart';
import '../data/persona_api.dart';
import '../models/deuda.dart';
import '../models/persona.dart';
import '../rutas.dart';
import '../tema.dart';
import '../utils/formato.dart';
import '../widgets/etiqueta_saldo.dart';
import 'deuda_form_screen.dart';

/// Detalle de una persona: su saldo, el historial de deudas y el botón Saldar.
class PersonaDetalleScreen extends StatefulWidget {
  const PersonaDetalleScreen({super.key});

  @override
  State<PersonaDetalleScreen> createState() => _PersonaDetalleScreenState();
}

class _PersonaDetalleScreenState extends State<PersonaDetalleScreen> {
  final PersonaApi _personaApi = PersonaApi();
  final DeudaApi _deudaApi = DeudaApi();

  Persona? _persona; // Llega como argumento (S17).
  Future<List<Deuda>>? _futureDeudas;
  bool _ocupado = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_persona == null) {
      final argumento = ModalRoute.of(context)?.settings.arguments;
      if (argumento is Persona) {
        _persona = argumento;
        _cargar();
      }
    }
  }

  void _cargar() {
    _futureDeudas = _deudaApi.listar(_persona!.id);
  }

  void _recargar() {
    setState(() {
      _cargar();
    });
  }

  void _mostrarMensaje(String texto) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<bool> _confirmar(String titulo, String mensaje, String accion) async {
    final respuesta = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        title: Text(titulo),
        content: Text(mensaje),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contextoDialogo, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(contextoDialogo, true),
            child: Text(accion),
          ),
        ],
      ),
    );
    return respuesta == true;
  }

  // ---------------- Acciones ----------------

  Future<void> _abrirFormularioDeuda([Deuda? deuda]) async {
    final guardo = await Navigator.pushNamed(
      context,
      Rutas.deudaForm,
      arguments: ArgumentosDeuda(persona: _persona!, deuda: deuda),
    );
    if (!mounted) return;
    if (guardo == true) _recargar();
  }

  Future<void> _editarPersona() async {
    final actualizada =
    await Navigator.pushNamed(context, Rutas.personaForm, arguments: _persona);
    if (!mounted) return;
    if (actualizada is Persona) {
      setState(() => _persona = actualizada);
    }
  }

  Future<void> _eliminarPersona() async {
    final ok = await _confirmar(
      '¿Eliminar a ${_persona!.nombre}?',
      'También se borrará todo su historial de deudas.',
      'Eliminar',
    );
    if (!ok || !mounted) return;

    setState(() => _ocupado = true);
    try {
      await _personaApi.eliminar(_persona!.id);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _ocupado = false);
      _mostrarMensaje(e.mensaje);
    }
  }

  Future<void> _saldar() async {
    final ok = await _confirmar(
      '¿Saldar cuentas?',
      'Todas las deudas pendientes con ${_persona!.nombre} se marcarán como pagadas.',
      'Saldar',
    );
    if (!ok || !mounted) return;

    setState(() => _ocupado = true);
    try {
      await _personaApi.saldar(_persona!.id);
      if (!mounted) return;
      _recargar();
      _mostrarMensaje('Cuentas saldadas con ${_persona!.nombre}.');
    } on ApiException catch (e) {
      if (mounted) _mostrarMensaje(e.mensaje);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  // ---------------- Interfaz ----------------

  @override
  Widget build(BuildContext context) {
    final persona = _persona;
    if (persona == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Persona')),
        body: const Center(child: Text('No se encontró la persona.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(persona.nombre),
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined),
            onPressed: _ocupado ? null : _editarPersona,
          ),
          IconButton(
            tooltip: 'Eliminar',
            icon: const Icon(Icons.delete_outline),
            onPressed: _ocupado ? null : _eliminarPersona,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _ocupado ? null : () => _abrirFormularioDeuda(),
        icon: const Icon(Icons.add),
        label: const Text('Agregar'),
      ),
      body: FutureBuilder<List<Deuda>>(
        future: _futureDeudas,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            final mensaje = snapshot.error is ApiException
                ? (snapshot.error as ApiException).mensaje
                : 'Ocurrió un error inesperado.';
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined,
                        size: 56, color: TemaApp.rojoSuave),
                    const SizedBox(height: 12),
                    Text(mensaje, textAlign: TextAlign.center),
                    TextButton(onPressed: _recargar, child: const Text('Reintentar')),
                  ],
                ),
              ),
            );
          }

          final deudas = snapshot.data ?? [];

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              _tarjetaSaldo(deudas),
              const SizedBox(height: 24),
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'Historial',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: TemaApp.textoSecundario,
                  ),
                ),
              ),
              if (deudas.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Todavía no hay movimientos con esta persona.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: TemaApp.textoSecundario),
                  ),
                ),
              ...deudas.map(_filaDeuda),
            ],
          );
        },
      ),
    );
  }

  /// Saldo calculado con las deudas cargadas (misma regla que la API).
  Widget _tarjetaSaldo(List<Deuda> deudas) {
    final saldo = Deuda.calcularSaldo(deudas);
    // where() filtra la lista: solo las que NO están pagadas.
    final pendientes = deudas.where((deuda) => !deuda.pagada).length;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TemaApp.borde),
      ),
      child: Column(
        children: [
          EtiquetaSaldo(saldo: saldo, grande: true),
          const SizedBox(height: 4),
          Text(
            pendientes == 0 ? 'Sin deudas pendientes' : '$pendientes pendiente(s)',
            style: const TextStyle(color: TemaApp.textoSecundario),
          ),
          if (pendientes > 0) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _ocupado ? null : _saldar,
              icon: const Icon(Icons.handshake_outlined),
              label: const Text('Saldar cuentas'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _filaDeuda(Deuda deuda) {
    final color = deuda.meDebe ? TemaApp.verde : TemaApp.rojoSuave;
    // Las pagadas se ven grises y tachadas.
    final estiloTachado = deuda.pagada
        ? const TextStyle(
      decoration: TextDecoration.lineThrough,
      color: TemaApp.textoSecundario,
    )
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(
              deuda.meDebe ? Icons.arrow_downward : Icons.arrow_upward,
              color: color,
              size: 20,
            ),
          ),
          title: Text(deuda.concepto, style: estiloTachado),
          subtitle: Text(
            '${deuda.meDebe ? 'Te debe' : 'Le debes'} · '
                '${Formato.fechaCorta(deuda.fecha)}'
                '${deuda.pagada ? ' · Pagada' : ''}',
            style: const TextStyle(color: TemaApp.textoSecundario),
          ),
          trailing: Text(
            Formato.dinero(deuda.monto),
            style: (estiloTachado ?? TextStyle(color: color))
                .copyWith(fontWeight: FontWeight.w600),
          ),
          onTap: _ocupado ? null : () => _abrirFormularioDeuda(deuda),
        ),
      ),
    );
  }
}