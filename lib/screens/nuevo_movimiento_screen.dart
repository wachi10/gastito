import 'package:flutter/material.dart';

import '../data/movimiento_repository.dart';
import '../data/presupuesto_repository.dart';
import '../models/categorias.dart';
import '../models/movimiento.dart';
import '../services/dictado_parser.dart';
import '../services/image_service.dart';
import '../services/location_service.dart';
import '../services/voice_service.dart';
import '../tema.dart';
import '../utils/formato.dart';
import '../widgets/boton_dictado.dart';
import '../widgets/selector_ticket.dart';

/// Formulario para registrar o EDITAR un ingreso o un egreso.
///
/// NUEVO (paso 15): si recibe un Movimiento como argumento, edita;
/// si no recibe nada, crea uno nuevo.
class NuevoMovimientoScreen extends StatefulWidget {
  const NuevoMovimientoScreen({super.key});

  @override
  State<NuevoMovimientoScreen> createState() => _NuevoMovimientoScreenState();
}

class _NuevoMovimientoScreenState extends State<NuevoMovimientoScreen> {
  /// Llave para validar todos los campos del Form a la vez (S10).
  final _formKey = GlobalKey<FormState>();

  final MovimientoRepository _repositorio = MovimientoRepository();
  final ImageService _imageService = ImageService();
  final VoiceService _voiceService = VoiceService();
  final LocationService _locationService = LocationService();

  // Controladores y FocusNode: se crean en initState y se liberan en dispose
  // para evitar fugas de memoria (la "Regla de Oro" de S10).
  late final TextEditingController _montoController;
  late final TextEditingController _descripcionController;
  late final FocusNode _descripcionFocus;

  // NUEVO (paso 15): edición.
  Movimiento? _movimientoEditado; // null = movimiento nuevo.
  bool _argumentosLeidos = false;

  String _tipo = Movimiento.tipoEgreso; // Por defecto, la mayoría son gastos.
  late String _categoria;
  DateTime _fecha = DateTime.now(); // NUEVO (paso 15): fecha elegible.
  bool _guardando = false; // Evita guardar dos veces si tocan rápido el botón.

  // Foto del ticket
  String? _rutaImagen; // Ruta permanente de la foto, o null si no hay.
  String? _rutaImagenOriginal; // NUEVO (paso 15): la foto que ya tenía al editar.
  bool _procesandoImagen = false; // Muestra el indicador mientras se copia.
  bool _guardado = false; // Para saber si al salir hay que borrar la foto.

  // Dictado
  bool _escuchando = false;
  String _textoDictado = '';

  // Ubicación
  bool _guardarUbicacion = false; // Movimiento nuevo: tomar la ubicación actual.
  bool _conservarUbicacion = true; // NUEVO (paso 15): al editar, conservarla o quitarla.
  bool _obteniendoUbicacion = false; // Para el texto del botón Guardar.

  bool get _editando => _movimientoEditado != null;

  @override
  void initState() {
    super.initState();
    _montoController = TextEditingController();
    _descripcionController = TextEditingController();
    _descripcionFocus = FocusNode();
    _categoria = Categorias.egresos.first.nombre; // "Comida"
  }

  /// NUEVO (paso 15): si llegó un movimiento, llenamos el formulario con él.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argumentosLeidos) return;
    _argumentosLeidos = true;

