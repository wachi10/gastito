import 'package:flutter/material.dart';

import '../data/categoria_repository.dart';
import '../data/movimiento_repository.dart';
import '../models/categorias.dart';
import '../rutas.dart';
import '../tema.dart';

/// Categorías en cuadrícula (GridView): las predeterminadas y las del usuario.
class CategoriasScreen extends StatefulWidget {
  const CategoriasScreen({super.key});

  @override
  State<CategoriasScreen> createState() => _CategoriasScreenState();
}

class _CategoriasScreenState extends State<CategoriasScreen> {
  final CategoriaRepository _repositorio = CategoriaRepository();
  late Future<void> _futureCarga;

  @override
  void initState() {
    super.initState();
    _futureCarga = _repositorio.cargarEnCatalogo();
  }

  void _mostrarMensaje(String texto) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _agregar() async {
    final guardo = await Navigator.pushNamed(context, Rutas.categoriaForm);
    if (!mounted) return;
    if (guardo == true) setState(() {}); // El catálogo ya se actualizó.
  }

  Future<void> _tocarCategoria(Categoria categoria) async {
    if (!categoria.esPersonalizada) {
      _mostrarMensaje('Las categorías predeterminadas no se pueden eliminar.');
      return;
    }

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        title: Text('¿Eliminar "${categoria.nombre}"?'),
        content: const Text('Solo se puede eliminar si ningún movimiento la usa.'),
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
    if (confirmado != true) return;

    try {
      // Regla de negocio: no se borra si hay movimientos que la usan.
      final usos = await _repositorio.contarMovimientos(
        nombre: categoria.nombre,
        tipo: categoria.tipo,
      );
      if (usos > 0) {
        _mostrarMensaje('No se puede eliminar: $usos movimiento(s) la usan.');
        return;
      }
      await _repositorio.eliminar(categoria.id!);
      await _repositorio.cargarEnCatalogo();
      if (!mounted) return;
      setState(() {});
      _mostrarMensaje('Categoría eliminada.');
    } on DatosException catch (e) {
      if (mounted) _mostrarMensaje(e.mensaje);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Categorías')),
      floatingActionButton: FloatingActionButton(
        onPressed: _agregar,
        tooltip: 'Nueva categoría',
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<void>(
        future: _futureCarga,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text(snapshot.error.toString()));
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              _seccion('Egresos', Categorias.egresos),
              const SizedBox(height: 24),
              _seccion('Ingresos', Categorias.ingresos),
              const SizedBox(height: 16),
              const Text(
                'Toca una categoría personalizada para eliminarla.',
                textAlign: TextAlign.center,
                style: TextStyle(color: TemaApp.textoSecundario, fontSize: 12),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _seccion(String titulo, List<Categoria> categorias) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            titulo,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: TemaApp.textoSecundario,
            ),
          ),
        ),
        // GridView: cuadrícula de 3 columnas.
        // shrinkWrap + NeverScrollableScrollPhysics: la cuadrícula ocupa solo
        // lo que necesita y el scroll lo hace la lista de afuera.
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: categorias.map(_celda).toList(),
        ),
      ],
    );
  }

  Widget _celda(Categoria categoria) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: categoria.esPersonalizada ? TemaApp.verde : TemaApp.borde,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _tocarCategoria(categoria),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: TemaApp.borde.withValues(alpha: 0.6),
                child: Icon(categoria.icono, color: TemaApp.textoPrincipal),
              ),
              const SizedBox(height: 8),
              Text(
                categoria.nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
              if (categoria.esPersonalizada)
                const Text(
                  'Personalizada',
                  style: TextStyle(fontSize: 10, color: TemaApp.verde),
                ),
            ],
          ),
        ),
      ),
    );
  }
}