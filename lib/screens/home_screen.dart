import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:desastres_naturales/screens/alertas_screen.dart';
import 'package:desastres_naturales/screens/historial_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/alerta.dart';
import '../models/usuario.dart';
import '../services/alerta_service.dart';
import '../services/location_service.dart';
import '../services/lugares_vigilados_service.dart';
import '../theme/app_colors.dart';
import '../widgets/banner_alertas.dart';
import '../widgets/botones/boton.dart';
import '../widgets/controles_mapa.dart';
import '../widgets/mapa_alertas.dart';
import 'perfil_screen.dart';
import 'lugares_vigilados_screen.dart';
import '../services/notificacion_service.dart';
import '../widgets/boton_activar_alertas.dart';

class HomeScreen extends StatefulWidget {
  final Usuario perfil;

  const HomeScreen({super.key, required this.perfil});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  final MapController _mapController = MapController();

  final AlertaService _alertaService = AlertaService();
  final LocationService _locationService = LocationService();

  late final LugaresVigiladosService _lugares;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _usuariosStream;

  LatLng? _miUbicacion;

  @override
  void initState() {
    super.initState();
    _lugares = LugaresVigiladosService(
      widget.perfil.uid,
      _alertaService.obtenerAlertas(),
    );
    _usuariosStream = FirebaseFirestore.instance
        .collection('usuarios')
        .snapshots();
    _obtenerUbicacionInicial();
  }

  @override
  void dispose() {
    _lugares.dispose();
    super.dispose();
  }

