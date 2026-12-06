import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_reportes.dart';
import '../animacion/animacion.dart';
import '../componentes/componentes.dart';
import '../tema/tema_zonalia.dart';
import '../tour/marcas_tour.dart';

/// Qué responde cada gráfica, en una línea (1.2) y su ícono.
const Map<String, (IconData, String)> descripcionReporte = {
  'paquetes-por-dia': (
    Icons.calendar_view_week_rounded,
    'Cuántos paquetes llegaron cada día a cada zona.',
  ),
  'primer-intento': (
    Icons.looks_one_rounded,
    'Qué parte se entregó a la primera, sin volver a pasar.',
  ),
  'minutos-por-entrega': (
    Icons.timer_rounded,
    'Cuánto tarda en promedio cada repartidor entre entregas.',
  ),
  'fallas-por-colonia': (
    Icons.warning_amber_rounded,
    'Las colonias donde más entregas fallan, para revisarlas.',
  ),
};

/// Reportes (#42): las 4 gráficas del análisis de entregas (#36), que genera la
/// API (#38) como PNG. Cada una carga por su cuenta con su indicador de carga, así
/// una que falle no tapa a las demás.
///
/// Versión 1.2: tarjetas con ícono, título y una línea de qué responde cada gráfica;
/// mientras carga se ve un esqueleto que brilla en vez del círculo.
class PantallaReportes extends StatefulWidget {
  const PantallaReportes({super.key});

  @override
  State<PantallaReportes> createState() => _PantallaReportesState();
}

class _PantallaReportesState extends State<PantallaReportes> {
  late final ServicioReportes _servicio = ServicioReportes(
    context.read<ClienteApi>(),
  );
  late Map<String, Future<Uint8List>> _imagenes = _pedirTodas();

  Map<String, Future<Uint8List>> _pedirTodas() => {
    for (final i in indicadores) i.clave: _servicio.imagen(i),
  };

  void _recargar(Indicador indicador) => setState(() {
    _imagenes = {..._imagenes, indicador.clave: _servicio.imagen(indicador)};
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, limites) {
        // En escritorio y web caben dos gráficas por fila.
        final columnas = limites.maxWidth >= 900 ? 2 : 1;
        final ancho = (limites.maxWidth - 16 * (columnas + 1)) / columnas;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: MarcaTour(
            MarcasTour.reportesGraficas,
            child: Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final (n, i) in indicadores.indexed)
                  SizedBox(
                    width: ancho,
                    child: Aparecer(
                      indice: n,
                      child: _Grafica(
                        indicador: i,
                        imagen: _imagenes[i.clave]!,
                        recargar: () => _recargar(i),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Grafica extends StatelessWidget {
  const _Grafica({
    required this.indicador,
    required this.imagen,
    required this.recargar,
  });

  final Indicador indicador;
  final Future<Uint8List> imagen;
  final VoidCallback recargar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (icono, descripcion) =
        descripcionReporte[indicador.clave] ?? (Icons.insert_chart_rounded, '');
    return TarjetaZonalia(
      key: Key('reporte_${indicador.clave}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tema.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(Radios.m),
                ),
                child: Icon(icono, color: tema.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(width: Espacio.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(indicador.titulo, style: tema.textTheme.titleMedium),
                    if (descripcion.isNotEmpty)
                      Text(
                        descripcion,
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Espacio.m),
          AspectRatio(
            aspectRatio: 16 / 10,
            child: FutureBuilder<Uint8List>(
              future: imagen,
              builder: (context, estado) {
                if (estado.connectionState != ConnectionState.done) {
                  return Brillo(
                    key: Key('cargando_${indicador.clave}'),
                    child: const Esqueleto(
                      alto: double.infinity,
                      radio: Radios.m,
                    ),
                  );
                }
                if (estado.hasError) {
                  final error = estado.error;
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 40,
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: Espacio.s),
                        Text(
                          error is ErrorApi
                              ? error.mensaje
                              : 'No se pudo cargar la gráfica.',
                          textAlign: TextAlign.center,
                        ),
                        TextButton.icon(
                          key: Key('reintentar_${indicador.clave}'),
                          onPressed: recargar,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  );
                }
                return ClipRRect(
                  borderRadius: BorderRadius.circular(Radios.m),
                  child: Image.memory(
                    estado.data!,
                    fit: BoxFit.contain,
                    semanticLabel: indicador.titulo,
                    errorBuilder: (_, _, _) =>
                        const Center(child: Text('La imagen llegó dañada.')),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
