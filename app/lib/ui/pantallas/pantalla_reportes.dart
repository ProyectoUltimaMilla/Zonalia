import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_reportes.dart';

/// Reportes (#42): las 4 gráficas del análisis de entregas (#36), que genera la
/// API (#38) como PNG. Cada una carga por su cuenta con su indicador de carga, así
/// una que falle no tapa a las demás.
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
          child: Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              for (final i in indicadores)
                SizedBox(
                  width: ancho,
                  child: _Grafica(
                    indicador: i,
                    imagen: _imagenes[i.clave]!,
                    recargar: () => _recargar(i),
                  ),
                ),
            ],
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
    return Card(
      key: Key('reporte_${indicador.clave}'),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              indicador.titulo,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            AspectRatio(
              aspectRatio: 16 / 10,
              child: FutureBuilder<Uint8List>(
                future: imagen,
                builder: (context, estado) {
                  if (estado.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (estado.hasError) {
                    final error = estado.error;
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            error is ErrorApi
                                ? error.mensaje
                                : 'No se pudo cargar la gráfica.',
                            textAlign: TextAlign.center,
                          ),
                          TextButton(
                            key: Key('reintentar_${indicador.clave}'),
                            onPressed: recargar,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    );
                  }
                  return Image.memory(
                    estado.data!,
                    fit: BoxFit.contain,
                    semanticLabel: indicador.titulo,
                    errorBuilder: (_, _, _) =>
                        const Center(child: Text('La imagen llegó dañada.')),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
