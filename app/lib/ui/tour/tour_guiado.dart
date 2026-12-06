import 'package:flutter/material.dart';

/// Un paso del tour: qué es y para qué sirve una parte de la app.
class PasoTour {
  const PasoTour(this.icono, this.titulo, this.texto);

  final IconData icono;
  final String titulo;
  final String texto;
}

/// Pasos del tour según el rol: cada quien solo ve lo que puede usar.
List<PasoTour> pasosPara(String? rol) => switch (rol) {
  'repartidor' => const [
    PasoTour(
      Icons.waving_hand_outlined,
      'Bienvenido a Zonalia',
      'Aquí ves los paquetes que te tocan hoy, en el orden de entrega.',
    ),
    PasoTour(
      Icons.play_arrow,
      'Inicia tu ruta',
      'Cuando salgas del centro de distribución, toca "Iniciar ruta". Tus '
          'paquetes pasan a "En ruta" (ámbar) y ya los puedes confirmar.',
    ),
    PasoTour(
      Icons.check_circle_outline,
      'Confirma cada entrega',
      'Toca el botón grande "Confirmar entrega" de la tarjeta. Se toma la '
          'foto y la ubicación como evidencia.',
    ),
    PasoTour(
      Icons.cloud_upload_outlined,
      'Sin señal no se pierde nada',
      'Si no hay datos, la confirmación se guarda en el teléfono y se envía '
          'sola cuando vuelve la señal.',
    ),
    PasoTour(
      Icons.map_outlined,
      'Tu recorrido',
      'El botón del mapa muestra la ruta que llevas, con cada entrega numerada '
          'en el orden en que la hiciste.',
    ),
  ],
  _ => [
    const PasoTour(
      Icons.waving_hand_outlined,
      'Bienvenido a Zonalia',
      'Desde aquí se organiza el reparto del día en las 5 zonas de '
          'Aguascalientes.',
    ),
    const PasoTour(
      Icons.home_outlined,
      'Inicio',
      'Los 4 números del día (entregados, en ruta, fallidos y por asignar) y '
          'el avance de cada zona. Se actualiza solo.',
    ),
    const PasoTour(
      Icons.upload_file_outlined,
      'Manifiesto',
      'Cada mañana se importa el manifiesto de J&T; cada paquete cae solo en '
          'su zona por el código postal.',
    ),
    const PasoTour(
      Icons.inventory_2_outlined,
      'Paquetes',
      'Asigna los paquetes de una zona a un repartidor.',
    ),
    const PasoTour(
      Icons.map_outlined,
      'Mapa y reportes',
      'Dónde se entregó cada paquete y cómo va cada zona.',
    ),
    if (rol == 'admin')
      const PasoTour(
        Icons.dns_outlined,
        'Nodos y usuarios',
        'En Inicio ves el estado de los 4 nodos; en Usuarios das de alta o '
            'revocas cuentas.',
      ),
  ],
};

/// Abre el tour guiado paso por paso.
Future<void> mostrarTour(BuildContext context, String? rol) => showDialog<void>(
  context: context,
  builder: (_) => _DialogoTour(pasosPara(rol)),
);

/// Botón "Ver tutorial" de la barra superior.
class BotonTutorial extends StatelessWidget {
  const BotonTutorial({super.key, required this.rol});

  final String? rol;

  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('boton_tutorial'),
    tooltip: 'Ver tutorial',
    icon: const Icon(Icons.help_outline),
    onPressed: () => mostrarTour(context, rol),
  );
}

class _DialogoTour extends StatefulWidget {
  const _DialogoTour(this.pasos);

  final List<PasoTour> pasos;

  @override
  State<_DialogoTour> createState() => _DialogoTourState();
}

class _DialogoTourState extends State<_DialogoTour> {
  int _actual = 0;

  @override
  Widget build(BuildContext context) {
    final paso = widget.pasos[_actual];
    final ultimo = _actual == widget.pasos.length - 1;
    final esquema = Theme.of(context).colorScheme;
    return AlertDialog(
      key: const Key('tour'),
      icon: CircleAvatar(
        radius: 32,
        backgroundColor: esquema.secondaryContainer,
        child: Icon(paso.icono, size: 32, color: esquema.onSecondaryContainer),
      ),
      title: Text(paso.titulo, textAlign: TextAlign.center),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(paso.texto, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Text(
              'Paso ${_actual + 1} de ${widget.pasos.length}',
              key: const Key('tour_paso'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Saltar'),
        ),
        if (_actual > 0)
          TextButton(
            onPressed: () => setState(() => _actual--),
            child: const Text('Anterior'),
          ),
        FilledButton(
          key: const Key('tour_siguiente'),
          onPressed: ultimo
              ? () => Navigator.of(context).pop()
              : () => setState(() => _actual++),
          child: Text(ultimo ? 'Terminar' : 'Siguiente'),
        ),
      ],
    );
  }
}
