import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/movimiento.dart';

/// Error "amigable" al exportar.
class ExportarException implements Exception {
  final String mensaje;

  ExportarException(this.mensaje);

  @override
  String toString() => mensaje;
}

/// Exporta los movimientos a un ARCHIVO PLANO en formato CSV.
///
/// CSV = "valores separados por comas": un archivo de texto donde cada
/// renglón es un movimiento y cada columna se separa con una coma.
/// Excel lo abre como una tabla.
class ExportarService {
  static const List<String> _encabezados = [
    'Fecha',
    'Hora',
    'Tipo',
    'Categoría',
    'Descripción',
    'Monto',
    'Latitud',
    'Longitud',
    'Ticket',
  ];

  /// Arma el texto del CSV.
  String generarCsv(List<Movimiento> movimientos) {
    final csv = StringBuffer();

    // BOM: tres bytes invisibles al inicio que le dicen a Excel que el
    // archivo está en UTF-8. Sin esto, "Categoría" se vería como "CategorÃ­a".
    csv.write('\uFEFF');

    csv.write('${_encabezados.map(_celda).join(',')}\r\n');

    String dos(int n) => n.toString().padLeft(2, '0');
    for (final movimiento in movimientos) {
      final f = movimiento.fecha;
      final fila = [
        '${f.year}-${dos(f.month)}-${dos(f.day)}',
        '${dos(f.hour)}:${dos(f.minute)}',
        movimiento.esIngreso ? 'Ingreso' : 'Egreso',
        movimiento.categoria,
        movimiento.descripcion,
        // Egresos en negativo: así SUMA() de esta columna da el balance.
        (movimiento.esIngreso ? movimiento.monto : -movimiento.monto).toStringAsFixed(2),
        movimiento.latitud?.toStringAsFixed(6) ?? '',
        movimiento.longitud?.toStringAsFixed(6) ?? '',
        movimiento.tieneImagen ? 'Sí' : 'No',
      ];
      csv.write('${fila.map(_celda).join(',')}\r\n');
    }

    return csv.toString();
  }

  /// Si el texto trae comas, comillas o saltos de línea, se encierra entre
  /// comillas (y las comillas internas se duplican). Así una descripción como
  /// "Tacos, refresco" no se parte en dos columnas.
  String _celda(String valor) {
    if (valor.contains(',') || valor.contains('"') || valor.contains('\n')) {
      return '"${valor.replaceAll('"', '""')}"';
    }
    return valor;
  }

  /// Guarda el CSV en la carpeta privada de la app: documentos/exportaciones/
  Future<File> guardarCsv(List<Movimiento> movimientos) async {
    try {
      final documentos = await getApplicationDocumentsDirectory();
      final carpeta = Directory(p.join(documentos.path, 'exportaciones'));
      if (!await carpeta.exists()) {
        await carpeta.create(recursive: true);
      }

      final hoy = DateTime.now();
      final nombre = 'gastito_movimientos_${hoy.year}-'
          '${hoy.month.toString().padLeft(2, '0')}-'
          '${hoy.day.toString().padLeft(2, '0')}.csv';

      final archivo = File(p.join(carpeta.path, nombre));
      await archivo.writeAsString(generarCsv(movimientos)); // UTF-8 por defecto.
      debugPrint('[Exportar] CSV guardado en ${archivo.path}');
      return archivo;
    } on FileSystemException catch (e) {
      debugPrint('[Exportar] Error al guardar: $e');
      throw ExportarException('No se pudo crear el archivo.');
    }
  }

  /// Abre el menú "Compartir" de Android con el archivo.
  Future<void> compartir(File archivo) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(archivo.path, mimeType: 'text/csv')],
          subject: 'Mis movimientos de Gastito',
          text: 'Movimientos exportados desde Gastito',
        ),
      );
    } catch (e) {
      debugPrint('[Exportar] Error al compartir: $e');
      throw ExportarException('No se pudo compartir el archivo.');
    }
  }
}