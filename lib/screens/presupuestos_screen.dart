import 'dart:math';

import 'package:flutter/material.dart';

import '../data/movimiento_repository.dart';
import '../data/presupuesto_repository.dart';
import '../models/categorias.dart';
import '../models/movimiento.dart';
import '../models/presupuesto.dart';
import '../rutas.dart';
import '../tema.dart';
import '../utils/formato.dart';
import '../widgets/selector_mes.dart';
import 'presupuesto_form_screen.dart';

/// Presupuestos del mes con su barra de avance.
class PresupuestosScreen extends StatefulWidget {
  const PresupuestosScreen({super.key});

  @override
  State<PresupuestosScreen> createState() => _PresupuestosScreenState();
}

class _PresupuestosScreenState extends State<PresupuestosScreen> {
  final PresupuestoRepository _repositorio = PresupuestoRepository();

  late DateTime _mes;
  late Future<List<AvancePresupuesto>> _futureAvances;

  @override
  void initState() {
    super.initState();
    final hoy = DateTime.now();
    _mes = DateTime(hoy.year, hoy.month, 1);
    _cargar();
  }

  void _cargar() {
    _futureAvances = _repositorio.avancesDelMes(_mes);
  }

  void _cambiarMes(int meses) {
    setState(() {
      _mes = DateTime(_mes.year, _mes.month + meses, 1);
      _cargar();
    });
  }

  Future<void> _abrirFormulario(
      List<AvancePresupuesto> actuales, [
        Presupuesto? presupuesto,
      ]) async {
    final guardo = await Navigator.pushNamed(
      context,
      Rutas.presupuestoForm,
      arguments: ArgumentosPresupuesto(
        mes: _mes,
        presupuesto: presupuesto,
        categoriasUsadas: actuales.map((a) => a.presupuesto.categoria).toList(),
      ),
    );
    if (!mounted) return;
    if (guardo == true) {
      setState(() {
        _cargar();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Presupuestos')),
      body: FutureBuilder<List<AvancePresupuesto>>(
        future: _futureAvances,
        builder: (context, snapshot) {
          final cargando = snapshot.connectionState != ConnectionState.done;
          final avances = snapshot.data ?? [];

          return Scaffold(
            floatingActionButton: cargando
                ? null
                : FloatingActionButton(
              onPressed: () => _abrirFormulario(avances),
              tooltip: 'Nuevo presupuesto',
              child: const Icon(Icons.add),
            ),
            body: Column(
              children: [
                SelectorMes(mes: _mes, onCambiar: _cambiarMes),
                Expanded(child: _contenido(snapshot, cargando, avances)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _contenido(
      AsyncSnapshot<List<AvancePresupuesto>> snapshot,
      bool cargando,
      List<AvancePresupuesto> avances,
      ) {
    if (cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      final mensaje = snapshot.error is DatosException
          ? (snapshot.error as DatosException).mensaje
          : 'Ocurrió un error inesperado.';
      return Center(child: Text(mensaje));
    }
    if (avances.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.savings_outlined, size: 64, color: TemaApp.textoSecundario),
              SizedBox(height: 12),
              Text('No hay presupuestos este mes', style: TextStyle(fontSize: 16)),
              SizedBox(height: 4),
              Text(
                'Toca + para ponerle un límite a una categoría',
                textAlign: TextAlign.center,
                style: TextStyle(color: TemaApp.textoSecundario),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        _resumen(avances),
        const SizedBox(height: 16),
        ...avances.map((avance) => _tarjeta(avance, avances)),
      ],
    );
  }

  /// Total presupuestado y total gastado en esas categorías.
  Widget _resumen(List<AvancePresupuesto> avances) {
    double totalLimite = 0;
    double totalGastado = 0;
    for (final avance in avances) {
      totalLimite += avance.presupuesto.limite;
      totalGastado += avance.gastado;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TemaApp.borde),
      ),
      child: Column(
        children: [
          const Text('Gastado de lo presupuestado',
              style: TextStyle(color: TemaApp.textoSecundario)),
          const SizedBox(height: 4),
          Text(
            '${Formato.dinero(totalGastado)} de ${Formato.dinero(totalLimite)}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  /// Verde < 80 %, naranja entre 80 % y 100 %, rojo si te pasaste.
  Color _colorDe(AvancePresupuesto avance) {
    if (avance.excedido) return TemaApp.rojoSuave;
    if (avance.cercaDelLimite) return Colors.orange.shade700;
    return TemaApp.verde;
  }

  Widget _tarjeta(AvancePresupuesto avance, List<AvancePresupuesto> todos) {
    final presupuesto = avance.presupuesto;
    final color = _colorDe(avance);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _abrirFormulario(todos, presupuesto),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: TemaApp.borde.withValues(alpha: 0.6),
                      child: Icon(
                        Categorias.iconoDe(Movimiento.tipoEgreso, presupuesto.categoria),
                        color: TemaApp.textoPrincipal,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            presupuesto.categoria,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${Formato.dinero(avance.gastado)} de '
                                '${Formato.dinero(presupuesto.limite)}',
                            style: const TextStyle(color: TemaApp.textoSecundario),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${avance.porcentaje}%',
                      style: TextStyle(color: color, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    // min(): la barra no pasa de llena aunque te hayas excedido.
                    value: min(avance.proporcion, 1.0),
                    minHeight: 8,
                    backgroundColor: TemaApp.borde,
                    color: color,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  avance.excedido
                      ? 'Te pasaste por ${Formato.dinero(-avance.restante)}'
                      : 'Te quedan ${Formato.dinero(avance.restante)}',
                  style: TextStyle(
                    color: avance.excedido ? TemaApp.rojoSuave : TemaApp.textoSecundario,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}