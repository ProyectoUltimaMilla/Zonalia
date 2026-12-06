import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../animacion/movimiento.dart';
import '../tema/tema_zonalia.dart';
import 'marcas_tour.dart';
import 'tour_guiado.dart';

/// Coach marks (versión 1.2): oscurece la pantalla, deja iluminado el botón real del
/// paso (con un círculo o un rectángulo redondeado) y pone al lado una burbuja con
/// título, texto, "Paso X de N", Anterior, Siguiente y Saltar.
///
/// - Cada paso dice qué botón señalar ([PasoTour.marcas], ids de [MarcasTour]) y en
///   qué sección está ([PasoTour.seccion]). Si la sección no está abierta, se la pide
///   al marco; si el botón está fuera de vista, hace scroll hasta él.
/// - Si el botón no existe en esta pantalla (por ejemplo, no hay paradas en ruta), la
///   burbuja sale al centro, sin hueco.
/// - Teclado: flechas para moverse, Enter para seguir y Esc para salir. El lector de
///   pantalla lee cada paso al cambiar.
///
/// [accionFinal] agrega un botón al último paso (por ejemplo, "Tutorial completo").
Future<void> mostrarCoach(
  BuildContext context,
  List<PasoTour> pasos, {
  (String, VoidCallback)? accionFinal,
}) {
  if (pasos.isEmpty) return Future.value();
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: false,
      transitionDuration: Movimiento.duracion(context, Duracion.media),
      reverseTransitionDuration: Movimiento.duracion(context, Duracion.corta),
      pageBuilder: (_, _, _) =>
          _CoachMarks(pasos: pasos, accionFinal: accionFinal),
      transitionsBuilder: (_, animacion, _, hijo) =>
          FadeTransition(opacity: animacion, child: hijo),
    ),
  );
}

class _CoachMarks extends StatefulWidget {
  const _CoachMarks({required this.pasos, this.accionFinal});

  final List<PasoTour> pasos;
  final (String, VoidCallback)? accionFinal;

  @override
  State<_CoachMarks> createState() => _CoachMarksState();
}

class _CoachMarksState extends State<_CoachMarks> {
  int _actual = 0;

  /// Rectángulo del botón señalado, en coordenadas de esta pantalla. Null = no hay.
  Rect? _hueco;

  /// Va en aumento con cada cambio de paso: si llega una medición vieja, se ignora.
  int _turno = 0;

