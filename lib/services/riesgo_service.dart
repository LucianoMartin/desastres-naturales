import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../models/alerta.dart';
import '../models/resumen_riesgo.dart';

class RiesgoService {
  static const double cercaniaMetros = 10000;

  ResumenRiesgo calcularResumen(
    List<Alerta> alertas,
    LatLng ubicacion, {
    DateTime? ahora,
  }) {
    final instante = ahora ?? DateTime.now();
    var cercanas = 0;
    var dentro = 0;
    double? masCercana;

    for (final alerta in alertas) {
      final alCentro = _distanciaActiva(alerta, ubicacion, instante);
      if (alCentro == null) continue;
      final alBorde = math.max(0.0, alCentro - alerta.radio);
      if (alBorde <= cercaniaMetros) cercanas++;
      if (alCentro <= alerta.radio) dentro++;
      if (masCercana == null || alBorde < masCercana) masCercana = alBorde;
    }

    return ResumenRiesgo(
      zonasCercanas: cercanas,
      zonasEnUbicacion: dentro,
      distanciaMasCercana: masCercana,
    );
  }

  List<Alerta> alertasQueAfectan(
    List<Alerta> alertas,
    LatLng ubicacion, {
    required DateTime ahora,
  }) {
    final afectantes = <Alerta>[];
    for (final alerta in alertas) {
      final distancia = _distanciaActiva(alerta, ubicacion, ahora);
      if (distancia != null && distancia <= alerta.radio) {
        afectantes.add(alerta);
      }
    }
    return afectantes;
  }

  double? _distanciaActiva(Alerta alerta, LatLng ubicacion, DateTime instante) {
    if (alerta.fechaInicio.isAfter(instante) ||
        (alerta.fechaFin != null && !alerta.fechaFin!.isAfter(instante))) {
      return null;
    }
    if (!alerta.latitud.isFinite ||
        !alerta.longitud.isFinite ||
        alerta.latitud.abs() > 90 ||
        alerta.longitud.abs() > 180 ||
        !alerta.radio.isFinite ||
        alerta.radio < 0) {
      return null;
    }
    return const Distance()(ubicacion, alerta.ubicacion);
  }
}
