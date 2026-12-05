import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_ruta.dart';
import '../../core/local/almacen_local.dart';
import '../../core/local/almacen_memoria.dart';
import '../../core/modelos/parada.dart';
import '../../estado/cola_confirmaciones.dart';
import '../../estado/ruta_del_dia.dart';
import '../boton_cerrar_sesion.dart';
import '../marca/logo_zonalia.dart';
import '../tema/tema_zonalia.dart';
import 'pantalla_mapa.dart';
import 'pantalla_parada.dart';

/// Mis entregas (#35): la ruta de hoy del repartidor, en el orden de entrega.
class PantallaRepartidor extends StatelessWidget {
  const PantallaRepartidor({super.key});

  /// El almacén del dispositivo (#41). Si no hay uno (algunas pruebas), uno en memoria.
  static AlmacenLocal _almacen(BuildContext contexto) {
    try {
      return contexto.read<AlmacenLocal>();
    } on ProviderNotFoundException {
      return AlmacenMemoria();
    }
  }

  @override
  Widget build(BuildContext context) {
    final servicio = ServicioRuta(context.read<ClienteApi>());
    final almacen = _almacen(context);
    return MultiProvider(
      providers: [
        // Primero la cola: al abrir, manda lo que quedó pendiente y luego se lee la ruta.
        ChangeNotifierProvider(
          create: (_) => ColaConfirmaciones(servicio, almacen)..iniciar(),
        ),
        ChangeNotifierProvider(
          create: (_) => RutaDelDia(servicio, almacen)..cargar(),
        ),
      ],
      child: const _MisEntregas(),
    );
  }
}

/// Manda la cola y vuelve a leer la ruta (botón Actualizar y jalar hacia abajo).
Future<void> _actualizar(BuildContext context) async {
  final ruta = context.read<RutaDelDia>();
  await context.read<ColaConfirmaciones>().reintentar();
  await ruta.cargar();
}

class _MisEntregas extends StatelessWidget {
  const _MisEntregas();

  @override
  Widget build(BuildContext context) {
    final ruta = context.watch<RutaDelDia>();
    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.all(10),
          child: LogoZonalia(alto: 36, sobreColor: true),
        ),
        title: const Text('Mis entregas'),
        actions: [
          IconButton(
            key: const Key('boton_mapa'),
            tooltip: 'Mapa de mis entregas',
            icon: const Icon(Icons.map_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Mapa de mis entregas')),
                  body: const PantallaMapa(filtrarPorZona: false),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: ruta.cargando ? null : () => _actualizar(context),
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
    final cola = context.watch<ColaConfirmaciones>();
    return RefreshIndicator(
      onRefresh: () => _actualizar(context),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          if (cola.pendientes > 0)
            MaterialBanner(
              key: const Key('aviso_cola'),
              leading: const Icon(Icons.cloud_upload_outlined),
              content: Text(
                cola.pendientes == 1
                    ? '1 confirmación guardada en el teléfono, por enviar.'
                    : '${cola.pendientes} confirmaciones guardadas en el '
                          'teléfono, por enviar.',
              ),
              actions: [
                TextButton(
                  key: const Key('boton_enviar_cola'),
                  onPressed: cola.enviando ? null : () => _actualizar(context),
                  child: const Text('Enviar ahora'),
                ),
              ],
            ),
          if (cola.ultimoRechazo != null)
            MaterialBanner(
              leading: const Icon(Icons.error_outline),
              content: Text(cola.ultimoRechazo!),
              actions: const [SizedBox.shrink()],
            ),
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
    final colorEstado = PaletaZonalia.deEstado(parada.estado);
    return Card(
      child: ListTile(
        key: Key('parada_${parada.paqueteId}'),
        leading: CircleAvatar(
          backgroundColor: parada.terminada
              ? esquema.surfaceContainerHighest
              : esquema.primaryContainer,
          foregroundColor: esquema.onPrimaryContainer,
          child: Text('${parada.orden}'),
        ),
        title: Text(parada.destinatario),
        subtitle: Text('${parada.direccion}\n${parada.colonia}'),
        isThreeLine: true,
        trailing: Chip(
          label: Text(textoEstado(parada.estado)),
          side: BorderSide(color: colorEstado),
          backgroundColor: colorEstado.withValues(alpha: 0.12),
        ),
        onTap: () {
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
                child: PantallaParada(parada: parada),
              ),
            ),
          );
        },
      ),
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
