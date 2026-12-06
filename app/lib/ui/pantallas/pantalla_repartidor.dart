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
import '../etiqueta_estado.dart';
import '../tema/tema_zonalia.dart';
import '../tour/tour_guiado.dart';
import 'pantalla_confirmar.dart';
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
          const BotonTutorial(rol: 'repartidor'),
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

/// Tarjeta compacta de una parada: número, destinatario, colonia y el estado como
/// etiqueta de color. Si el paquete está en ruta, un botón grande para confirmar.
class _TarjetaParada extends StatelessWidget {
  const _TarjetaParada(this.parada);

  final Parada parada;

  /// La ruta y la cola (#41) pasan a la pantalla nueva, que es otra ruta del Navigator.
  void _abrir(BuildContext context, Widget pantalla) {
    final ruta = context.read<RutaDelDia>();
    final cola = context.read<ColaConfirmaciones>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: ruta),
            ChangeNotifierProvider.value(value: cola),
          ],
          child: pantalla,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final colorEstado = PaletaZonalia.deEstado(parada.estado);
    return Card(
      key: Key('tarjeta_${parada.paqueteId}'),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: Key('parada_${parada.paqueteId}'),
            onTap: () => _abrir(context, PantallaParada(parada: parada)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: colorEstado,
                    foregroundColor: PaletaZonalia.textoSobre(colorEstado),
                    child: Text(
                      '${parada.orden}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          parada.destinatario,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.titleSmall,
                        ),
                        Text(
                          '${parada.direccion} · ${parada.colonia}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.bodySmall?.copyWith(
                            color: esquema.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  EtiquetaEstado(parada.estado),
                ],
              ),
            ),
          ),
          if (parada.sePuedeConfirmar)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: FilledButton.icon(
                key: Key('confirmar_${parada.paqueteId}'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: PaletaZonalia.entregado,
                  foregroundColor: Colors.white,
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Confirmar entrega'),
                onPressed: () => _abrir(
                  context,
                  PantallaConfirmar(parada: parada, resultado: 'entregado'),
                ),
              ),
            ),
        ],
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
