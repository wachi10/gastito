import 'package:flutter/material.dart';

import '../data/api_cliente.dart';
import '../data/deuda_api.dart';
import '../models/deuda.dart';
import '../models/persona.dart';
import '../tema.dart';
import '../utils/formato.dart';

/// Lo que recibe el formulario: la persona y, si se edita, la deuda.
class ArgumentosDeuda {
  final Persona persona;
  final Deuda? deuda; // null = deuda nueva.

  const ArgumentosDeuda({required this.persona, this.deuda});
}

/// Formulario de deuda. Tiene los 4 tipos de campo que pide la tarea:
/// texto (concepto), número (monto), lógico (pagada) y fecha (showDatePicker).
class DeudaFormScreen extends StatefulWidget {
  const DeudaFormScreen({super.key});

  @override
  State<DeudaFormScreen> createState() => _DeudaFormScreenState();
}

class _DeudaFormScreenState extends State<DeudaFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final DeudaApi _api = DeudaApi();

  late final TextEditingController _montoController;
  late final TextEditingController _conceptoController;

  ArgumentosDeuda? _argumentos;
  String _tipo = Deuda.tipoMeDebe;
  DateTime _fecha = DateTime.now();
  bool _pagada = false;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _montoController = TextEditingController();
    _conceptoController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argumentos == null) {
      final argumento = ModalRoute.of(context)?.settings.arguments;
      if (argumento is ArgumentosDeuda) {
        _argumentos = argumento;
        final deuda = argumento.deuda;
        if (deuda != null) {
          // Editando: llenamos el formulario con los datos actuales.
          _tipo = deuda.tipo;
          _montoController.text = deuda.monto == deuda.monto.roundToDouble()
              ? deuda.monto.toStringAsFixed(0)
              : deuda.monto.toStringAsFixed(2);
          _conceptoController.text = deuda.concepto;
          _fecha = deuda.fecha;
          _pagada = deuda.pagada;
        }
      }
    }
  }

  @override
  void dispose() {
    _montoController.dispose();
    _conceptoController.dispose();
    super.dispose();
  }

  // ---------------- Validaciones ----------------

  double? _leerMonto(String texto) =>
      double.tryParse(texto.trim().replaceAll(',', ''));

  String? _validarMonto(String? texto) {
    if (texto == null || texto.trim().isEmpty) return 'Escribe el monto';
    final monto = _leerMonto(texto);
    if (monto == null) return 'Escribe un número válido';
    if (monto <= 0) return 'El monto debe ser mayor a 0';
    if (monto > 1000000) return 'El monto es demasiado grande';
    return null;
  }

  String? _validarConcepto(String? texto) {
    if (texto == null || texto.trim().length < 2) {
      return 'Escribe un concepto (mínimo 2 letras)';
    }
    return null;
  }

  // ---------------- Acciones ----------------

  /// Selector de fecha de Flutter (un calendario en ventana).
  Future<void> _elegirFecha() async {
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Fecha de la deuda',
    );
    if (elegida != null) {
      setState(() => _fecha = elegida);
    }
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _guardando = true);

    final argumentos = _argumentos!;
    final monto = _leerMonto(_montoController.text)!;
    final concepto = _conceptoController.text.trim();

    try {
      if (argumentos.deuda == null) {
        await _api.crear(
          argumentos.persona.id,
          tipo: _tipo,
          monto: monto,
          concepto: concepto,
          fecha: _fecha,
          pagada: _pagada,
        );
      } else {
        await _api.actualizar(
          argumentos.deuda!.id,
          tipo: _tipo,
          monto: monto,
          concepto: concepto,
          fecha: _fecha,
          pagada: _pagada,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true); // true = hay cambios, recargar.
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.mensaje)));
    }
  }

  Future<void> _eliminar() async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        title: const Text('¿Eliminar esta deuda?'),
        content: const Text('Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contextoDialogo, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(contextoDialogo, true),
            style: TextButton.styleFrom(foregroundColor: TemaApp.rojoSuave),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;

    setState(() => _guardando = true);
    try {
      await _api.eliminar(_argumentos!.deuda!.id);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.mensaje)));
    }
  }

  // ---------------- Interfaz ----------------

  @override
  Widget build(BuildContext context) {
    final argumentos = _argumentos;
    if (argumentos == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Deuda')),
        body: const Center(child: Text('Faltan datos para abrir el formulario.')),
      );
    }

    final nombre = argumentos.persona.nombre;
    final editando = argumentos.deuda != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(editando ? 'Editar deuda' : 'Nueva deuda'),
        actions: [
          if (editando)
            IconButton(
              tooltip: 'Eliminar',
              icon: const Icon(Icons.delete_outline),
              onPressed: _guardando ? null : _eliminar,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            // --- Tipo (S11: RadioGroup) ---
            _etiqueta('¿Quién le debe a quién?'),
            _tarjeta(
              RadioGroup<String>(
                groupValue: _tipo,
                onChanged: (valor) {
                  if (valor != null) setState(() => _tipo = valor);
                },
                child: Column(
                  children: [
                    RadioListTile<String>(
                      value: Deuda.tipoMeDebe,
                      title: Text('$nombre me debe'),
                      subtitle: const Text('Le prestaste o pagaste algo por él'),
                    ),
                    RadioListTile<String>(
                      value: Deuda.tipoLeDebo,
                      title: Text('Yo le debo a $nombre'),
                      subtitle: const Text('Te prestó o pagó algo por ti'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // --- Monto (campo numérico) ---
            _etiqueta('Monto'),
            TextFormField(
              controller: _montoController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(prefixText: '\$ ', hintText: '0.00'),
              validator: _validarMonto,
            ),
            const SizedBox(height: 16),

            // --- Concepto (campo de texto) ---
            _etiqueta('Concepto'),
            TextFormField(
              controller: _conceptoController,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 150,
              decoration: const InputDecoration(hintText: 'Ej. Me compró una hamburguesa'),
              validator: _validarConcepto,
            ),
            const SizedBox(height: 8),

            // --- Fecha (selector de fecha) ---
            _etiqueta('Fecha'),
            _tarjeta(
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: Text(Formato.fechaCompleta(_fecha)),
                trailing: const Text('Cambiar', style: TextStyle(color: TemaApp.verde)),
                onTap: _guardando ? null : _elegirFecha,
              ),
            ),
            const SizedBox(height: 16),

            // --- Pagada (campo lógico: Switch) ---
            _tarjeta(
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _pagada,
                onChanged: _guardando ? null : (valor) => setState(() => _pagada = valor),
                title: const Text('Ya está pagada'),
                subtitle: const Text('Las deudas pagadas no cuentan en el saldo'),
              ),
            ),
            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: _guardando ? null : _guardar,
              child: _guardando
                  ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
                  : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjeta(Widget hijo) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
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