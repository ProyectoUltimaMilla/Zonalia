import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/modelos/parada.dart';
import '../../estado/cola_confirmaciones.dart';
import '../../estado/ruta_del_dia.dart';
import '../animacion/animacion.dart';
import '../componentes/componentes.dart';
import '../etiqueta_estado.dart';
import '../tema/tema_zonalia.dart';
import '../tour/ayuda_pantalla.dart';
import '../tour/marcas_tour.dart';
import '../tour/tour_guiado.dart';
import 'pantalla_confirmar.dart';
import 'pantalla_repartidor.dart' show heroParada;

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
    final tema = Theme.of(context);
    final colorEstado = PaletaZonalia.deEstado(actual.estado);
    return Scaffold(
      appBar: AppBar(
        title: Text('Parada ${actual.orden}'),
        actions: const [BotonAyuda(pantalla: AyudaPantalla.parada)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(Espacio.l),
        children: [
          Row(
            children: [
              Hero(
                tag: heroParada(actual),
                child: CircleAvatar(
                  radius: 28,
                  backgroundColor: colorEstado,
                  foregroundColor: PaletaZonalia.textoSobre(colorEstado),
                  child: Text(
                    '${actual.orden}',
                    style: tema.textTheme.titleLarge?.copyWith(
                      color: PaletaZonalia.textoSobre(colorEstado),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: Espacio.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      actual.destinatario,
                      style: tema.textTheme.headlineSmall,
                    ),
                    const SizedBox(height: Espacio.xs),
                    EtiquetaEstado(actual.estado),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Espacio.l),
          Aparecer(
            child: MarcaTour(
              MarcasInternas.paradaDatos,
              child: TarjetaZonalia(
                padding: const EdgeInsets.symmetric(
                  horizontal: Espacio.l,
                  vertical: Espacio.xs,
                ),
                child: Column(
                  children: [
                    _Dato(Icons.place_rounded, 'Dirección', actual.direccion),
                    _Dato(
                      Icons.map_rounded,
                      'Colonia',
                      '${actual.colonia}, C.P. ${actual.codigoPostal}',
                    ),
                    if (actual.referencias != null)
                      _Dato(
                        Icons.info_rounded,
                        'Referencias',
                        actual.referencias!,
                      ),
                    if (actual.telefono != null)
                      _Dato(Icons.phone_rounded, 'Teléfono', actual.telefono!),
                    _Dato(Icons.qr_code_2_rounded, 'Guía', actual.guia),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: Espacio.xl),
          if (actual.estado == 'asignado')
            const AvisoError(
              'Toca "Iniciar ruta" en Mis entregas para poder confirmar.',
              icono: Icons.info_rounded,
            ),
          if (actual.sePuedeConfirmar) ...[
            MarcaTour(
              MarcasInternas.paradaEntregado,
              child: Pulso(
                child: FilledButton.icon(
                  key: const Key('boton_entregado'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    backgroundColor: PaletaZonalia.entregado,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _confirmar(context, actual, 'entregado'),
                  icon: const Icon(Icons.check_circle_rounded),
                  label: const Text('Confirmar entrega'),
                ),
              ),
            ),
            const SizedBox(height: Espacio.m),
            MarcaTour(
              MarcasInternas.paradaFallido,
              child: OutlinedButton.icon(
                key: const Key('boton_fallido'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: PaletaZonalia.fallido,
                  side: const BorderSide(color: PaletaZonalia.fallido),
                ),
                onPressed: () => _confirmar(context, actual, 'fallido'),
                icon: const Icon(Icons.cancel_rounded),
                label: const Text('No se pudo entregar'),
              ),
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
      leading: Icon(icono, color: Theme.of(context).colorScheme.primary),
      title: Text(valor),
      subtitle: Text(etiqueta),
    );
  }
}
