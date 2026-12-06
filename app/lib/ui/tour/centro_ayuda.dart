import 'package:flutter/material.dart';

import '../animacion/animacion.dart';
import '../tema/tema_zonalia.dart';
import 'ayuda_pantalla.dart';
import 'coach_marks.dart';
import 'explicaciones.dart';
import 'marcas_tour.dart';
import 'tour_guiado.dart';

/// Ancho a partir del cual el Centro de ayuda es un panel a la derecha.
const double _anchoPanel = 720;

/// Qué pidió la persona al cerrar el Centro de ayuda.
sealed class _Pedido {
  const _Pedido();
}

class _SenalarPantalla extends _Pedido {
  const _SenalarPantalla();
}

class _SenalarBoton extends _Pedido {
  const _SenalarBoton(this.boton, this.seccion);
  final BotonExplicado boton;
  final String? seccion;
}

class _TutorialCompleto extends _Pedido {
  const _TutorialCompleto();
}

/// Abre el Centro de ayuda (botón ?) de [pantalla]: explica cada botón, deja
/// señalarlo en la pantalla real, buscar cualquier botón de la app, ver los colores
/// y abrir el tutorial completo. En el teléfono es una hoja que sube; en pantallas
/// anchas, un panel a la derecha.
Future<void> mostrarCentroAyuda(
  BuildContext context, {
  required String pantalla,
  required String? rol,
}) async {
  final ancho = MediaQuery.sizeOf(context).width;
  final escritorio = ancho >= 600;
  final contenido = CentroAyuda(
    pantalla: pantalla,
    rol: rol,
    escritorio: escritorio,
  );
  final _Pedido? pedido;
  if (ancho >= _anchoPanel) {
    pedido = await showGeneralDialog<_Pedido>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar ayuda',
      barrierColor: Colors.black38,
      transitionDuration: Movimiento.duracion(context, Duracion.media),
      pageBuilder: (context, _, _) => Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.all(Espacio.m),
          child: Material(
            color: Colors.transparent,
            child: SizedBox(width: 440, child: contenido),
          ),
        ),
      ),
      transitionBuilder: (context, avance, _, hijo) => SlideTransition(
        position: Tween(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: avance, curve: Duracion.curva)),
        child: hijo,
      ),
    );
  } else {
    pedido = await showModalBottomSheet<_Pedido>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          FractionallySizedBox(heightFactor: 0.92, child: contenido),
    );
  }
  if (!context.mounted || pedido == null) return;
  switch (pedido) {
    case _SenalarPantalla():
      await mostrarCoach(
        context,
        ayudaDe(pantalla, rol: rol),
        accionFinal: ('Tutorial completo', () => mostrarTour(context, rol)),
      );
    case _SenalarBoton(:final boton, :final seccion):
      await mostrarCoach(context, [
        PasoTour(
          boton.icono,
          boton.nombre,
          [boton.queHace, ?boton.alTocarlo].join(' '),
          color: boton.color,
          marcas: [?boton.marca],
          seccion: seccion,
        ),
      ]);
    case _TutorialCompleto():
      await mostrarTour(context, rol);
  }
}

/// Contenido del Centro de ayuda.
class CentroAyuda extends StatefulWidget {
  const CentroAyuda({
    super.key,
    required this.pantalla,
    required this.rol,
    required this.escritorio,
  });

  final String pantalla;
  final String? rol;
  final bool escritorio;

  @override
  State<CentroAyuda> createState() => _CentroAyudaState();
}

class _CentroAyudaState extends State<CentroAyuda> {
  final _buscar = TextEditingController();
  String _consulta = '';

  PantallaExplicada? get _actual =>
      explicacionDe(widget.pantalla, rol: widget.rol);

  List<PantallaExplicada> get _otras => [
    for (final p in pantallasDe(widget.rol, escritorio: widget.escritorio))
      if (p != widget.pantalla) ?explicacionDe(p, rol: widget.rol),
  ];

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  void _pedir(_Pedido pedido) => Navigator.of(context).pop(pedido);