    final argumento = ModalRoute.of(context)?.settings.arguments;
    if (argumento is Movimiento) {
      _movimientoEditado = argumento;
      _tipo = argumento.tipo;
      _categoria = argumento.categoria;
      _fecha = argumento.fecha;
      _descripcionController.text = argumento.descripcion;
      _montoController.text = argumento.monto == argumento.monto.roundToDouble()
          ? argumento.monto.toStringAsFixed(0)
          : argumento.monto.toStringAsFixed(2);
      _rutaImagen = argumento.rutaImagen;
      _rutaImagenOriginal = argumento.rutaImagen;
    }
  }

  @override
  void dispose() {
    // Si salió sin guardar y había una foto NUEVA, la borramos para no dejar
    // archivos huérfanos (S24). La foto original del movimiento no se toca.
    if (!_guardado && _rutaImagen != null && _rutaImagen != _rutaImagenOriginal) {
      _imageService.eliminarImagen(_rutaImagen);
    }

    _voiceService.cancelar(); // Apagar el micrófono al salir.

    _montoController.dispose();
    _descripcionController.dispose();
    _descripcionFocus.dispose();
    super.dispose();
  }

  // ---------------- Lógica ----------------

  /// Al cambiar entre Ingreso y Egreso, la lista de categorías es otra,
  /// así que elegimos la primera de la nueva lista.
  void _cambiarTipo(String? nuevoTipo) {
    if (nuevoTipo == null) return;
    setState(() {
      _tipo = nuevoTipo;
      _categoria = Categorias.porTipo(nuevoTipo).first.nombre;
    });
  }

  /// Convierte el texto del campo en número. Acepta "1,250.50" quitando comas.
  double? _leerMonto(String texto) {
    return double.tryParse(texto.trim().replaceAll(',', ''));
  }

  /// Regla de validación del monto. Devuelve el mensaje de error, o null si está bien.
  String? _validarMonto(String? texto) {
    if (texto == null || texto.trim().isEmpty) {
      return 'Escribe el monto';
    }
    final monto = _leerMonto(texto);
    if (monto == null) {
      return 'Escribe un número válido (ej. 35.50)';
    }
    if (monto <= 0) {
      return 'El monto debe ser mayor a 0';
    }
    return null;
  }

  // ----- NUEVO (paso 15): Fecha -----

  /// Selector de fecha. Regla: no se permiten fechas futuras.
  Future<void> _elegirFecha() async {
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(), // No se puede elegir un día después de hoy.
      helpText: 'Fecha del movimiento',
    );
    if (elegida == null) return; // Canceló.

    setState(() {
      // Cambiamos el día pero conservamos la hora que ya tenía.
      _fecha = DateTime(
        elegida.year,
        elegida.month,
        elegida.day,
        _fecha.hour,
        _fecha.minute,
        _fecha.second,
      );
    });
  }

  // ----- Foto del ticket -----

  Future<void> _seleccionarImagen({required bool desdeCamara}) async {
    setState(() => _procesandoImagen = true);

    try {
      final ruta = desdeCamara
          ? await _imageService.tomarFoto()
          : await _imageService.elegirDeGaleria();

      // Si la pantalla se cerró mientras tanto, borramos la foto y salimos.
      if (!mounted) {
        _imageService.eliminarImagen(ruta);
        return;
      }

      // ruta es null si el usuario canceló: simplemente no cambia nada.
      if (ruta != null) {
        setState(() => _rutaImagen = ruta);
      }
    } on ImagenException catch (e) {
      // Permiso negado u otro error: avisamos sin cerrar la app.
      if (mounted) _mostrarMensaje(e.mensaje);
    } finally {
      // "finally" se ejecuta siempre: haya salido bien, mal o cancelado.
      if (mounted) setState(() => _procesandoImagen = false);
    }
  }

  void _quitarImagen() {
    final rutaAnterior = _rutaImagen;
    setState(() => _rutaImagen = null);
    // NUEVO (paso 15): la foto ORIGINAL no se borra todavía; se borra solo si
    // el usuario guarda los cambios. Una foto nueva sí se borra de inmediato.
    if (rutaAnterior != _rutaImagenOriginal) {
      _imageService.eliminarImagen(rutaAnterior);
    }
  }

  // ----- Dictado -----

  Future<void> _alternarDictado() async {
    // Si ya está escuchando, el toque significa "terminé de hablar".
    if (_escuchando) {
      await _voiceService.detener();
      // No esperamos el aviso del teléfono (a veces no llega):
      // apagamos el estado nosotros mismos.
      if (mounted) setState(() => _escuchando = false);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _escuchando = true;
      _textoDictado = '';
    });

    try {
      await _voiceService.escuchar(
        onResultado: (texto, esFinal) {
          if (!mounted) return;
          setState(() {
            _textoDictado = texto;
            // Si es el resultado final, el dictado terminó:
            // apagamos el estado aunque el teléfono no avise.
            if (esFinal) _escuchando = false;
          });
          if (esFinal) _aplicarDictado(texto);
        },
        onTerminado: () {
          if (mounted) setState(() => _escuchando = false);
        },
        onError: (mensaje) {
          if (!mounted) return;
          setState(() => _escuchando = false);
          _mostrarMensaje(mensaje);
        },
      );
    } on VozException catch (e) {
      // Sin permiso o sin reconocedor de voz: avisamos sin cerrar la app.
      if (!mounted) return;
      setState(() => _escuchando = false);
      _mostrarMensaje(e.mensaje);
    }
  }

  /// Llena el formulario con lo que se entendió del dictado.
  void _aplicarDictado(String frase) {
    if (frase.trim().isEmpty) return;

    final resultado = DictadoParser.analizar(frase);

    setState(() {
      _tipo = resultado.tipo;
      _categoria = resultado.categoria;
      _descripcionController.text = resultado.descripcion;

      final monto = resultado.monto;
      if (monto != null) {
        // 35.0 → "35"   |   35.5 → "35.50"
        _montoController.text = monto == monto.roundToDouble()
            ? monto.toStringAsFixed(0)
            : monto.toStringAsFixed(2);
      }
    });

    _mostrarMensaje(resultado.monto == null
        ? 'No escuché el monto. Escríbelo a mano.'
        : 'Listo. Revisa los datos antes de guardar.');
  }

  // ----- Ubicación -----

  /// Al marcar la casilla, revisamos GPS y permiso EN ESE MOMENTO,
  /// para que el usuario sepa de inmediato si se podrá guardar el lugar.
  Future<void> _cambiarGuardarUbicacion(bool? marcada) async {
    if (marcada != true) {
      setState(() => _guardarUbicacion = false);
      return;
    }

    setState(() => _guardarUbicacion = true);

    try {
      await _locationService.verificarPermiso();
    } on UbicacionException catch (e) {
      // Si no se puede, desmarcamos la casilla y explicamos por qué.
      if (!mounted) return;
      setState(() => _guardarUbicacion = false);
      _mostrarErrorUbicacion(e);
    }
  }

  /// Muestra el error de ubicación con un botón para ir a Ajustes si aplica.
  void _mostrarErrorUbicacion(UbicacionException e, {String extra = ''}) {
    SnackBarAction? accion;
    if (e.gpsApagado) {
      accion = SnackBarAction(
        label: 'Encender',
        onPressed: _locationService.abrirAjustesUbicacion,
      );
    } else if (e.permisoBloqueado) {
      accion = SnackBarAction(
        label: 'Ajustes',
        onPressed: _locationService.abrirAjustesApp,
      );
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${e.mensaje}$extra'), action: accion),
    );
  }

  void _mostrarMensaje(String texto) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto)),
    );
  }

  // ----- Aviso de presupuesto (paso 14) -----

  /// Avisa si con este gasto te acercas o rebasas el presupuesto
  /// de su categoría.
  Future<void> _avisarPresupuesto(Movimiento movimiento) async {
    try {
      final avance = await PresupuestoRepository().avanceDe(
        categoria: movimiento.categoria,
        fecha: movimiento.fecha,
      );
      if (avance == null || !mounted) return; // Esa categoría no tiene presupuesto.

      if (avance.excedido) {
        _mostrarMensaje(
          'Te pasaste del presupuesto de ${movimiento.categoria}: llevas '
              '${Formato.dinero(avance.gastado)} de ${Formato.dinero(avance.presupuesto.limite)}.',
        );
      } else if (avance.cercaDelLimite) {
        _mostrarMensaje(
          'Cuidado: ya usaste el ${avance.porcentaje}% de tu presupuesto de '
              '${movimiento.categoria}.',
        );
      }
    } catch (error) {
      // El aviso es un extra: si falla, no debe impedir guardar.
      debugPrint('[NuevoMovimiento] No se pudo revisar el presupuesto: $error');
    }
  }

  // ----- Guardar -----

  Future<void> _guardar() async {
    // 1. Validar todos los campos. Si alguno falla, se marca en rojo y no seguimos.
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus(); // Oculta el teclado.
    setState(() => _guardando = true);

    // 2. Ubicación.
    double? latitud;
    double? longitud;

    if (_editando) {
      // NUEVO (paso 15): al editar, solo se conserva o se quita la que ya tenía.
      if (_conservarUbicacion) {
        latitud = _movimientoEditado!.latitud;
        longitud = _movimientoEditado!.longitud;
      }
    } else if (_guardarUbicacion) {
      // Movimiento nuevo: se toma la ubicación actual.
      // Si falla, seguimos y guardamos sin ubicación.
      setState(() => _obteniendoUbicacion = true);
      try {
        final coordenadas = await _locationService.obtenerUbicacion();
        latitud = coordenadas.latitud;
        longitud = coordenadas.longitud;
        debugPrint('Ubicación obtenida: $latitud, $longitud');
      } on UbicacionException catch (e) {
        if (mounted) {
          _mostrarErrorUbicacion(e, extra: ' Se guardó sin ubicación.');
        }
      } finally {
        if (mounted) setState(() => _obteniendoUbicacion = false);
      }
      if (!mounted) return;
    }

    // 3. Armar el objeto con los datos del formulario.
    final movimiento = Movimiento(
      id: _movimientoEditado?.id, // NUEVO (paso 15): con id = edición.
      tipo: _tipo,
      monto: _leerMonto(_montoController.text)!,
      categoria: _categoria,
      descripcion: _descripcionController.text.trim(),
      fecha: _fecha, // NUEVO (paso 15): la fecha elegida.
      rutaImagen: _rutaImagen,
      latitud: latitud,
      longitud: longitud,
    );

    // 4. Guardar con manejo de errores.
    try {
      if (_editando) {
        await _repositorio.actualizar(movimiento); // NUEVO (paso 15)
      } else {
        await _repositorio.insertar(movimiento);
      }
      _guardado = true; // La foto ya pertenece a un movimiento.

      // NUEVO (paso 15): si se cambió o quitó la foto original, ahora sí se borra.
      if (_rutaImagenOriginal != null && _rutaImagenOriginal != _rutaImagen) {
        _imageService.eliminarImagen(_rutaImagenOriginal);
      }

      // Aviso de presupuesto (solo para gastos).
      if (movimiento.tipo == Movimiento.tipoEgreso) {
        await _avisarPresupuesto(movimiento);
      }

      if (!mounted) return;
      // Nuevo: regresamos true. Edición: regresamos el movimiento actualizado
      // para que el detalle se muestre con los datos nuevos.
      Navigator.pop(context, _editando ? movimiento : true);
    } on DatosException catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      _mostrarMensaje(e.mensaje);
    }
  }

  // ---------------- Interfaz ----------------

  @override
  Widget build(BuildContext context) {
    final categorias = Categorias.porTipo(_tipo);
    final ocupado = _guardando || _procesandoImagen || _escuchando;

    return Scaffold(
      appBar: AppBar(
        title: Text(_editando ? 'Editar movimiento' : 'Nuevo movimiento'),
      ),
      body: Form(
        key: _formKey,
        // ListView permite hacer scroll cuando el teclado tapa los campos (S14).
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            // --- Dictado (va primero: es la forma más rápida) ---
            BotonDictado(
              escuchando: _escuchando,
              textoReconocido: _textoDictado,
              onPressed: _alternarDictado,
            ),
            const SizedBox(height: 16),

            // --- Tipo: Ingreso o Egreso (S11: exclusión mutua con RadioGroup) ---
            _etiqueta('Tipo'),
            RadioGroup<String>(
              groupValue: _tipo,
              onChanged: _cambiarTipo,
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

            // --- Monto ---
            _etiqueta('Monto'),
            TextFormField(
              controller: _montoController,
              keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next, // Botón "Siguiente".
              decoration: const InputDecoration(
                prefixText: '\$ ',
                hintText: '0.00',
              ),
              validator: _validarMonto,
              // Al presionar "Siguiente", el cursor salta a Descripción (S10: FocusNode).
              onFieldSubmitted: (_) => _descripcionFocus.requestFocus(),
            ),
            const SizedBox(height: 16),

            // --- Categoría (S11: DropdownButton) ---
            _etiqueta('Categoría'),
            DropdownButtonFormField<String>(
              // La key cambia cuando cambia el tipo o la categoría (por ejemplo,
              // al dictar). Así Flutter reconstruye el campo con el valor correcto.
              key: ValueKey('$_tipo|$_categoria'),
              initialValue: _categoria,
              items: categorias.map((categoria) {
                return DropdownMenuItem<String>(
                  value: categoria.nombre,
                  child: Row(
                    children: [
                      Icon(categoria.icono, size: 20),
                      const SizedBox(width: 12),
                      Text(categoria.nombre),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (valor) {
                if (valor != null) {
                  setState(() => _categoria = valor);
                }
              },
            ),
            const SizedBox(height: 16),

            // --- NUEVO (paso 15): Fecha (selector de fecha) ---
            _etiqueta('Fecha'),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: TemaApp.borde),
              ),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: Text(Formato.fechaCompleta(_fecha)),
                trailing: const Text('Cambiar', style: TextStyle(color: TemaApp.verde)),
                onTap: ocupado ? null : _elegirFecha,
              ),
            ),
            const SizedBox(height: 16),

            // --- Descripción (opcional) ---
            _etiqueta('Descripción'),
            TextFormField(
              controller: _descripcionController,
              focusNode: _descripcionFocus,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 2,
              maxLength: 100,
              decoration: const InputDecoration(
                hintText: 'Ej. Uber a la escuela',
              ),
            ),
            const SizedBox(height: 8),

            // --- Ticket ---
            _etiqueta('Ticket'),
            SelectorTicket(
              rutaImagen: _rutaImagen,
              cargando: _procesandoImagen,
              onCamara: () => _seleccionarImagen(desdeCamara: true),
              onGaleria: () => _seleccionarImagen(desdeCamara: false),
              onQuitar: _quitarImagen,
            ),
            const SizedBox(height: 16),

            // --- Ubicación ---
            _seccionUbicacion(ocupado),

            const SizedBox(height: 24),

            // --- Guardar ---
            ElevatedButton(
              // null desactiva el botón mientras algo está en proceso.
              onPressed: ocupado ? null : _guardar,
              child: _guardando
                  ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Text(_obteniendoUbicacion
                      ? 'Obteniendo ubicación…'
                      : 'Guardando…'),
                ],
              )
                  : Text(_editando ? 'Guardar cambios' : 'Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  /// Nuevo: casilla para tomar la ubicación actual.
  /// Edición (paso 15): conservar o quitar la ubicación que ya tenía.
  Widget _seccionUbicacion(bool ocupado) {
    final decoracion = BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: TemaApp.borde),
    );

    if (_editando) {
      final teniaUbicacion = _movimientoEditado!.tieneUbicacion;
      if (!teniaUbicacion) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: decoracion,
          child: const Row(
            children: [
              Icon(Icons.location_off_outlined, color: TemaApp.textoSecundario),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Este movimiento no tiene ubicación guardada.',
                  style: TextStyle(color: TemaApp.textoSecundario),
                ),
              ),
            ],
          ),
        );
      }
      return Container(
        decoration: decoracion,
        child: CheckboxListTile(
          value: _conservarUbicacion,
          onChanged: ocupado
              ? null
              : (valor) => setState(() => _conservarUbicacion = valor ?? false),
          secondary: const Icon(Icons.location_on_outlined),
          title: const Text('Conservar ubicación'),
          subtitle: const Text('Desmárcala para quitar la ubicación guardada'),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
    }

    return Container(
      decoration: decoracion,
      child: CheckboxListTile(
        value: _guardarUbicacion,
        onChanged: ocupado ? null : _cambiarGuardarUbicacion,
        secondary: const Icon(Icons.location_on_outlined),
        title: const Text('Guardar ubicación'),
        subtitle: const Text('Registra dónde hiciste este movimiento'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  /// Título pequeño y gris arriba de cada campo.
  Widget _etiqueta(String texto) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: Colors.grey.shade600,
        ),
      ),
    );
  }
}