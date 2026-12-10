import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/alerta.dart';
import '../models/lugar_vigilado.dart';
import 'riesgo_service.dart';

class LugaresVigiladosService extends ChangeNotifier {
  LugaresVigiladosService(String uid, Stream<List<Alerta>> stream)
    : _clave = 'lugares_vigilados:$uid' {
    _suscripcion = stream.listen(
      (alertas) {
        _alertas = List.unmodifiable(alertas);
        alertasDisponibles = true;
        _actualizarEstados();
      },
      onError: (Object error) {
        alertasDisponibles = false;
        _actualizarEstados();
      },
    );
    cargar();
  }

  final String _clave;
  final _preferencias = SharedPreferencesAsync();
  final _riesgo = RiesgoService();
  late final StreamSubscription<List<Alerta>> _suscripcion;
  Timer? _temporizador;
  bool _cerrado = false;
  List<Alerta> _alertas = const [];
  List<LugarVigilado> _lugares = const [];
  Map<LugarVigilado, List<Alerta>> _alertasPorLugar = const {};

  bool cargando = true;
  bool errorCarga = false;
  bool guardando = false;
  bool alertasDisponibles = false;

  List<Alerta> get alertas => _alertas;
  List<LugarVigilado> get lugares => _lugares;
  Set<LugarVigilado> get afectados => _alertasPorLugar.keys.toSet();

  List<Alerta> alertasDe(LugarVigilado lugar) =>
      _alertasPorLugar[lugar] ?? const [];

  Future<void> cargar() async {
    cargando = true;
    errorCarga = false;
    notifyListeners();
    try {
      final datos = await _preferencias.getStringList(_clave) ?? [];
      _lugares = List.unmodifiable(
        datos.map((item) => LugarVigilado.fromJson(jsonDecode(item))),
      );
    } catch (_) {
      errorCarga = true;
    } finally {
      cargando = false;
      if (!_cerrado) _actualizarEstados();
    }
  }

  Future<void> agregar(LugarVigilado lugar) => _guardar([..._lugares, lugar]);

  Future<void> eliminar(LugarVigilado lugar) =>
      _guardar(_lugares.where((guardado) => guardado != lugar).toList());

  Future<void> _guardar(List<LugarVigilado> lugares) async {
    if (cargando || errorCarga || guardando) {
      throw StateError('Los lugares no están disponibles para guardar.');
    }
    guardando = true;
    notifyListeners();
    try {
      await _preferencias.setStringList(
        _clave,
        lugares.map((lugar) => jsonEncode(lugar.toJson())).toList(),
      );
      _lugares = List.unmodifiable(lugares);
    } finally {
      guardando = false;
      if (!_cerrado) _actualizarEstados();
    }
  }

  void _actualizarEstados() {
    _temporizador?.cancel();
    final ahora = DateTime.now();
    final alertasPorLugar = <LugarVigilado, List<Alerta>>{};
    if (alertasDisponibles) {
      for (final lugar in _lugares) {
        final alertas = _riesgo.alertasQueAfectan(
          _alertas,
          lugar.ubicacion,
          ahora: ahora,
        );
        if (alertas.isNotEmpty) {
          alertasPorLugar[lugar] = List.unmodifiable(alertas);
        }
      }
    }
    _alertasPorLugar = alertasPorLugar;

    // Recalcula también al iniciar o vencer una alerta sin un cambio en Firestore.
    DateTime? proximoCambio;
    if (alertasDisponibles && _lugares.isNotEmpty) {
      for (final alerta in _alertas) {
        for (final fecha in [alerta.fechaInicio, alerta.fechaFin]) {
          if (fecha != null &&
              fecha.isAfter(ahora) &&
              (proximoCambio == null || fecha.isBefore(proximoCambio))) {
            proximoCambio = fecha;
          }
        }
      }
    }
    if (proximoCambio != null) {
      _temporizador = Timer(
        proximoCambio.difference(ahora),
        _actualizarEstados,
      );
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _cerrado = true;
    _temporizador?.cancel();
    _suscripcion.cancel();
    super.dispose();
  }
}
