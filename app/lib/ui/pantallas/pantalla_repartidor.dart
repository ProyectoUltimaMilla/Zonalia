import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_ruta.dart';
import '../../core/modelos/parada.dart';
import '../../estado/ruta_del_dia.dart';
import '../boton_cerrar_sesion.dart';
import 'pantalla_parada.dart';

/// Mis entregas (#35): la ruta de hoy del repartidor, en el orden de entrega.
class PantallaRepartidor extends StatelessWidget {
  const PantallaRepartidor({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (contexto) =>
          RutaDelDia(ServicioRuta(contexto.read<ClienteApi>()))..cargar(),
      child: const _MisEntregas(),
    );
  }
}

class _MisEntregas extends StatelessWidget {
  const _MisEntregas();

  @override
  Widget build(BuildContext context) {
    final ruta = context.watch<RutaDelDia>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis entregas'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: ruta.cargando ? null : ruta.cargar,
          ),
          const BotonCerrarSesion(),
        ],
      ),
      body: _cuerpo(context, ruta),
      floatingActionButton: ruta.hayPorSalir && !ruta.cargando
          ? FloatingActionButton.extended(
              key: const Key('boton_iniciar_ruta'),
              onPressed: ruta.iniciar,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Iniciar ruta'),
            )
          : null,
    );
  }

  Widget _cuerpo(BuildContext context, RutaDelDia ruta) {
    if (ruta.cargando && ruta.paradas.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (ruta.error != null && ruta.paradas.isEmpty) {
      return _Mensaje(
        icono: Icons.wifi_off,
        texto: ruta.error!,
        accion: FilledButton(
          onPressed: ruta.cargar,
          child: const Text('Reintentar'),
        ),
      );
    }
    if (ruta.paradas.isEmpty) {
      return const _Mensaje(
        icono: Icons.inventory_2_outlined,
        texto: 'Hoy no tienes paquetes asignados.',
      );
    }
    return RefreshIndicator(
      onRefresh: ruta.cargar,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          if (ruta.error != null)
            MaterialBanner(
              content: Text(ruta.error!),
              actions: [
                TextButton(
                  onPressed: ruta.cargar,
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              '${ruta.terminadas} de ${ruta.paradas.length} terminadas',
              key: const Key('resumen_ruta'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final parada in ruta.paradas) _TarjetaParada(parada),
        ],
      ),
    );
  }
}

class _TarjetaParada extends StatelessWidget {
  const _TarjetaParada(this.parada);

  final Parada parada;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return ListTile(
      key: Key('parada_${parada.paqueteId}'),
      leading: CircleAvatar(
        backgroundColor: parada.terminada
            ? esquema.surfaceContainerHighest
            : esquema.primaryContainer,
        child: Text('${parada.orden}'),
      ),
      title: Text(parada.destinatario),
      subtitle: Text('${parada.direccion}\n${parada.colonia}'),
      isThreeLine: true,
      trailing: Chip(label: Text(textoEstado(parada.estado))),
      onTap: () {
        final ruta = context.read<RutaDelDia>();
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ChangeNotifierProvider.value(
              value: ruta,
              child: PantallaParada(parada: parada),
            ),
          ),
        );
      },
    );
  }
}

class _Mensaje extends StatelessWidget {
  const _Mensaje({required this.icono, required this.texto, this.accion});

  final IconData icono;
  final String texto;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 48),
            const SizedBox(height: 12),
            Text(texto, textAlign: TextAlign.center),
            if (accion != null) ...[const SizedBox(height: 16), accion!],
          ],
        ),
      ),
    );
  }
}
