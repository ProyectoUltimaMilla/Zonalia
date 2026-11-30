import 'package:geolocator/geolocator.dart';

class Ubicacion {
  const Ubicacion(this.latitud, this.longitud);

  final double latitud;
  final double longitud;
}

/// Error con un mensaje que se le muestra al repartidor tal cual.
class ErrorUbicacion implements Exception {
  const ErrorUbicacion(this.mensaje);

  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Obtiene la ubicación actual. Las pruebas usan una versión falsa.
abstract class ServicioUbicacion {
  Future<Ubicacion> obtener();
}

class ServicioUbicacionDispositivo implements ServicioUbicacion {
  @override
  Future<Ubicacion> obtener() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const ErrorUbicacion(
        'La ubicación del teléfono está apagada. Préndela o escríbela a mano.',
      );
    }
    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
    }
    if (permiso == LocationPermission.denied ||
        permiso == LocationPermission.deniedForever) {
      throw const ErrorUbicacion(
        'No diste permiso de ubicación. Puedes escribirla a mano o '
        'darlo en Ajustes > Apps > Zonalia.',
      );
    }
    try {
      final posicion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return Ubicacion(posicion.latitude, posicion.longitude);
    } on Exception {
      throw const ErrorUbicacion(
        'No se pudo obtener la ubicación. Intenta otra vez o escríbela a mano.',
      );
    }
  }
}