  /// "Señálamelo" solo si el botón está en pantalla, o en otra sección que el
  /// tutorial puede abrir. Un botón que hoy no aparece (por ejemplo, "Iniciar ruta"
  /// sin paquetes por salir) solo se explica.
  VoidCallback? _senalar(BotonExplicado b, String? seccion) {
    final marca = b.marca;
    if (marca == null) return null;
    final alcanzable =
        MarcasTour.visible(marca) ||
        (seccion != null && seccion != MarcasTour.seccionActual.value);
    return alcanzable ? () => _pedir(_SenalarBoton(b, seccion)) : null;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final actual = _actual;
    return Container(
      key: const Key('centro_ayuda'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius:
            widget.escritorio && MediaQuery.sizeOf(context).width >= _anchoPanel
            ? BorderRadius.circular(Radios.xl)
            : const BorderRadius.vertical(top: Radius.circular(Radios.xl)),
        boxShadow: Sombra.elevada(tema.brightness),
      ),
      child: Column(
        children: [
          _Encabezado(
            titulo: actual?.titulo ?? widget.pantalla,
            icono: actual?.icono ?? Icons.help_rounded,
            proposito: actual?.proposito,
            onCerrar: () => Navigator.of(context).pop(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Espacio.l,
              Espacio.m,
              Espacio.l,
              0,
            ),
            child: TextField(
              key: const Key('ayuda_buscar'),
              controller: _buscar,
              onChanged: (texto) => setState(() => _consulta = texto),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: 'Busca un botón (por ejemplo: asignar)',
                suffixIcon: _consulta.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Borrar búsqueda',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(() {
                          _buscar.clear();
                          _consulta = '';
                        }),
                      ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              key: const Key('ayuda_lista'),
              padding: const EdgeInsets.fromLTRB(
                Espacio.l,
                Espacio.l,
                Espacio.l,
                Espacio.xl,
              ),
              children: [
                LayoutBuilder(
                  builder: (context, medidas) {
                    final mostrar = FilledButton.icon(
                      key: const Key('ayuda_mostrar'),
                      onPressed: () => _pedir(const _SenalarPantalla()),
                      icon: const Icon(Icons.touch_app_rounded),
                      label: const Text('Muéstramelo'),
                    );
                    final tutorial = OutlinedButton.icon(
                      key: const Key('ayuda_tutorial'),
                      onPressed: () => _pedir(const _TutorialCompleto()),
                      icon: const Icon(Icons.school_rounded),
                      label: const Text('Tutorial completo'),
                    );
                    // En el teléfono van uno abajo del otro para que no se corten.
                    if (medidas.maxWidth < 420) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          mostrar,
                          const SizedBox(height: Espacio.s),
                          tutorial,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: mostrar),
                        const SizedBox(width: Espacio.s),
                        Expanded(child: tutorial),
                      ],
                    );
                  },
                ),
                const SizedBox(height: Espacio.l),
                ...(_consulta.trim().isEmpty
                    ? _todo(actual)
                    : _resultados(_consulta)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _todo(PantallaExplicada? actual) {
    final generales = botonesGenerales(
      widget.rol,
      escritorio: widget.escritorio,
    );
    return [
      if (actual != null) ...[
        _Titulo('Botones de esta pantalla', actual.botones.length),
        for (final (i, b) in actual.botones.indexed)
          Aparecer(
            indice: i,
            child: _TarjetaBoton(b, onSenalar: _senalar(b, actual.seccion)),
          ),
        const SizedBox(height: Espacio.l),
      ],
      _Titulo('Siempre a la mano', generales.length),
      for (final b in generales) _TarjetaBoton(b, onSenalar: _senalar(b, null)),
      const SizedBox(height: Espacio.l),
      const _Titulo('Qué significa cada color', null),
      const _Colores(),
      if (_otras.isNotEmpty) ...[
        const SizedBox(height: Espacio.l),
        const _Titulo('Otras pantallas', null),
        for (final p in _otras) _OtraPantalla(p),
      ],
      if (widget.escritorio) ...[
        const SizedBox(height: Espacio.l),
        const _Titulo('Con el teclado', null),
        const _Atajos(),
      ],
      const SizedBox(height: Espacio.l),
      Text(
        '¿Algo no funciona como dice aquí? Avisa al administrador con el nombre '
        'de la pantalla y lo que tocaste.',
        style: Theme.of(context).textTheme.bodySmall,
        textAlign: TextAlign.center,
      ),
    ];
  }

  List<Widget> _resultados(String consulta) {
    final palabras = sinAcentos(consulta.toLowerCase())
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty);
    final todas = [?_actual, ..._otras];
    final hallados = <(PantallaExplicada?, BotonExplicado)>[
      for (final p in todas)
        for (final b in p.botones)
          if (palabras.every(b.textoBuscable.contains)) (p, b),
      for (final b in botonesGenerales(
        widget.rol,
        escritorio: widget.escritorio,
      ))
        if (palabras.every(b.textoBuscable.contains)) (null, b),
    ];
    if (hallados.isEmpty) {
      return [
        Padding(
          key: const Key('ayuda_sin_resultados'),
          padding: const EdgeInsets.all(Espacio.xl),
          child: Text(
            'No hay ningún botón con "$consulta". Prueba con otra palabra, por '
            'ejemplo: foto, zona, usuario o mapa.',
            textAlign: TextAlign.center,
          ),
        ),
      ];
    }
    return [
      _Titulo('Resultados', hallados.length),
      for (final (p, b) in hallados)
        _TarjetaBoton(
          b,
          pantalla: p?.titulo ?? 'Siempre a la mano',
          onSenalar: _senalar(b, p?.seccion),
        ),
    ];
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({
    required this.titulo,
    required this.icono,
    required this.proposito,
    required this.onCerrar,
  });

  final String titulo;
  final IconData icono;
  final String? proposito;
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    return DegradadoVivo(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Espacio.l,
          Espacio.l,
          Espacio.s,
          Espacio.l,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(icono, color: Colors.white),
            ),
            const SizedBox(width: Espacio.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AYUDA',
                    style: texto.labelSmall?.copyWith(
                      color: Colors.white70,
                      letterSpacing: 1.2,
                    ),
                  ),
                  Text(
                    titulo,
                    style: texto.titleLarge?.copyWith(color: Colors.white),
                  ),
                  if (proposito != null) ...[
                    const SizedBox(height: Espacio.xs),
                    Text(
                      proposito!,
                      style: texto.bodyMedium?.copyWith(color: Colors.white),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              key: const Key('ayuda_cerrar'),
              tooltip: 'Cerrar ayuda',
              color: Colors.white,
              icon: const Icon(Icons.close_rounded),
              onPressed: onCerrar,
            ),
          ],
        ),
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto, this.cuantos);

  final String texto;
  final int? cuantos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Espacio.s),
      child: Row(
        children: [
          Flexible(child: Text(texto, style: tema.textTheme.titleSmall)),
          if (cuantos != null) ...[
            const SizedBox(width: Espacio.s),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
              decoration: BoxDecoration(
                color: tema.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(Radios.s),
              ),
              child: Text(
                '$cuantos',
                style: tema.textTheme.labelSmall?.copyWith(
                  color: tema.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Un botón explicado: ícono, nombre, para qué sirve, qué pasa al tocarlo, quién lo
/// tiene y "Señálamelo".
class _TarjetaBoton extends StatelessWidget {
  const _TarjetaBoton(this.boton, {this.onSenalar, this.pantalla});

  final BotonExplicado boton;
  final VoidCallback? onSenalar;

  /// En los resultados de búsqueda: en qué pantalla está.
  final String? pantalla;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final texto = tema.textTheme;
    return Container(
      key: pantalla == null
          ? Key('ayuda_boton_${boton.nombre}')
          : Key('resultado_${pantalla}_${boton.nombre}'),
      margin: const EdgeInsets.only(bottom: Espacio.s),
      padding: const EdgeInsets.all(Espacio.m),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(Radios.l),
        border: Border.all(color: tema.colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: boton.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(Radios.m),
            ),
            child: Icon(boton.icono, color: boton.color, size: 22),
          ),
          const SizedBox(width: Espacio.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (pantalla != null)
                  Text(
                    pantalla!,
                    style: texto.labelSmall?.copyWith(
                      color: tema.colorScheme.primary,
                    ),
                  ),
                Text(
                  boton.nombre,
                  style: texto.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(boton.queHace, style: texto.bodyMedium),
                if (boton.alTocarlo != null) ...[
                  const SizedBox(height: Espacio.xs),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.subdirectory_arrow_right_rounded,
                          size: 16,
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: Espacio.xs),
                      Expanded(
                        child: Text(
                          boton.alTocarlo!,
                          style: texto.bodySmall?.copyWith(
                            color: tema.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (boton.quien != null || onSenalar != null)
                  Padding(
                    padding: const EdgeInsets.only(top: Espacio.s),
                    child: Wrap(
                      spacing: Espacio.s,
                      runSpacing: Espacio.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (boton.quien != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: tema.colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(Radios.s),
                            ),
                            child: Text(boton.quien!, style: texto.labelSmall),
                          ),
                        if (onSenalar != null)
                          TextButton.icon(
                            key: Key('senalar_${boton.nombre}'),
                            onPressed: onSenalar,
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: Espacio.s,
                              ),
                            ),
                            icon: const Icon(
                              Icons.my_location_rounded,
                              size: 18,
                            ),
                            label: const Text('Señálamelo'),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Los 4 colores fijos por estado, con lo que significa cada uno.
class _Colores extends StatelessWidget {
  const _Colores();

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    Widget fila(String estado, String nombre, String significa) => Padding(
      padding: const EdgeInsets.only(bottom: Espacio.s),
      child: Row(
        children: [
          Icon(
            PaletaZonalia.iconoDeEstado(estado),
            color: PaletaZonalia.deEstado(estado),
          ),
          const SizedBox(width: Espacio.m),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$nombre: ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: significa),
                ],
              ),
              style: texto.bodyMedium,
            ),
          ),
        ],
      ),
    );
    return Column(
      key: const Key('ayuda_colores'),
      children: [
        fila('entregado', 'Verde', 'entregado al destinatario.'),
        fila('en_ruta', 'Ámbar', 'en ruta, va en camino.'),
        fila('fallido', 'Rojo', 'no se pudo entregar (o devuelto).'),
        fila('por_asignar', 'Gris', 'todavía sin repartidor o sin salir.'),
      ],
    );
  }
}

class _OtraPantalla extends StatelessWidget {
  const _OtraPantalla(this.pantalla);

  final PantallaExplicada pantalla;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: Espacio.s),
      elevation: 0,
      color: tema.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radios.l),
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: Key('ayuda_otra_${pantalla.titulo}'),
        leading: Icon(pantalla.icono, color: tema.colorScheme.primary),
        title: Text(pantalla.titulo),
        subtitle: Text(
          pantalla.proposito,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(
          Espacio.m,
          0,
          Espacio.m,
          Espacio.m,
        ),
        children: [
          Text(pantalla.proposito, style: tema.textTheme.bodySmall),
          const SizedBox(height: Espacio.s),
          for (final b in pantalla.botones) _TarjetaBoton(b),
        ],
      ),
    );
  }
}

class _Atajos extends StatelessWidget {
  const _Atajos();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    Widget fila(String teclas, String hace) => Padding(
      padding: const EdgeInsets.only(bottom: Espacio.s),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 120),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Radios.s),
              border: Border.all(color: tema.colorScheme.outline),
            ),
            child: Text(
              teclas,
              style: tema.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: Espacio.m),
          Expanded(child: Text(hace, style: tema.textTheme.bodyMedium)),
        ],
      ),
    );
    return Column(
      key: const Key('ayuda_atajos'),
      children: [
        fila('Tab / Mayús+Tab', 'Pasar al siguiente o al anterior botón.'),
        fila('Enter o Espacio', 'Tocar el botón resaltado.'),
        fila('→ o Enter', 'Siguiente paso del tutorial.'),
        fila('←', 'Paso anterior del tutorial.'),
        fila('Esc', 'Cerrar el tutorial o esta ayuda.'),
      ],
    );
  }
}
