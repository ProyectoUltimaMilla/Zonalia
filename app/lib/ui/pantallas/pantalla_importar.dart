import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_manifiestos.dart';
import '../../core/modelos/manifiesto.dart';
import '../animacion/animacion.dart';
import '../componentes/componentes.dart';
import '../tema/tema_zonalia.dart';
import '../tour/marcas_tour.dart';

/// Un archivo elegido: su nombre y su contenido.
typedef ArchivoElegido = ({String nombre, List<int> bytes});

/// Abre el selector de archivos del sistema (escritorio, web y Android) y deja
/// elegir solo .csv o .json. Regresa null si la persona cancela.
Future<ArchivoElegido?> elegirManifiesto() async {
  final archivo = await FilePicker.pickFile(
    dialogTitle: 'Manifiesto del día',
    type: FileType.custom,
    allowedExtensions: const ['csv', 'json'],
  );
  if (archivo == null) return null;
  return (nombre: archivo.name, bytes: await archivo.readAsBytes());
}

/// Importar el manifiesto del día (#42): el supervisor elige el archivo, la API
/// (#30) lo limpia y clasifica por zona, y aquí se ven guardados y rechazados.
class PantallaImportar extends StatefulWidget {
  const PantallaImportar({super.key, this.elegir = elegirManifiesto});

  /// En las pruebas se cambia por una función que regresa un archivo fijo.
  final Future<ArchivoElegido?> Function() elegir;

  @override
  State<PantallaImportar> createState() => _PantallaImportarState();
}

class _PantallaImportarState extends State<PantallaImportar> {
  late final ServicioManifiestos _servicio = ServicioManifiestos(
    context.read<ClienteApi>(),
  );
  bool _subiendo = false;
  String? _nombre;
  ResultadoManifiesto? _resultado;
  String? _error;

