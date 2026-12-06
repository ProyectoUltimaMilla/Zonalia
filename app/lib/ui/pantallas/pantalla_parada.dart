import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/modelos/parada.dart';
import '../../estado/cola_confirmaciones.dart';
import '../../estado/ruta_del_dia.dart';
import '../etiqueta_estado.dart';
import 'pantalla_confirmar.dart';

/// Detalle de una parada (#35): a quién se entrega, dónde, y los dos botones.
class PantallaParada extends StatelessWidget {
  const PantallaParada({super.key, required this.parada});

  final Parada parada;

  @override
  Widget build(BuildContext context) {
    // Lee la versión más nueva de la parada (cambia al confirmar).
    final actual = context.select<RutaDelDia, Parada>(
      (ruta) => ruta.paradas.firstWhere(
        (p) => p.zonaId == parada.zonaId && p.paqueteId == parada.paqueteId,
        orElse: () => parada,
      ),
    );
    final texto = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text('Parada ${actual.orden}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(actual.destinatario, style: texto.headlineSmall),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: EtiquetaEstado(actual.estado),
          ),
          const SizedBox(height: 8),
          _Dato(Icons.place_outlined, 'Dirección', actual.direccion),
          _Dato(
            Icons.map_outlined,
            'Colonia',
            '${actual.colonia}, C.P. ${actual.codigoPostal}',
          ),
          if (actual.referencias != null)
            _Dato(Icons.info_outline, 'Referencias', actual.referencias!),
          if (actual.telefono != null)
            _Dato(Icons.phone_outlined, 'Teléfono', actual.telefono!),
          _Dato(Icons.qr_code_2, 'Guía', actual.guia),
          const SizedBox(height: 24),
          if (actual.estado == 'asignado')
            const Text(
              'Toca "Iniciar ruta" en Mis entregas para poder confirmar.',
            ),
          if (actual.sePuedeConfirmar) ...[
            FilledButton.icon(
              key: const Key('boton_entregado'),
              onPressed: () => _confirmar(context, actual, 'entregado'),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Confirmar entrega'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('boton_fallido'),
              onPressed: () => _confirmar(context, actual, 'fallido'),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('No se pudo entregar'),
            ),
          ],
        ],
      ),
    );
  }

  void _confirmar(BuildContext context, Parada actual, String resultado) {
    // La ruta y la cola (#41) pasan a la pantalla nueva, que es otra ruta del Navigator.
    final ruta = context.read<RutaDelDia>();
    final cola = context.read<ColaConfirmaciones>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: ruta),
            ChangeNotifierProvider.value(value: cola),
          ],
          child: PantallaConfirmar(parada: actual, resultado: resultado),
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.icono, this.etiqueta, this.valor);

  final IconData icono;
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icono),
      title: Text(valor),
      subtitle: Text(etiqueta),
    );
  }
}