  Future<void> _abrirLugares({LatLng? centro}) async {
    final ubicacion = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (context) => LugaresVigiladosScreen(
          servicio: _lugares,
          centroInicial: centro ?? _miUbicacion,
          onVerMapa: (punto) => Navigator.pop(context, punto),
        ),
      ),
    );
    if (mounted && ubicacion != null) _abrirMapaEn(ubicacion, 15);
  }

  Future<void> _mostrarResumenLugares() async {
    final abrir = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.fondoNormal,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            children: [
              Text(
                'Lugares vigilados',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: AppColors.textoMasClaro),
              ),
              Expanded(child: ListaLugaresVigilados(servicio: _lugares)),
              Boton(
                texto: 'Ver y administrar lugares',
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && abrir == true) await _abrirLugares();
  }

  Future<void> _obtenerUbicacionInicial() async {
    try {
      final LatLng? ubicacion = await _locationService.obtenerUbicacionActual();

      if (ubicacion == null) {
        return;
      }

      await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(widget.perfil.uid)
          .update({
            'latitud': ubicacion.latitude,
            'longitud': ubicacion.longitude,
          });

      if (!mounted) {
        return;
      }

      setState(() {
        _miUbicacion = ubicacion;
      });
    } catch (_) {}
  }

  Future<void> _centrarMapa() async {
    try {
      final bool serviceEnabled = await _locationService
          .verificarServicioUbicacion();

      if (!serviceEnabled) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Los servicios de ubicación están desactivados.'),
          ),
        );

        return;
      }

      final LatLng? posicionReal = await _locationService
          .obtenerUbicacionActual();

      if (posicionReal == null) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo obtener la ubicación.')),
        );

        return;
      }

      await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(widget.perfil.uid)
          .update({
            'latitud': posicionReal.latitude,
            'longitud': posicionReal.longitude,
          });

      if (mounted) {
        setState(() {
          _miUbicacion = posicionReal;
        });
      }

      _mapController.move(posicionReal, 14.5);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al obtener la ubicación: $e')),
      );
    }
  }

  void _abrirMapaEn(LatLng ubicacion, double zoom) {
    setState(() {
      _selectedIndex = 0;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _mapController.move(ubicacion, zoom);
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> tabs = [
      _buildMapTab(),
      _buildAlertsTab(),
      _buildHistoryTab(),
      _buildProfileTab(),
    ];

    return Scaffold(
      body: tabs[_selectedIndex],
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListenableBuilder(
            listenable: _lugares,
            builder: (context, _) {
              final afectados = _lugares.afectados;
              if (afectados.isEmpty) return const SizedBox.shrink();
              return Material(
                color: AppColors.contenedorRojo,
                child: ListTile(
                  leading: Icon(
                    Icons.warning_amber,
                    color: AppColors.textoMasClaro,
                  ),
                  title: Text(
                    afectados.length == 1
                        ? '${afectados.first.nombre}: alerta activa'
                        : '${afectados.length} lugares vigilados con alertas',
                    style: const TextStyle(color: AppColors.textoMasClaro),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: AppColors.textoClaro,
                  ),
                  onTap: _abrirLugares,
                ),
              );
            },
          ),
          BottomNavigationBar(
            currentIndex: _selectedIndex,
            onTap: (index) {
              setState(() {
                _selectedIndex = index;
              });
            },
            type: BottomNavigationBarType.fixed,
            backgroundColor: AppColors.fondoNormal,
            selectedItemColor: AppColors.contenedorRojo,
            unselectedItemColor: AppColors.textoOscuro,
            selectedFontSize: 14,
            unselectedFontSize: 12,
            iconSize: 26,
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.map), label: 'Mapa'),
              BottomNavigationBarItem(
                icon: Icon(Icons.notifications),
                label: 'Alertas',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.access_time),
                label: 'Historial',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person),
                label: 'Perfil',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMapTab() {
    final String uidActual =
        FirebaseAuth.instance.currentUser?.uid ?? widget.perfil.uid;

    return ListenableBuilder(
      listenable: _lugares,
      builder: (context, _) {
        final List<Alerta> alertas = _lugares.alertas;

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _usuariosStream,
          builder: (context, usuariosSnapshot) {
            final List<Usuario> otrosUsuarios = [];
            Usuario perfilActual = widget.perfil;

            if (usuariosSnapshot.hasData) {
              for (final doc in usuariosSnapshot.data!.docs) {
                final data = doc.data();

                if (doc.id == uidActual || doc.id == widget.perfil.uid) {
                  perfilActual = Usuario.fromFirestore(doc.id, data);
                  continue;
                }

                if (data['latitud'] == null || data['longitud'] == null) {
                  continue;
                }

                final usuario = Usuario.fromFirestore(doc.id, data);
                if (usuario.tieneUbicacionValida) {
                  otrosUsuarios.add(usuario);
                }
              }
            }

            return Stack(
              children: [
                MapaAlertas(
                  mapController: _mapController,
                  alertas: alertas,
                  miUbicacion: _miUbicacion,
                  perfil: perfilActual,
                  otrosUsuarios: otrosUsuarios,
                  lugares: _lugares.lugares,
                  afectados: _lugares.afectados,
                  onTocarLugarAfectado: (lugar) => mostrarAlertasDelLugar(
                    context,
                    _lugares,
                    lugar,
                    onAbrirMapa: _abrirMapaEn,
                  ),
                ),

                BannerAlertas(alertas: alertas, miUbicacion: _miUbicacion),

                ControlesMapa(
                  onCentrarUbicacion: _centrarMapa,
                  onAbrirLugares: () =>
                      _abrirLugares(centro: _mapController.camera.center),
                  mapController: _mapController,
                  usuarios: otrosUsuarios,
                ),

                // Solo aparece en web y mientras no haya permiso de notificaciones
                Positioned(
                  left: 16,
                  bottom: 80,
                  child: BotonActivarAlertas(servicio: notificaciones),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildAlertsTab() {
    return AlertasScreen(onAbrirMapa: _abrirMapaEn);
  }

  Widget _buildHistoryTab() {
    return HistorialScreen(onAbrirMapa: _abrirMapaEn);
  }

  Widget _buildProfileTab() {
    return PerfilScreen(
      perfil: widget.perfil,
      onAbrirLugares: _mostrarResumenLugares,
    );
  }
}
