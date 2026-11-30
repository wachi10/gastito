import 'package:flutter/material.dart';

import '../data/categoria_repository.dart';
import '../data/movimiento_repository.dart';
import '../models/categorias.dart';
import '../models/movimiento.dart';
import '../tema.dart';

/// Formulario para crear una categoría personalizada.
class CategoriaFormScreen extends StatefulWidget {
  const CategoriaFormScreen({super.key});

  @override
  State<CategoriaFormScreen> createState() => _CategoriaFormScreenState();
}

class _CategoriaFormScreenState extends State<CategoriaFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final CategoriaRepository _repositorio = CategoriaRepository();

  late final TextEditingController _nombreController;

  String _tipo = Movimiento.tipoEgreso;
  int _iconoIndice = 0;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _nombreController = TextEditingController();
  }

  @override
  void dispose() {
    _nombreController.dispose();
    super.dispose();
  }

  String? _validarNombre(String? texto) {
    final nombre = texto?.trim() ?? '';
    if (nombre.length < 2) return 'Escribe un nombre (mínimo 2 letras)';
    if (nombre.length > 30) return 'Máximo 30 caracteres';
    if (Categorias.existe(_tipo, nombre)) {
      return 'Ya existe una categoría con ese nombre';
    }
    return null;
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _guardando = true);

    try {
      await _repositorio.insertar(
        nombre: _nombreController.text.trim(),
        tipo: _tipo,
        iconoIndice: _iconoIndice,
      );
      await _repositorio.cargarEnCatalogo(); // Actualiza el catálogo en memoria.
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
    return Scaffold(
      appBar: AppBar(title: const Text('Nueva categoría')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            // --- Vista previa ---
            Center(
              child: CircleAvatar(
                radius: 36,
                backgroundColor: TemaApp.verde.withValues(alpha: 0.12),
                child: Icon(
                  IconosCategoria.porIndice(_iconoIndice),
                  size: 36,
                  color: TemaApp.verde,
                ),
              ),
            ),
            const SizedBox(height: 24),

            // --- Nombre ---
            TextFormField(
              controller: _nombreController,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 30,
              decoration: const InputDecoration(labelText: 'Nombre'),
              validator: _validarNombre,
            ),
            const SizedBox(height: 8),

            // --- Tipo (S11: RadioGroup) ---
            _etiqueta('Tipo'),
            RadioGroup<String>(
              groupValue: _tipo,
              onChanged: (valor) {
                if (valor != null) setState(() => _tipo = valor);
              },
              child: const Row(
                children: [
                  Expanded(
                    child: RadioListTile<String>(
                      value: Movimiento.tipoEgreso,
                      title: Text('Egreso'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  Expanded(
                    child: RadioListTile<String>(
                      value: Movimiento.tipoIngreso,
                      title: Text('Ingreso'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // --- Ícono (cuadrícula de 6 columnas) ---
            _etiqueta('Ícono'),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: IconosCategoria.disponibles.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 6,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemBuilder: (context, indice) {
                final seleccionado = indice == _iconoIndice;
                return GestureDetector(
                  onTap: () => setState(() => _iconoIndice = indice),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    decoration: BoxDecoration(
                      color: seleccionado
                          ? TemaApp.verde.withValues(alpha: 0.15)
                          : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: seleccionado ? TemaApp.verde : TemaApp.borde,
                        width: seleccionado ? 2 : 1,
                      ),
                    ),
                    child: Icon(
                      IconosCategoria.disponibles[indice],
                      size: 20,
                      color: seleccionado ? TemaApp.verde : TemaApp.textoPrincipal,
                    ),
                  ),
                );
              },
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