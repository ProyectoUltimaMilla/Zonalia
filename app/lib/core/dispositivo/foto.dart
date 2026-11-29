import 'package:image_picker/image_picker.dart';

/// Foto de evidencia ya leída en memoria.
class FotoTomada {
  const FotoTomada(this.bytes, this.nombre);

  final List<int> bytes;
  final String nombre;
}

/// Toma la foto de evidencia. Las pruebas usan una versión falsa.
abstract class ServicioFoto {
  /// Regresa null si el repartidor cancela.
  Future<FotoTomada?> tomar();
}

/// En Android abre la cámara. En web y Windows no hay cámara para image_picker,
/// así que abre el selector de archivos (sirve para probar en la laptop).
class ServicioFotoDispositivo implements ServicioFoto {
  ServicioFotoDispositivo([ImagePicker? selector])
    : _selector = selector ?? ImagePicker();

  final ImagePicker _selector;

  @override
  Future<FotoTomada?> tomar() async {
    final origen = _selector.supportsImageSource(ImageSource.camera)
        ? ImageSource.camera
        : ImageSource.gallery;
    // 1600 px y calidad 80 dejan la foto muy por debajo del límite de 5 MB de la API.
    final archivo = await _selector.pickImage(
      source: origen,
      maxWidth: 1600,
      imageQuality: 80,
    );
    if (archivo == null) return null;
    return FotoTomada(await archivo.readAsBytes(), archivo.name);
  }
}
