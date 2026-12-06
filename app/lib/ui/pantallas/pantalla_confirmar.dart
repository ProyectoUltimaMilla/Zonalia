import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_ruta.dart';
import '../../core/clave.dart';
import '../../core/dispositivo/foto.dart';
import '../../core/dispositivo/ubicacion.dart';
import '../../core/modelos/parada.dart';
import '../../estado/cola_confirmaciones.dart';
import '../../estado/ruta_del_dia.dart';
import '../animacion/animacion.dart';
import '../componentes/componentes.dart';
import '../tema/tema_zonalia.dart';
import '../tour/ayuda_pantalla.dart';
import '../tour/marcas_tour.dart';
import '../tour/tour_guiado.dart';

/// Motivos de una entrega fallida que el repartidor elige con un toque.
const motivosFallo = [
  'Nadie en casa',
  'Dirección incorrecta o incompleta',
  'El destinatario lo rechazó',
  'Zona insegura o sin acceso',
];

/// Confirmación de una entrega (#35): foto, ubicación y, si falló, el motivo.
///
/// Versión 1.2: al confirmar una entrega sale un círculo verde que rebota y una
/// palomita que se dibuja, sobre el degradado verde que se mueve.
class PantallaConfirmar extends StatefulWidget {
  const PantallaConfirmar({
    super.key,
    required this.parada,
    required this.resultado,
  });

  final Parada parada;

  /// 'entregado' o 'fallido'.
  final String resultado;

  @override
  State<PantallaConfirmar> createState() => _PantallaConfirmarState();
}

class _PantallaConfirmarState extends State<PantallaConfirmar> {
  /// Se crea una vez por pantalla: si se reintenta el envío, la API ve la misma
  /// clave y no guarda la entrega dos veces.
  final String _clave = nuevaClave();
  final _formulario = GlobalKey<FormState>();
  final _latitud = TextEditingController();
  final _longitud = TextEditingController();
  final _motivoOtro = TextEditingController();

  FotoTomada? _foto;
  String? _motivo;
  String? _avisoUbicacion;
  bool _buscandoUbicacion = false;
  bool _enviando = false;
  String? _error;

  bool get _esEntrega => widget.resultado == 'entregado';

  @override
  void initState() {
    super.initState();
    _buscarUbicacion();
  }

  @override
  void dispose() {
    _latitud.dispose();
    _longitud.dispose();
    _motivoOtro.dispose();
    super.dispose();
  }

  Future<void> _buscarUbicacion() async {
    setState(() {
      _buscandoUbicacion = true;
      _avisoUbicacion = null;
    });
    try {
      final ubicacion = await context.read<ServicioUbicacion>().obtener();
      _latitud.text = ubicacion.latitud.toStringAsFixed(6);
      _longitud.text = ubicacion.longitud.toStringAsFixed(6);
    } on ErrorUbicacion catch (e) {
      _avisoUbicacion = e.mensaje;
    } finally {
      if (mounted) setState(() => _buscandoUbicacion = false);
    }
  }

  Future<void> _tomarFoto() async {
    final foto = await context.read<ServicioFoto>().tomar();
    if (foto != null && mounted) setState(() => _foto = foto);
  }