  PasoTour get _paso => widget.pasos[_actual];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _preparar());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Si cambia el tamaño de la ventana, se vuelve a medir el botón.
    MediaQuery.sizeOf(context);
    if (_hueco != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _medir(_turno));
    }
  }

  /// Abre la sección del paso (si hace falta), hace scroll y mide el botón.
  Future<void> _preparar() async {
    final turno = ++_turno;
    final seccion = _paso.seccion;
    if (seccion != null && MarcasTour.seccionActual.value != seccion) {
      MarcasTour.seccionPedida.value = seccion;
      // Espera a que el marco cambie de sección y termine la transición (cuadro por
      // cuadro, sin temporizadores).
      await _esperar(Movimiento.duracion(context, Duracion.media));
    }
    if (!mounted || turno != _turno) return;
    final llave = _llaveVisible();
    final objetivo = llave?.currentContext;
    if (objetivo != null && objetivo.mounted) {
      await Scrollable.ensureVisible(
        objetivo,
        alignment: 0.4,
        duration: Movimiento.duracion(context, Duracion.media),
        curve: Duracion.curva,
      );
      await _esperarCuadro();
    }
    if (!mounted || turno != _turno) return;
    _medir(turno);
  }

  Future<void> _esperar(Duration tiempo) async {
    final inicio = await _esperarCuadro();
    for (var i = 0; i < 120 && mounted; i++) {
      if (await _esperarCuadro() - inicio >= tiempo) break;
    }
  }

  /// Espera al siguiente cuadro y regresa su hora.
  Future<Duration> _esperarCuadro() {
    final listo = Completer<Duration>();
    WidgetsBinding.instance.addPostFrameCallback(listo.complete);
    WidgetsBinding.instance.scheduleFrame();
    return listo.future;
  }

  GlobalKey? _llaveVisible() {
    for (final id in _paso.marcas) {
      if (MarcasTour.visible(id)) return MarcasTour.de(id);
    }
    return null;
  }

  void _medir(int turno) {
    if (!mounted || turno != _turno) return;
    final caja = _llaveVisible()?.currentContext?.findRenderObject();
    final yo = context.findRenderObject();
    Rect? hueco;
    if (caja is RenderBox && caja.hasSize && yo is RenderBox) {
      final arriba = caja.localToGlobal(Offset.zero, ancestor: yo);
      hueco = arriba & caja.size;
      // Fuera de la pantalla (por ejemplo, detrás de otra ruta): sin hueco.
      if (!(Offset.zero & yo.size).overlaps(hueco)) hueco = null;
    }
    setState(() => _hueco = hueco);
  }

  void _ir(int indice) {
    if (indice < 0) return;
    if (indice >= widget.pasos.length) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _actual = indice;
      _hueco = null;
    });
    _preparar();
  }

  KeyEventResult _tecla(FocusNode _, KeyEvent evento) {
    if (evento is! KeyDownEvent) return KeyEventResult.ignored;
    final tecla = evento.logicalKey;
    if (tecla == LogicalKeyboardKey.arrowRight ||
        tecla == LogicalKeyboardKey.enter ||
        tecla == LogicalKeyboardKey.numpadEnter) {
      _ir(_actual + 1);
    } else if (tecla == LogicalKeyboardKey.arrowLeft) {
      _ir(_actual - 1);
    } else if (tecla == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final duracion = Movimiento.duracion(context, Duracion.media);
    return Focus(
      autofocus: true,
      onKeyEvent: _tecla,
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(
          builder: (context, espacio) {
            final pantalla = Offset.zero & espacio.biggest;
            return Stack(
              children: [
                // Fondo oscuro con el hueco animado sobre el botón.
                Positioned.fill(
                  child: TweenAnimationBuilder<Rect?>(
                    tween: RectTween(end: _hueco ?? _centro(pantalla)),
                    duration: duracion,
                    curve: Duracion.curva,
                    builder: (context, rect, _) => CustomPaint(
                      key: const Key('tour_fondo'),
                      painter: _Velo(
                        hueco: _hueco == null ? null : rect,
                        color: Colors.black.withValues(alpha: 0.62),
                      ),
                    ),
                  ),
                ),
                if (_hueco != null)
                  Positioned.fromRect(
                    rect: _resaltado(_hueco!),
                    child: IgnorePointer(
                      child: _Aro(circular: _esCircular(_hueco!)),
                    ),
                  ),
                _Burbuja(
                  key: const Key('tour'),
                  paso: _paso,
                  numero: _actual + 1,
                  total: widget.pasos.length,
                  hueco: _hueco,
                  pantalla: pantalla,
                  onAnterior: _actual > 0 ? () => _ir(_actual - 1) : null,
                  onSiguiente: () => _ir(_actual + 1),
                  onSaltar: () => Navigator.of(context).pop(),
                  accionFinal: _actual == widget.pasos.length - 1
                      ? widget.accionFinal
                      : null,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static Rect _centro(Rect pantalla) =>
      Rect.fromCenter(center: pantalla.center, width: 0, height: 0);
}

/// Los botones de ícono (cuadrados chicos) se señalan con un círculo.
bool _esCircular(Rect r) =>
    (r.width - r.height).abs() < 12 && r.shortestSide <= 72;

Rect _resaltado(Rect r) => _esCircular(r)
    ? Rect.fromCircle(center: r.center, radius: r.longestSide / 2 + 8)
    : r.inflate(8);

/// Pinta la pantalla oscura con un hueco (círculo o rectángulo redondeado).
class _Velo extends CustomPainter {
  _Velo({required this.hueco, required this.color});

  final Rect? hueco;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final todo = Path()..addRect(Offset.zero & size);
    if (hueco != null) {
      final r = _resaltado(hueco!);
      todo.addRRect(
        RRect.fromRectAndRadius(
          r,
          Radius.circular(_esCircular(hueco!) ? r.width / 2 : Radios.m),
        ),
      );
      todo.fillType = PathFillType.evenOdd;
    }
    canvas.drawPath(todo, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Velo anterior) =>
      anterior.hueco != hueco || anterior.color != color;
}

/// Aro ámbar alrededor del botón señalado.
class _Aro extends StatelessWidget {
  const _Aro({required this.circular});

  final bool circular;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const Key('tour_aro'),
    decoration: BoxDecoration(
      shape: circular ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: circular ? null : BorderRadius.circular(Radios.m),
      border: Border.all(color: PaletaZonalia.ambar, width: 3),
    ),
  );
}

/// Burbuja del paso: se pone abajo del botón si cabe, si no arriba; sin botón, al
/// centro.
/// Alto mínimo que necesita la burbuja junto al botón.
const double _altoMinimo = 240;

class _Burbuja extends StatelessWidget {
  const _Burbuja({
    super.key,
    required this.paso,
    required this.numero,
    required this.total,
    required this.hueco,
    required this.pantalla,
    required this.onAnterior,
    required this.onSiguiente,
    required this.onSaltar,
    this.accionFinal,
  });

  final PasoTour paso;
  final int numero;
  final int total;
  final Rect? hueco;
  final Rect pantalla;
  final VoidCallback? onAnterior;
  final VoidCallback onSiguiente;
  final VoidCallback onSaltar;
  final (String, VoidCallback)? accionFinal;

  @override
  Widget build(BuildContext context) {
    final ancho = (pantalla.width - 32).clamp(0.0, 400.0);
    final tarjeta = _contenido(context, ancho);
    final duracion = Movimiento.duracion(context, Duracion.media);
    if (hueco == null) {
      return Center(child: tarjeta);
    }
    final r = _resaltado(hueco!);
    final abajo = pantalla.bottom - r.bottom;
    final arriba = r.top - pantalla.top;
    // Si el botón es muy grande (una lista entera) no cabe a los lados: la
    // burbuja va abajo, encima de la lista.
    if (abajo < _altoMinimo && arriba < _altoMinimo) {
      return Positioned(
        left: (pantalla.width - ancho) / 2,
        bottom: 16,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: pantalla.height * 0.6),
          child: tarjeta,
        ),
      );
    }
    final izquierda = (r.center.dx - ancho / 2).clamp(
      16.0,
      (pantalla.width - ancho - 16).clamp(16.0, double.infinity),
    );
    return AnimatedPositioned(
      duration: duracion,
      curve: Duracion.curva,
      left: izquierda,
      top: abajo >= arriba ? r.bottom + 12 : null,
      bottom: abajo >= arriba ? null : pantalla.height - r.top + 12,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: (abajo >= arriba ? abajo : arriba) - 24,
        ),
        child: tarjeta,
      ),
    );
  }

  Widget _contenido(BuildContext context, double ancho) {
    final tema = Theme.of(context);
    final ultimo = numero == total;
    return Semantics(
      liveRegion: true,
      namesRoute: true,
      scopesRoute: true,
      explicitChildNodes: true,
      label: 'Paso $numero de $total: ${paso.titulo}',
      child: AnimatedSwitcher(
        duration: Movimiento.duracion(context, Duracion.corta),
        child: Container(
          key: ValueKey(numero),
          decoration: BoxDecoration(
            color: tema.colorScheme.surface,
            borderRadius: BorderRadius.circular(Radios.xl),
            boxShadow: Sombra.elevada(tema.brightness),
          ),
          child: SizedBox(
            width: ancho,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // El texto se desplaza si no cabe; los botones siempre se ven.
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      Espacio.l,
                      Espacio.l,
                      Espacio.l,
                      0,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor: paso.color.withValues(
                                alpha: 0.14,
                              ),
                              child: Icon(paso.icono, color: paso.color),
                            ),
                            const SizedBox(width: Espacio.m),
                            Expanded(
                              child: Text(
                                paso.titulo,
                                style: tema.textTheme.titleLarge,
                              ),
                            ),
                          ],
                        ),
                        if (paso.donde != null) ...[
                          const SizedBox(height: Espacio.s),
                          Chip(
                            key: const Key('tour_donde'),
                            avatar: Icon(
                              Icons.place_rounded,
                              size: 18,
                              color: paso.color,
                            ),
                            label: Text(paso.donde!),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                        const SizedBox(height: Espacio.s),
                        Text(paso.texto, style: tema.textTheme.bodyMedium),
                        for (final d in paso.detalles)
                          Padding(
                            padding: const EdgeInsets.only(top: Espacio.s),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(d.icono, size: 18, color: paso.color),
                                const SizedBox(width: Espacio.s),
                                Expanded(
                                  child: Text(
                                    d.texto,
                                    style: tema.textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Espacio.l,
                    Espacio.m,
                    Espacio.l,
                    Espacio.l,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          key: const Key('tour_avance'),
                          value: numero / total,
                          minHeight: 6,
                          color: paso.color,
                          backgroundColor: paso.color.withValues(alpha: 0.14),
                        ),
                      ),
                      const SizedBox(height: Espacio.s),
                      Row(
                        children: [
                          Text(
                            'Paso $numero de $total',
                            key: const Key('tour_paso'),
                            style: tema.textTheme.bodySmall,
                          ),
                          const Spacer(),
                          TextButton(
                            key: const Key('tour_saltar'),
                            onPressed: onSaltar,
                            child: const Text('Saltar'),
                          ),
                        ],
                      ),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: Espacio.s,
                        runSpacing: Espacio.s,
                        children: [
                          if (onAnterior != null)
                            OutlinedButton(
                              key: const Key('tour_anterior'),
                              onPressed: onAnterior,
                              child: const Text('Anterior'),
                            ),
                          if (accionFinal != null)
                            OutlinedButton.icon(
                              key: const Key('tour_completo'),
                              icon: const Icon(Icons.school_rounded),
                              onPressed: () {
                                Navigator.of(context).pop();
                                accionFinal!.$2();
                              },
                              label: Text(accionFinal!.$1),
                            ),
                          FilledButton(
                            key: const Key('tour_siguiente'),
                            onPressed: onSiguiente,
                            child: Text(ultimo ? 'Terminar' : 'Siguiente'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
