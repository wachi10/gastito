import 'package:flutter/material.dart';

import '../data/movimiento_repository.dart';
import '../data/presupuesto_repository.dart';
import '../models/categorias.dart';
import '../models/movimiento.dart';
import '../models/presupuesto.dart';
import '../tema.dart';
import '../utils/formato.dart';

/// Lo que recibe el formulario de presupuesto.
class ArgumentosPresupuesto {
  final DateTime mes;
  final Presupuesto? presupuesto; // null = presupuesto nuevo.
  final List<String> categoriasUsadas; // Ya tienen presupuesto ese mes.

  const ArgumentosPresupuesto({
    required this.mes,
    this.presupuesto,
    required this.categoriasUsadas,
  });
}

/// Formulario para crear o editar un presupuesto.
class PresupuestoFormScreen extends StatefulWidget {
  const PresupuestoFormScreen({super.key});

  @override
  State<PresupuestoFormScreen> createState() => _PresupuestoFormScreenState();
}

class _PresupuestoFormScreenState extends State<PresupuestoFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final PresupuestoRepository _repositorio = PresupuestoRepository();

  late final TextEditingController _limiteController;

  ArgumentosPresupuesto? _argumentos;
  String? _categoria;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _limiteController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argumentos == null) {
      final argumento = ModalRoute.of(context)?.settings.arguments;
      if (argumento is ArgumentosPresupuesto) {
        _argumentos = argumento;
        final presupuesto = argumento.presupuesto;
        if (presupuesto != null) {
          _categoria = presupuesto.categoria;
          _limiteController.text = presupuesto.limite == presupuesto.limite.roundToDouble()
              ? presupuesto.limite.toStringAsFixed(0)
              : presupuesto.limite.toStringAsFixed(2);
        } else {
          final disponibles = _categoriasDisponibles();
          _categoria = disponibles.isNotEmpty ? disponibles.first : null;
        }
      }
    }
  }

  @override
  void dispose() {
    _limiteController.dispose();
    super.dispose();
  }

  /// Egresos que todavía no tienen presupuesto este mes
  /// (más la categoría actual, si estamos editando).
  List<String> _categoriasDisponibles() {
    final argumentos = _argumentos!;
    final actual = argumentos.presupuesto?.categoria;
    return Categorias.egresos
        .map((categoria) => categoria.nombre)
        .where((nombre) => nombre == actual || !argumentos.categoriasUsadas.contains(nombre))
        .toList();
  }

  double? _leerLimite(String texto) =>
      double.tryParse(texto.trim().replaceAll(',', ''));

  String? _validarLimite(String? texto) {
    if (texto == null || texto.trim().isEmpty) return 'Escribe el límite';
    final limite = _leerLimite(texto);
    if (limite == null) return 'Escribe un número válido';
    if (limite <= 0) return 'El límite debe ser mayor a 0';
    if (limite > 1000000) return 'El límite es demasiado grande';
    return null;
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _guardando = true);

    final argumentos = _argumentos!;
    final limite = _leerLimite(_limiteController.text)!;

    try {
      if (argumentos.presupuesto == null) {
        await _repositorio.crear(
          categoria: _categoria!,
          mes: argumentos.mes,
          limite: limite,
        );
      } else {
        await _repositorio.actualizar(
          id: argumentos.presupuesto!.id,
          categoria: _categoria!,
          limite: limite,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on DatosException catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.mensaje)));
    }
  }

  Future<void> _eliminar() async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        title: const Text('¿Eliminar este presupuesto?'),
        content: const Text('Tus movimientos no se borran.'),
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
      await _repositorio.eliminar(_argumentos!.presupuesto!.id);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on DatosException catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.mensaje)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final argumentos = _argumentos;
    if (argumentos == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Presupuesto')),
        body: const Center(child: Text('Faltan datos para abrir el formulario.')),
      );
    }

    final editando = argumentos.presupuesto != null;
    final disponibles = _categoriasDisponibles();

    return Scaffold(
      appBar: AppBar(
        title: Text(editando ? 'Editar presupuesto' : 'Nuevo presupuesto'),
        actions: [
          if (editando)
            IconButton(
              tooltip: 'Eliminar',
              icon: const Icon(Icons.delete_outline),
              onPressed: _guardando ? null : _eliminar,
            ),
        ],
      ),
      body: disponibles.isEmpty
          ? const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Todas las categorías ya tienen presupuesto este mes.',
            textAlign: TextAlign.center,
          ),
        ),
      )
          : Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            // --- Mes ---
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TemaApp.borde),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_month_outlined,
                      color: TemaApp.textoSecundario),
                  const SizedBox(width: 12),
                  Text(
                    Formato.mesAnio(argumentos.mes),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // --- Categoría (solo egresos) ---
            _etiqueta('Categoría'),
            DropdownButtonFormField<String>(
              initialValue: _categoria,
              items: disponibles.map((nombre) {
                return DropdownMenuItem<String>(
                  value: nombre,
                  child: Row(
                    children: [
                      Icon(Categorias.iconoDe(Movimiento.tipoEgreso, nombre), size: 20),
                      const SizedBox(width: 12),
                      Text(nombre),
                    ],
                  ),
                );
              }).toList(),
              onChanged: _guardando
                  ? null
                  : (valor) => setState(() => _categoria = valor),
              validator: (valor) => valor == null ? 'Elige una categoría' : null,
            ),
            const SizedBox(height: 16),

            // --- Límite ---
            _etiqueta('Límite del mes'),
            TextFormField(
              controller: _limiteController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(prefixText: '\$ ', hintText: '0.00'),
              validator: _validarLimite,
              onFieldSubmitted: (_) => _guardar(),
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