import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/lugar_vigilado.dart';
import '../services/lugares_vigilados_service.dart';
import '../theme/app_colors.dart';
import '../widgets/alerta_expandida.dart';
import '../widgets/botones/boton_verde.dart';
import '../widgets/botones/campo_formulario.dart';

class LugaresVigiladosScreen extends StatelessWidget {
  const LugaresVigiladosScreen({
    super.key,
    required this.servicio,
    required this.centroInicial,
    required this.onVerMapa,
  });

  final LugaresVigiladosService servicio;
  final LatLng? centroInicial;
  final ValueChanged<LatLng> onVerMapa;

  Future<void> _agregar(BuildContext context) async {
    final lugar = await Navigator.of(context).push<LugarVigilado>(
      MaterialPageRoute(
        builder: (_) => SeleccionarLugarScreen(centroInicial: centroInicial),
      ),
    );
    if (lugar == null || !context.mounted) return;
    await _guardarCambio(context, () => servicio.agregar(lugar));
  }

  Future<void> _guardarCambio(
    BuildContext context,
    Future<void> Function() cambio,
  ) async {
    try {
      await cambio();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo guardar el cambio.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondoOscuro,
      appBar: AppBar(
        backgroundColor: AppColors.fondoNormal,
        foregroundColor: AppColors.textoMasClaro,
        elevation: 0,
        title: const Text(
          'Lugares vigilados',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: ListaLugaresVigilados(
          servicio: servicio,
          onVerMapa: onVerMapa,
          onEliminar: (lugar) =>
              _guardarCambio(context, () => servicio.eliminar(lugar)),
        ),
      ),
      floatingActionButton: ListenableBuilder(
        listenable: servicio,
        builder: (context, _) => FloatingActionButton.extended(
          backgroundColor: AppColors.contenedorRojo,
          foregroundColor: AppColors.textoMasClaro,
          onPressed:
              servicio.cargando || servicio.errorCarga || servicio.guardando
              ? null
              : () => _agregar(context),
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('Agregar lugar'),
        ),
      ),
    );
  }
}

class ListaLugaresVigilados extends StatelessWidget {
  const ListaLugaresVigilados({
    super.key,
    required this.servicio,
    this.onVerMapa,
    this.onEliminar,
  });

  final LugaresVigiladosService servicio;
  final ValueChanged<LatLng>? onVerMapa;
  final ValueChanged<LugarVigilado>? onEliminar;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: servicio,
      builder: (context, _) {
        if (servicio.cargando) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.textoRojo),
          );
        }
        if (servicio.errorCarga) {
          return Center(
            child: TextButton(
              onPressed: servicio.cargar,
              style: TextButton.styleFrom(foregroundColor: AppColors.textoRojo),
              child: const Text(
                'No se pudieron cargar los lugares. Reintentar',
              ),
            ),
          );
        }
        if (servicio.lugares.isEmpty) {
          return const Center(
            child: Text(
              'Todavía no hay lugares guardados.',
              style: TextStyle(color: AppColors.textoClaro),
            ),
          );
        }
        return ListView.builder(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            onEliminar == null ? 12 : 88,
          ),
          itemCount: servicio.lugares.length,
          itemBuilder: (context, index) {
            final lugar = servicio.lugares[index];
            final afectado = servicio.alertasDe(lugar).isNotEmpty;
            return Card(
              color: AppColors.fondoNormal,
              elevation: 0,
              child: ListTile(
                textColor: AppColors.textoMasClaro,
                subtitleTextStyle: const TextStyle(color: AppColors.textoClaro),
                leading: Icon(
                  afectado ? Icons.warning_amber : Icons.location_on_outlined,
                  color: afectado ? AppColors.textoRojo : AppColors.textoAzul,
                ),
                title: Text(lugar.nombre),
                subtitle: Text(
                  !servicio.alertasDisponibles
                      ? 'Estado sin verificar'
                      : afectado
                      ? 'Dentro de una zona de alerta'
                      : 'Sin alertas activas',
                ),
                onTap: afectado
                    ? () => mostrarAlertasDelLugar(
                        context,
                        servicio,
                        lugar,
                        onAbrirMapa: onVerMapa == null
                            ? null
                            : (ubicacion, _) => onVerMapa!(ubicacion),
                      )
                    : onVerMapa == null
                    ? null
                    : () => onVerMapa!(lugar.ubicacion),
                trailing: onEliminar == null
                    ? null
                    : IconButton(
                        tooltip: 'Eliminar ${lugar.nombre}',
                        onPressed: servicio.guardando
                            ? null
                            : () async {
                                final confirmar = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    backgroundColor: AppColors.fondoNormal,
                                    titleTextStyle: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          color: AppColors.textoMasClaro,
                                        ),
                                    title: Text('¿Eliminar ${lugar.nombre}?'),
                                    actions: [
                                      TextButton(
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppColors.textoClaro,
                                        ),
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('Cancelar'),
                                      ),
                                      TextButton(
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppColors.textoRojo,
                                        ),
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Eliminar'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmar == true && context.mounted) {
                                  onEliminar!(lugar);
                                }
                              },
                        color: AppColors.textoRojo,
                        icon: const Icon(Icons.delete_outline),
                      ),
              ),
            );
          },
        );
      },
    );
  }
}

