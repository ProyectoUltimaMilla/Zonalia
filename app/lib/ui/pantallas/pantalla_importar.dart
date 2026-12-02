import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/servicio_manifiestos.dart';
import '../../core/modelos/manifiesto.dart';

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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Sube el manifiesto del día en .csv o .json (hasta 2 MB). Cada '
          'paquete se clasifica en su zona por colonia y código postal.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            key: const Key('boton_elegir_manifiesto'),
            onPressed: _subiendo ? null : _importar,
            icon: const Icon(Icons.upload_file),
            label: const Text('Elegir archivo'),
          ),
        ),
        if (_nombre != null) ...[
          const SizedBox(height: 8),
          Text('Archivo: $_nombre'),
        ],
        if (_subiendo) ...[
          const SizedBox(height: 16),
          const LinearProgressIndicator(key: Key('subiendo_manifiesto')),
        ],
        if (_error != null)
          _Aviso(
            key: const Key('error_manifiesto'),
            texto: _error!,
            error: true,
          ),
        if (resultado != null) ..._resumen(context, resultado),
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
      if (r.duplicadosEnArchivo > 0)
        Text(
          '${r.duplicadosEnArchivo} guías venían repetidas en el archivo; '
          'se guardó solo la primera.',
        ),
      const SizedBox(height: 16),
      Text(
        r.rechazados.isEmpty
            ? 'Sin rechazados.'
            : 'Rechazados (${r.rechazados.length}): corrígelos en el archivo '
                  'y vuelve a subir solo esas filas.',
        style: texto.titleMedium,
      ),
      for (final fila in r.rechazados)
        ListTile(
          dense: true,
          leading: const Icon(Icons.error_outline),
          title: Text(fila.guia.isEmpty ? 'Sin guía' : fila.guia),
          subtitle: Text(fila.motivo),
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
    return Card(
      margin: const EdgeInsets.only(top: 16),
      color: error ? colores.errorContainer : colores.secondaryContainer,
      child: Padding(padding: const EdgeInsets.all(12), child: Text(texto)),
    );
  }
}
