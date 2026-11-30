import 'package:flutter/material.dart';

import '../tema.dart';
import '../utils/formato.dart';

/// Muestra un saldo con palabras y color:
///   verde  "Te debe $120.00"   |   rojo "Le debes $50.00"   |   gris "Están a mano"
///
/// Se usa en la lista de personas y en el detalle (reutilización, SOLID).
class EtiquetaSaldo extends StatelessWidget {
  final double saldo;
  final bool grande; // true = versión grande para el detalle.

  const EtiquetaSaldo({super.key, required this.saldo, this.grande = false});

  static Color colorDe(double saldo) {
    if (saldo > 0) return TemaApp.verde;
    if (saldo < 0) return TemaApp.rojoSuave;
    return TemaApp.textoSecundario;
  }

  static String textoDe(double saldo) {
    if (saldo > 0) return 'Te debe';
    if (saldo < 0) return 'Le debes';
    return 'Están a mano';
  }

  @override
  Widget build(BuildContext context) {
    final color = colorDe(saldo);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
      grande ? CrossAxisAlignment.center : CrossAxisAlignment.end,
      children: [
        Text(
          textoDe(saldo),
          style: TextStyle(color: color, fontSize: grande ? 15 : 12),
        ),
        if (saldo != 0)
          Text(
            Formato.dinero(saldo.abs()), // abs(): sin signo, la palabra ya lo dice.
            style: TextStyle(
              color: color,
              fontSize: grande ? 36 : 15,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
  }
}