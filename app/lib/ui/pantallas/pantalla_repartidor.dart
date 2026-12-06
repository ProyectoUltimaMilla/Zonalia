import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_ruta.dart';
import '../../core/local/almacen_local.dart';
import '../../core/local/almacen_memoria.dart';
import '../../core/modelos/parada.dart';
import '../../estado/cola_confirmaciones.dart';
import '../../estado/ruta_del_dia.dart';
import '../animacion/animacion.dart';
import '../boton_cerrar_sesion.dart';
import '../componentes/componentes.dart';
import '../marca/logo_zonalia.dart';
import '../etiqueta_estado.dart';
import '../tema/tema_zonalia.dart';
import '../tour/marcas_tour.dart';
import '../tour/tour_guiado.dart';
import 'pantalla_confirmar.dart';
import 'pantalla_mapa.dart';
import 'pantalla_parada.dart';

/// Mis entregas (#35): la ruta de hoy del repartidor, en el orden de entrega.
///
/// Versión 1.2: barra de avance del día, la siguiente parada en grande (con el
/// degradado de marca y el botón Confirmar con pulso) y el resto en lista compacta
/// que entra escalonada.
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
          MarcaTour(
            MarcasTour.repMapa,
            child: IconButton(
              key: const Key('boton_mapa'),
              tooltip: 'Mapa de mis entregas',
              icon: const Icon(Icons.map_rounded),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Mapa de mis entregas')),
                    body: const PantallaMapa(filtrarPorZona: false),
                  ),
                ),
              ),
            ),
          ),
          MarcaTour(
            MarcasTour.repActualizar,
            child: IconButton(
              tooltip: 'Actualizar',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: ruta.cargando ? null : () => _actualizar(context),
            ),
          ),
          const BotonTutorial(rol: 'repartidor'),
          const BotonCerrarSesion(),
        ],
      ),
      body: AnimatedSwitcher(
        duration: Movimiento.duracion(context, Duracion.media),
        child: KeyedSubtree(
          key: ValueKey(
            ruta.cargando && ruta.paradas.isEmpty
                ? 'cargando'
                : ruta.paradas.isEmpty
                ? 'vacio'
                : 'lista',
          ),
          child: _cuerpo(context, ruta),
        ),
      ),
      floatingActionButton: ruta.hayPorSalir && !ruta.cargando
          ? MarcaTour(
              MarcasTour.repIniciar,
              child: FloatingActionButton.extended(
                key: const Key('boton_iniciar_ruta'),
                onPressed: ruta.iniciar,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Iniciar ruta'),
              ),
            )
          : null,
    );
  }

  Widget _cuerpo(BuildContext context, RutaDelDia ruta) {
    if (ruta.cargando && ruta.paradas.isEmpty) {
      return const ListaEsqueleto(filas: 6);
    }
    if (ruta.error != null && ruta.paradas.isEmpty) {
      return EstadoVacio(
        icono: Icons.wifi_off_rounded,
        titulo: 'Sin conexión',
        texto: ruta.error!,
        accion: FilledButton.icon(
          onPressed: ruta.cargar,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Reintentar'),
        ),
      );
    }
    if (ruta.paradas.isEmpty) {
      return EstadoVacio(
        icono: Icons.inventory_2_rounded,
        titulo: 'Sin paquetes por hoy',
        texto: 'Hoy no tienes paquetes asignados.',
        accion: OutlinedButton.icon(
          onPressed: () => _actualizar(context),
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Volver a revisar'),
        ),
      );
    }
    final cola = context.watch<ColaConfirmaciones>();
    final siguiente = ruta.paradas.where((p) => !p.terminada).firstOrNull;
    final resto = [
      for (final p in ruta.paradas)
        if (!identical(p, siguiente)) p,
    ];
    return RefreshIndicator(
      onRefresh: () => _actualizar(context),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          if (cola.pendientes > 0)
            MarcaTour(
              MarcasTour.repPendientes,
              child: MaterialBanner(
                key: const Key('aviso_cola'),
                leading: const Icon(Icons.cloud_upload_rounded),
                content: Text(
                  cola.pendientes == 1
                      ? '1 confirmación guardada en el teléfono, por enviar.'
                      : '${cola.pendientes} confirmaciones guardadas en el '
                            'teléfono, por enviar.',
                ),
                actions: [
                  TextButton(
                    key: const Key('boton_enviar_cola'),
                    onPressed: cola.enviando
                        ? null
                        : () => _actualizar(context),
                    child: const Text('Enviar ahora'),
                  ),
                ],
              ),
            ),
          if (cola.ultimoRechazo != null)
            MaterialBanner(
              leading: const Icon(Icons.error_outline_rounded),
              content: Text(cola.ultimoRechazo!),
              actions: const [SizedBox.shrink()],
            ),
          if (ruta.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: AvisoError(ruta.error!, onReintentar: ruta.cargar),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: _AvanceDelDia(ruta),
          ),
          MarcaTour(
            MarcasTour.repLista,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (siguiente != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Aparecer(child: _SiguienteParada(siguiente)),
                  ),
                if (resto.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                    child: Text(
                      siguiente == null ? 'Tus entregas de hoy' : 'Después',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                for (final (i, parada) in resto.indexed)
                  Aparecer(indice: i + 1, child: _TarjetaParada(parada)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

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

/// Etiqueta del Hero que lleva el número de la parada de la lista al detalle.
String heroParada(Parada p) => 'parada_${p.zonaId}_${p.paqueteId}';

/// "8 de 20 terminadas" y una barra partida por estado.
class _AvanceDelDia extends StatelessWidget {
  const _AvanceDelDia(this.ruta);

  final RutaDelDia ruta;

  int _cuantos(String estado) =>
      ruta.paradas.where((p) => p.estado == estado).length;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final total = ruta.paradas.length;
    return TarjetaZonalia(
      key: const Key('avance_dia'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${ruta.terminadas} de $total terminadas',
                  key: const Key('resumen_ruta'),
                  style: tema.textTheme.titleMedium,
                ),
              ),
              Text(
                total == 0
                    ? '0 %'
                    : '${(ruta.terminadas * 100 / total).round()} %',
                style: tema.textTheme.titleMedium?.copyWith(
                  color: PaletaZonalia.entregado,
                ),
              ),
            ],
          ),
          const SizedBox(height: Espacio.s),
          BarraSegmentada(
            partes: [
              (_cuantos('entregado'), PaletaZonalia.entregado),
              (_cuantos('fallido'), PaletaZonalia.fallido),
              (_cuantos('en_ruta'), PaletaZonalia.enRuta),
              (_cuantos('asignado'), PaletaZonalia.pendiente),
            ],
          ),
        ],
      ),
    );
  }
}

