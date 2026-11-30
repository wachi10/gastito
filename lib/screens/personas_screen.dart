import 'package:flutter/material.dart';

import '../data/api_cliente.dart';
import '../data/persona_api.dart';
import '../models/persona.dart';
import '../rutas.dart';
import '../tema.dart';
import '../utils/formato.dart';
import '../widgets/etiqueta_saldo.dart';

/// Lista de personas con su saldo. Los datos vienen de MySQL a través de la API.
class PersonasScreen extends StatefulWidget {
  const PersonasScreen({super.key});

  @override
  State<PersonasScreen> createState() => _PersonasScreenState();
}

class _PersonasScreenState extends State<PersonasScreen> {
  final PersonaApi _api = PersonaApi();

  /// El Future se guarda en el estado, no se crea dentro de build (S18).
  late Future<List<Persona>> _futurePersonas;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    _futurePersonas = _api.listar();
  }

  void _recargar() {
    setState(() {
      _cargar();
    });
  }

  Future<void> _agregar() async {
    final creada = await Navigator.pushNamed(context, Rutas.personaForm);
    if (!mounted) return;
    if (creada != null) _recargar();
  }

  Future<void> _abrir(Persona persona) async {
    // Enviamos la persona al detalle con "arguments" (S17).
    await Navigator.pushNamed(context, Rutas.personaDetalle, arguments: persona);
    if (!mounted) return;
    _recargar(); // Al regresar, el saldo pudo haber cambiado.
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Personas')),
      floatingActionButton: FloatingActionButton(
        onPressed: _agregar,
        tooltip: 'Agregar persona',
        child: const Icon(Icons.person_add_alt_1_outlined),
      ),
      body: FutureBuilder<List<Persona>>(
        future: _futurePersonas,
        builder: (context, snapshot) {
          // 1. Cargando (la petición está viajando al servidor).
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          // 2. Error: sin conexión, servidor apagado, etc.
          if (snapshot.hasError) {
            final mensaje = snapshot.error is ApiException
                ? (snapshot.error as ApiException).mensaje
                : 'Ocurrió un error inesperado.';
            return _VistaError(mensaje: mensaje, onReintentar: _recargar);
          }

          final personas = snapshot.data ?? [];

          // 3. Lista vacía.
          if (personas.isEmpty) {
            return const _VistaVacia();
          }

          // 4. Lista con un resumen arriba.
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              _resumen(personas),
              const SizedBox(height: 16),
              // "..." mete cada tarjeta de la lista dentro de children.
              ...personas.map(_tarjetaPersona),
            ],
          );
        },
      ),
    );
  }

  /// Totales: cuánto te deben en total y cuánto debes en total.
  Widget _resumen(List<Persona> personas) {
    double teDeben = 0;
    double debes = 0;
    for (final persona in personas) {
      if (persona.saldo > 0) {
        teDeben += persona.saldo;
      } else {
        debes += -persona.saldo;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TemaApp.borde),
      ),
      child: Row(
        children: [
          Expanded(child: _dato('Te deben', teDeben, TemaApp.verde)),
          Container(width: 1, height: 36, color: TemaApp.borde),
          Expanded(child: _dato('Debes', debes, TemaApp.rojoSuave)),
        ],
      ),
    );
  }

  Widget _dato(String titulo, double monto, Color color) {
    return Column(
      children: [
        Text(titulo,
            style: const TextStyle(color: TemaApp.textoSecundario, fontSize: 13)),
        const SizedBox(height: 4),
        Text(
          Formato.dinero(monto),
          style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  Widget _tarjetaPersona(Persona persona) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: CircleAvatar(
            backgroundColor: TemaApp.verde.withValues(alpha: 0.12),
            child: Text(
              persona.nombre[0].toUpperCase(),
              style: const TextStyle(color: TemaApp.verde, fontWeight: FontWeight.w700),
            ),
          ),
          title: Text(
            persona.nombre,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            persona.deudasPendientes == 0
                ? 'Sin pendientes'
                : '${persona.deudasPendientes} pendiente(s)',
            style: const TextStyle(color: TemaApp.textoSecundario),
          ),
          trailing: EtiquetaSaldo(saldo: persona.saldo),
          onTap: () => _abrir(persona),
        ),
      ),
    );
  }
}

class _VistaVacia extends StatelessWidget {
  const _VistaVacia();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.people_outline, size: 64, color: TemaApp.textoSecundario),
            SizedBox(height: 12),
            Text('Aún no agregas personas', style: TextStyle(fontSize: 16)),
            SizedBox(height: 4),
            Text(
              'Toca el botón para agregar a alguien con quien tengas cuentas pendientes',
              textAlign: TextAlign.center,
              style: TextStyle(color: TemaApp.textoSecundario),
            ),
          ],
        ),
      ),
    );
  }
}

class _VistaError extends StatelessWidget {
  final String mensaje;
  final VoidCallback onReintentar;

  const _VistaError({required this.mensaje, required this.onReintentar});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 56, color: TemaApp.rojoSuave),
            const SizedBox(height: 12),
            Text(mensaje, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            TextButton(onPressed: onReintentar, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}