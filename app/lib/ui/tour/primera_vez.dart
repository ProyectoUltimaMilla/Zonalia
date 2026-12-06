import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Recuerda si alguien ya vio el tutorial, por usuario y por rol, en el equipo
/// (shared_preferences). Así sale solo la primera vez; el botón ? lo repite siempre.
abstract final class PrimeraVez {
  static String clave(String? rol, String usuario) =>
      'zonalia_tour_visto_${rol ?? 'sin_rol'}_$usuario';

  /// Todavía no lo ha visto.
  static Future<bool> pendiente(String? rol, String usuario) async {
    final preferencias = await SharedPreferences.getInstance();
    return !(preferencias.getBool(clave(rol, usuario)) ?? false);
  }

  static Future<void> marcar(String? rol, String usuario) async {
    final preferencias = await SharedPreferences.getInstance();
    await preferencias.setBool(clave(rol, usuario), true);
  }
}

/// Id del usuario dentro del token (el campo "sub" del JWT). Solo se lee para
/// guardar la preferencia del tutorial; no se valida nada aquí (eso lo hace la API).
String usuarioDelToken(String? token) {
  final partes = (token ?? '').split('.');
  if (partes.length != 3) return 'sin_usuario';
  try {
    final datos = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(partes[1]))),
    );
    return datos is Map && datos['sub'] != null
        ? '${datos['sub']}'
        : 'sin_usuario';
  } on FormatException {
    return 'sin_usuario';
  }
}