class SeleccionarLugarScreen extends StatefulWidget {
  const SeleccionarLugarScreen({super.key, this.centroInicial});

  final LatLng? centroInicial;

  @override
  State<SeleccionarLugarScreen> createState() => _SeleccionarLugarScreenState();
}

class _SeleccionarLugarScreenState extends State<SeleccionarLugarScreen> {
  final _formulario = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  LatLng? _punto;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final punto = _punto;
    return Scaffold(
      backgroundColor: AppColors.fondoOscuro,
      appBar: AppBar(
        backgroundColor: AppColors.fondoNormal,
        foregroundColor: AppColors.textoMasClaro,
        elevation: 0,
        title: const Text(
          'Agregar lugar vigilado',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              options: MapOptions(
                initialCenter:
                    widget.centroInicial ?? const LatLng(-34.6037, -58.3816),
                initialZoom: widget.centroInicial == null ? 11 : 14.5,
                onTap: (_, coordenadas) {
                  FocusScope.of(context).unfocus();
                  setState(() => _punto = coordenadas);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.unaj.desastres_naturales',
                ),
                if (punto != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: punto,
                        child: const Icon(
                          Icons.location_pin,
                          color: AppColors.colorApp,
                          size: 38,
                        ),
                      ),
                    ],
                  ),
                const SimpleAttributionWidget(
                  source: Text('© OpenStreetMap contributors'),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formulario,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      style: const TextStyle(color: AppColors.textoClaro),
                      punto == null
                          ? 'Tocá el mapa para elegir un punto.'
                          : '${punto.latitude.toStringAsFixed(5)}, ${punto.longitude.toStringAsFixed(5)}',
                    ),
                    CampoFormulario(
                      controller: _nombre,
                      maxLength: 50,
                      etiqueta: 'Nombre del lugar',
                      icono: Icons.bookmark_border,
                      validator: (texto) =>
                          texto == null || texto.trim().isEmpty
                          ? 'Ingresá un nombre.'
                          : null,
                    ),
                    BotonVerde(
                      texto: 'Guardar lugar',
                      onPressed: punto == null
                          ? null
                          : () {
                              if (!_formulario.currentState!.validate()) return;
                              Navigator.pop(
                                context,
                                LugarVigilado(
                                  nombre: _nombre.text.trim(),
                                  ubicacion: punto,
                                ),
                              );
                            },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> mostrarAlertasDelLugar(
  BuildContext context,
  LugaresVigiladosService servicio,
  LugarVigilado lugar, {
  void Function(LatLng, double)? onAbrirMapa,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: AppColors.fondoOscuro,
  builder: (context) => FractionallySizedBox(
    heightFactor: 0.85,
    child: SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: servicio,
        builder: (context, _) {
          final alertas = servicio.alertasDe(lugar);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text(
                lugar.nombre,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: AppColors.textoMasClaro),
              ),
              const SizedBox(height: 12),
              if (alertas.isEmpty)
                Text(
                  servicio.alertasDisponibles
                      ? 'Sin alertas activas'
                      : 'Estado sin verificar',
                  style: const TextStyle(color: AppColors.textoClaro),
                ),
              for (final alerta in alertas)
                AlertaExpandida(
                  key: ValueKey(alerta.id),
                  alerta: alerta,
                  expandidaInicialmente: alertas.length == 1,
                  onAbrirMapa: onAbrirMapa == null
                      ? null
                      : (ubicacion, zoom) {
                          Navigator.pop(context);
                          onAbrirMapa(ubicacion, zoom);
                        },
                ),
            ],
          );
        },
      ),
    ),
  ),
);