  Future<void> _importar() async {
    final archivo = await widget.elegir();
    if (archivo == null || !mounted) return;
    setState(() {
      _subiendo = true;
      _nombre = archivo.nombre;
      _resultado = null;
      _error = null;
    });
    try {
      final resultado = await _servicio.importar(archivo.bytes, archivo.nombre);
      if (mounted) setState(() => _resultado = resultado);
    } on ErrorApi catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _subiendo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final resultado = _resultado;
    final tema = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(Espacio.l),
      children: [
        // Zona grande para elegir el archivo (se toca toda).
        MarcaTour(
          MarcasTour.manifiestoElegir,
          child: Aparecer(
            child: _ZonaArchivo(
              subiendo: _subiendo,
              nombre: _nombre,
              onElegir: _importar,
              // Con resultado a la vista, la zona se encoge para dejar lugar.
              compacta: resultado != null || _error != null,
            ),
          ),
        ),
        if (_subiendo) ...[
          const SizedBox(height: Espacio.l),
          const ClipRRect(
            borderRadius: BorderRadius.all(Radius.circular(Radios.s)),
            child: LinearProgressIndicator(
              key: Key('subiendo_manifiesto'),
              minHeight: 6,
            ),
          ),
        ],
        if (_error != null)
          _Aviso(
            key: const Key('error_manifiesto'),
            texto: _error!,
            error: true,
          ),
        if (resultado != null) ..._resumen(context, resultado),
        if (resultado == null && _error == null && !_subiendo) ...[
          const SizedBox(height: Espacio.xl),
          Text('Cómo funciona', style: tema.textTheme.titleMedium),
          const SizedBox(height: Espacio.s),
          const _Consejo(
            Icons.description_rounded,
            'Un archivo .csv o .json de hasta 2 MB con las guías del día.',
          ),
          const _Consejo(
            Icons.alt_route_rounded,
            'Cada paquete cae solo en su zona por colonia y código postal.',
          ),
          const _Consejo(
            Icons.replay_rounded,
            'Si hay rechazados, corrígelos y vuelve a subir: no se duplican.',
          ),
        ],
      ],
    );
  }

  List<Widget> _resumen(BuildContext context, ResultadoManifiesto r) {
    final texto = Theme.of(context).textTheme;
    return [
      if (r.error != null)
        _Aviso(key: const Key('error_manifiesto'), texto: r.error!, error: true)
      else
        _Aviso(
          key: const Key('resumen_manifiesto'),
          texto: r.guardados == 1
              ? 'Se guardó 1 paquete.'
              : 'Se guardaron ${r.guardados} paquetes.',
        ),
      if (r.duplicadosEnArchivo > 0) ...[
        const SizedBox(height: Espacio.s),
        Text(
          '${r.duplicadosEnArchivo} guías venían repetidas en el archivo; '
          'se guardó solo la primera.',
        ),
      ],
      if (r.error == null) ...[
        const SizedBox(height: Espacio.l),
        Wrap(
          spacing: Espacio.m,
          runSpacing: Espacio.m,
          children: [
            _Cifra(
              Icons.check_circle_rounded,
              PaletaZonalia.entregado,
              r.guardados,
              'guardados',
            ),
            _Cifra(
              Icons.cancel_rounded,
              PaletaZonalia.fallido,
              r.rechazados.length,
              'rechazados',
            ),
            if (r.duplicadosEnArchivo > 0)
              _Cifra(
                Icons.copy_all_rounded,
                PaletaZonalia.pendiente,
                r.duplicadosEnArchivo,
                'repetidos',
              ),
          ],
        ),
      ],
      const SizedBox(height: Espacio.l),
      Text(
        r.rechazados.isEmpty
            ? 'Sin rechazados.'
            : 'Rechazados (${r.rechazados.length}): corrígelos en el archivo '
                  'y vuelve a subir solo esas filas.',
        style: texto.titleMedium,
      ),
      for (final (i, fila) in r.rechazados.indexed)
        Aparecer(
          indice: i,
          child: ListTile(
            dense: true,
            leading: const Icon(
              Icons.error_outline_rounded,
              color: PaletaZonalia.fallido,
            ),
            title: Text(fila.guia.isEmpty ? 'Sin guía' : fila.guia),
            subtitle: Text(fila.motivo),
          ),
        ),
    ];
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({super.key, required this.texto, this.error = false});

  final String texto;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: Espacio.l),
      child: Aparecer(
        child: Container(
          padding: const EdgeInsets.all(Espacio.l),
          decoration: BoxDecoration(
            color: error
                ? colores.errorContainer
                : PaletaZonalia.entregado.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(Radios.l),
          ),
          child: Row(
            children: [
              Icon(
                error ? Icons.error_outline_rounded : Icons.task_alt_rounded,
                color: error
                    ? colores.onErrorContainer
                    : PaletaZonalia.entregado,
              ),
              const SizedBox(width: Espacio.m),
              Expanded(child: Text(texto)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Zona grande con borde punteado: se toca para elegir el archivo del manifiesto.
class _ZonaArchivo extends StatelessWidget {
  const _ZonaArchivo({
    required this.subiendo,
    required this.nombre,
    required this.onElegir,
    this.compacta = false,
  });

  final bool subiendo;
  final String? nombre;
  final VoidCallback onElegir;
  final bool compacta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final color = tema.colorScheme.primary;
    final boton = FilledButton.icon(
      key: const Key('boton_elegir_manifiesto'),
      onPressed: subiendo ? null : onElegir,
      icon: subiendo
          ? const SizedBox(width: 36, child: PuntosDeCarga())
          : const Icon(Icons.attach_file_rounded),
      label: Text(
        subiendo
            ? 'Subiendo…'
            : compacta
            ? 'Elegir otro'
            : 'Elegir archivo',
      ),
    );
    if (compacta) {
      return TarjetaZonalia(
        child: Row(
          children: [
            Icon(Icons.description_rounded, color: color),
            const SizedBox(width: Espacio.m),
            Expanded(
              child: Text(
                nombre == null ? 'Manifiesto del día' : 'Archivo: $nombre',
                style: tema.textTheme.titleSmall,
              ),
            ),
            boton,
          ],
        ),
      );
    }
    return Material(
      color: tema.colorScheme.primaryContainer.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(Radios.xl),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radios.xl),
        onTap: subiendo ? null : onElegir,
        child: CustomPaint(
          painter: _BordePunteado(color.withValues(alpha: 0.5)),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Espacio.xl,
              vertical: Espacio.xxl,
            ),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: tema.colorScheme.surface,
                    shape: BoxShape.circle,
                    boxShadow: Sombra.suave(tema.brightness),
                  ),
                  child: Icon(
                    Icons.cloud_upload_rounded,
                    size: 36,
                    color: color,
                  ),
                ),
                const SizedBox(height: Espacio.l),
                Text(
                  'Manifiesto del día',
                  style: tema.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Espacio.xs),
                Text(
                  '.csv o .json · hasta 2 MB',
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: Espacio.l),
                boton,
                if (nombre != null) ...[
                  const SizedBox(height: Espacio.m),
                  Chip(
                    avatar: const Icon(Icons.description_rounded, size: 18),
                    label: Text('Archivo: $nombre'),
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

class _BordePunteado extends CustomPainter {
  _BordePunteado(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pincel = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final borde = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          const Radius.circular(Radios.xl),
        ),
      );
    for (final parte in borde.computeMetrics()) {
      for (var d = 0.0; d < parte.length; d += 14) {
        canvas.drawPath(parte.extractPath(d, d + 8), pincel);
      }
    }
  }

  @override
  bool shouldRepaint(_BordePunteado anterior) => anterior.color != color;
}

/// Una cifra del resumen con su ícono y color (guardados, rechazados, repetidos).
class _Cifra extends StatelessWidget {
  const _Cifra(this.icono, this.color, this.valor, this.texto);

  final IconData icono;
  final Color color;
  final int valor;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return SizedBox(
      width: 150,
      child: TarjetaZonalia(
        child: Row(
          children: [
            Icon(icono, color: color),
            const SizedBox(width: Espacio.s),
            NumeroAnimado(
              valor,
              style: tema.textTheme.headlineSmall?.copyWith(color: color),
            ),
            const SizedBox(width: Espacio.xs),
            Flexible(child: Text(texto, style: tema.textTheme.bodySmall)),
          ],
        ),
      ),
    );
  }
}

/// Renglón de "Cómo funciona".
class _Consejo extends StatelessWidget {
  const _Consejo(this.icono, this.texto);

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Espacio.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: Espacio.m),
        Expanded(child: Text(texto)),
      ],
    ),
  );
}