  Future<void> _enviar() async {
    if (!_formulario.currentState!.validate()) return;
    if (_esEntrega && _foto == null) {
      setState(() => _error = 'Falta la foto de evidencia.');
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    final ruta = context.read<RutaDelDia>();
    final cola = context.read<ColaConfirmaciones>();
    final navegador = Navigator.of(context);
    final avisos = ScaffoldMessenger.of(context);
    try {
      // La cola (#41) la guarda en el teléfono antes de mandarla: sin señal no se pierde.
      final envio = await cola.confirmar(
        Confirmacion(
          parada: widget.parada,
          resultado: widget.resultado,
          clave: _clave,
          foto: _foto?.bytes,
          nombreFoto: _foto?.nombre ?? 'evidencia.jpg',
          motivo: _motivo == 'Otro' ? _motivoOtro.text : _motivo,
          latitud: double.tryParse(_latitud.text),
          longitud: double.tryParse(_longitud.text),
        ),
      );
      ruta.marcar(widget.parada, widget.resultado);
      if (envio == Envio.enviada && _esEntrega && mounted) {
        await mostrarEntregaConfirmada(context, widget.parada.destinatario);
      }
      avisos.showSnackBar(
        SnackBar(
          content: Text(switch (envio) {
            Envio.repetida => 'Esta confirmación ya estaba guardada.',
            Envio.enCola =>
              'Sin conexión: quedó guardada en el teléfono y se manda sola '
                  'cuando vuelva la señal.',
            Envio.enviada =>
              _esEntrega
                  ? 'Entrega confirmada.'
                  : 'Entrega fallida registrada.',
          }),
        ),
      );
      navegador.popUntil((r) => r.isFirst);
    } on ErrorApi catch (e) {
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_esEntrega ? 'Confirmar entrega' : 'No se pudo entregar'),
        actions: [
          BotonAyuda(
            pantalla: _esEntrega
                ? AyudaPantalla.confirmar
                : AyudaPantalla.noSePudo,
          ),
        ],
      ),
      body: Form(
        key: _formulario,
        child: ListView(
          padding: const EdgeInsets.all(Espacio.l),
          children: [
            TarjetaZonalia(
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor:
                        (_esEntrega
                                ? PaletaZonalia.entregado
                                : PaletaZonalia.fallido)
                            .withValues(alpha: 0.14),
                    child: Icon(
                      _esEntrega
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      color: _esEntrega
                          ? PaletaZonalia.entregado
                          : PaletaZonalia.fallido,
                    ),
                  ),
                  const SizedBox(width: Espacio.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.parada.destinatario,
                          style: tema.textTheme.titleLarge,
                        ),
                        Text(widget.parada.direccion),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Espacio.xl),
            if (_esEntrega)
              MarcaTour(
                MarcasInternas.confirmarFoto,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _seccionFoto(tema),
                ),
              ),
            if (!_esEntrega)
              MarcaTour(
                MarcasInternas.confirmarMotivo,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _seccionMotivo(),
                ),
              ),
            const SizedBox(height: Espacio.xl),
            MarcaTour(
              MarcasInternas.confirmarUbicacion,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _seccionUbicacion(tema),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(
                _error!,
                key: const Key('error_confirmar'),
                style: TextStyle(color: tema.colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            MarcaTour(
              MarcasInternas.confirmarEnviar,
              child: BotonPrincipal(
                key: const Key('boton_enviar'),
                texto: 'Enviar',
                icono: Icons.send_rounded,
                cargando: _enviando,
                color: _esEntrega ? PaletaZonalia.entregado : null,
                onPressed: _enviar,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _seccionFoto(ThemeData tema) => [
    Text('Foto de evidencia', style: tema.textTheme.titleMedium),
    const SizedBox(height: 8),
    if (_foto != null)
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          Uint8List.fromList(_foto!.bytes),
          key: const Key('vista_foto'),
          height: 220,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox(
            height: 80,
            child: Center(child: Text('Foto lista')),
          ),
        ),
      ),
    const SizedBox(height: 8),
    OutlinedButton.icon(
      key: const Key('boton_foto'),
      onPressed: _enviando ? null : _tomarFoto,
      icon: const Icon(Icons.photo_camera_rounded),
      label: Text(_foto == null ? 'Tomar foto' : 'Tomar otra'),
    ),
  ];

  List<Widget> _seccionMotivo() => [
    DropdownButtonFormField<String>(
      key: const Key('campo_motivo'),
      initialValue: _motivo,
      decoration: const InputDecoration(
        labelText: 'Motivo',
        border: OutlineInputBorder(),
      ),
      items: [
        for (final m in [...motivosFallo, 'Otro'])
          DropdownMenuItem(value: m, child: Text(m)),
      ],
      onChanged: (valor) => setState(() => _motivo = valor),
      validator: (valor) => valor == null ? 'Elige el motivo' : null,
    ),
    if (_motivo == 'Otro') ...[
      const SizedBox(height: 12),
      TextFormField(
        key: const Key('campo_motivo_otro'),
        controller: _motivoOtro,
        maxLength: 200,
        decoration: const InputDecoration(
          labelText: 'Escribe el motivo',
          border: OutlineInputBorder(),
        ),
        validator: (valor) =>
            (valor ?? '').trim().isEmpty ? 'Escribe el motivo' : null,
      ),
    ],
  ];

  List<Widget> _seccionUbicacion(ThemeData tema) => [
    Row(
      children: [
        Expanded(child: Text('Ubicación', style: tema.textTheme.titleMedium)),
        if (_buscandoUbicacion)
          PuntosDeCarga(color: tema.colorScheme.primary)
        else
          TextButton.icon(
            onPressed: _buscarUbicacion,
            icon: const Icon(Icons.my_location_rounded, size: 18),
            label: const Text('Volver a leer'),
          ),
      ],
    ),
    if (_avisoUbicacion != null)
      Text(
        _avisoUbicacion!,
        key: const Key('aviso_ubicacion'),
        style: TextStyle(color: tema.colorScheme.error),
      ),
    const SizedBox(height: 8),
    Row(
      children: [
        Expanded(
          child: _CampoCoordenada(
            llave: 'campo_latitud',
            controlador: _latitud,
            etiqueta: 'Latitud',
            limite: 90,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _CampoCoordenada(
            llave: 'campo_longitud',
            controlador: _longitud,
            etiqueta: 'Longitud',
            limite: 180,
          ),
        ),
      ],
    ),
  ];
}

/// Pantalla de "Entrega confirmada": degradado verde que se mueve, círculo que rebota
/// y palomita que se dibuja. Se cierra sola en menos de 2 segundos (o al tocarla).
Future<void> mostrarEntregaConfirmada(
  BuildContext context,
  String destinatario,
) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: false,
  transitionDuration: Movimiento.duracion(context, Duracion.media),
  pageBuilder: (_, _, _) => _EntregaConfirmada(destinatario),
  transitionBuilder: (_, animacion, _, hijo) => FadeTransition(
    opacity: animacion,
    child: ScaleTransition(
      scale: Tween(begin: 1.06, end: 1.0).animate(animacion),
      child: hijo,
    ),
  ),
);

class _EntregaConfirmada extends StatefulWidget {
  const _EntregaConfirmada(this.destinatario);

  final String destinatario;

  @override
  State<_EntregaConfirmada> createState() => _EntregaConfirmadaState();
}

class _EntregaConfirmadaState extends State<_EntregaConfirmada>
    with SingleTickerProviderStateMixin {
  /// Cuánto se queda en pantalla. Es una animación (no un temporizador): avanza
  /// cuadro por cuadro y al terminar se cierra.
  late final AnimationController _tiempo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );

  bool _cerrado = false;

  @override
  void initState() {
    super.initState();
    _tiempo.forward().whenComplete(_cerrar);
  }

  void _cerrar() {
    if (_cerrado || !mounted) return;
    _cerrado = true;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _tiempo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return GestureDetector(
      onTap: _cerrar,
      child: DegradadoVivo(
        key: const Key('entrega_confirmada'),
        colores: PaletaZonalia.degradadoExito,
        ciclo: const Duration(seconds: 6),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const PalomitaAnimada(tamano: 140, color: Colors.white24),
                const SizedBox(height: Espacio.xl),
                Text(
                  '¡Entregado!',
                  style: textos.headlineMedium?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: Espacio.s),
                Text(
                  widget.destinatario,
                  style: textos.titleMedium?.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Campo de una coordenada. Es opcional, pero si se escribe debe ser válida.
class _CampoCoordenada extends StatelessWidget {
  const _CampoCoordenada({
    required this.llave,
    required this.controlador,
    required this.etiqueta,
    required this.limite,
  });

  final String llave;
  final TextEditingController controlador;
  final String etiqueta;
  final double limite;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: Key(llave),
      controller: controlador,
      keyboardType: const TextInputType.numberWithOptions(
        signed: true,
        decimal: true,
      ),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[-0-9.]'))],
      decoration: InputDecoration(
        labelText: etiqueta,
        border: const OutlineInputBorder(),
      ),
      validator: (valor) => validarCoordenada(valor, limite),
    );
  }
}

String? validarCoordenada(String? valor, double limite) {
  final texto = (valor ?? '').trim();
  if (texto.isEmpty) return null;
  final numero = double.tryParse(texto);
  if (numero == null) return 'No es un número';
  if (numero.abs() > limite) return 'Fuera de rango';
  return null;
}
