import 'package:flutter/material.dart';

import '../data/api_cliente.dart';
import '../data/persona_api.dart';
import '../models/persona.dart';

/// Formulario para agregar o editar una persona.
/// Si recibe una Persona como argumento, edita; si no, crea una nueva.
class PersonaFormScreen extends StatefulWidget {
  const PersonaFormScreen({super.key});

  @override
  State<PersonaFormScreen> createState() => _PersonaFormScreenState();
}

class _PersonaFormScreenState extends State<PersonaFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final PersonaApi _api = PersonaApi();

  late final TextEditingController _nombreController;
  late final TextEditingController _telefonoController;

  Persona? _personaEditada; // null = persona nueva.
  bool _argumentosLeidos = false;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _nombreController = TextEditingController();
    _telefonoController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Leemos el argumento una sola vez (S17).
    if (!_argumentosLeidos) {
      _argumentosLeidos = true;
      final argumento = ModalRoute.of(context)?.settings.arguments;
      if (argumento is Persona) {
        _personaEditada = argumento;
        _nombreController.text = argumento.nombre;
        _telefonoController.text = argumento.telefono ?? '';
      }
    }
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _telefonoController.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _guardando = true);

    final nombre = _nombreController.text.trim();
    final telefono = _telefonoController.text.trim();

    try {
      final persona = _personaEditada == null
          ? await _api.crear(nombre: nombre, telefono: telefono.isEmpty ? null : telefono)
          : await _api.actualizar(
        _personaEditada!.id,
        nombre: nombre,
        telefono: telefono.isEmpty ? null : telefono,
      );
      if (!mounted) return;
      // Regresamos la persona guardada a la pantalla anterior.
      Navigator.pop(context, persona);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.mensaje)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final editando = _personaEditada != null;

    return Scaffold(
      appBar: AppBar(title: Text(editando ? 'Editar persona' : 'Nueva persona')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nombreController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Nombre',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (texto) {
                if (texto == null || texto.trim().length < 2) {
                  return 'Escribe el nombre (mínimo 2 letras)';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _telefonoController,
              keyboardType: TextInputType.phone, // Teclado de números.
              maxLength: 20,
              decoration: const InputDecoration(
                labelText: 'Teléfono (opcional)',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: 16),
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
}