/// La siguiente parada en grande, sobre el degradado de marca que se mueve.
class _SiguienteParada extends StatelessWidget {
  const _SiguienteParada(this.parada);

  final Parada parada;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colorEstado = PaletaZonalia.deEstado(parada.estado);
    return DegradadoVivo(
      key: Key('tarjeta_${parada.paqueteId}'),
      borderRadius: BorderRadius.circular(Radios.xl),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: Key('parada_${parada.paqueteId}'),
          borderRadius: BorderRadius.circular(Radios.xl),
          onTap: () => _abrir(context, PantallaParada(parada: parada)),
          child: Padding(
            padding: const EdgeInsets.all(Espacio.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Hero(
                      tag: heroParada(parada),
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: colorEstado,
                        foregroundColor: PaletaZonalia.textoSobre(colorEstado),
                        child: Text(
                          '${parada.orden}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(width: Espacio.m),
                    Expanded(
                      child: Text(
                        'Siguiente parada',
                        style: tema.textTheme.labelLarge?.copyWith(
                          color: PaletaZonalia.azulClaro,
                        ),
                      ),
                    ),
                    EtiquetaEstado(parada.estado),
                  ],
                ),
                const SizedBox(height: Espacio.m),
                Text(
                  parada.destinatario,
                  style: tema.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: Espacio.xs),
                Row(
                  children: [
                    const Icon(
                      Icons.place_rounded,
                      size: 18,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: Espacio.xs),
                    Expanded(
                      child: Text(
                        '${parada.direccion} · ${parada.colonia}',
                        style: tema.textTheme.bodyMedium?.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ],
                ),
                if (parada.sePuedeConfirmar) ...[
                  const SizedBox(height: Espacio.l),
                  MarcaTour(
                    MarcasTour.repConfirmar,
                    child: Pulso(child: _BotonConfirmar(parada, grande: true)),
                  ),
                ] else if (parada.estado == 'asignado') ...[
                  const SizedBox(height: Espacio.m),
                  Text(
                    'Toca "Iniciar ruta" para poder confirmar.',
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón verde "Confirmar entrega".
class _BotonConfirmar extends StatelessWidget {
  const _BotonConfirmar(this.parada, {this.grande = false});

  final Parada parada;
  final bool grande;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    key: Key('confirmar_${parada.paqueteId}'),
    style: FilledButton.styleFrom(
      minimumSize: Size.fromHeight(grande ? 56 : 48),
      backgroundColor: PaletaZonalia.entregado,
      foregroundColor: Colors.white,
      textStyle: const TextStyle(
        fontFamily: fuenteZonalia,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
    ),
    icon: const Icon(Icons.check_circle_rounded),
    label: const Text('Confirmar entrega'),
    onPressed: () => _abrir(
      context,
      PantallaConfirmar(parada: parada, resultado: 'entregado'),
    ),
  );
}

/// Tarjeta compacta de una parada: número, destinatario, colonia y el estado como
/// etiqueta de color. Si el paquete está en ruta, un botón para confirmar.
class _TarjetaParada extends StatelessWidget {
  const _TarjetaParada(this.parada);

  final Parada parada;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    final colorEstado = PaletaZonalia.deEstado(parada.estado);
    return TarjetaZonalia(
      key: Key('tarjeta_${parada.paqueteId}'),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: EdgeInsets.zero,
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
                  Hero(
                    tag: heroParada(parada),
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: colorEstado,
                      foregroundColor: PaletaZonalia.textoSobre(colorEstado),
                      child: Text(
                        '${parada.orden}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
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
              child: _BotonConfirmar(parada),
            ),
        ],
      ),
    );
  }
}
