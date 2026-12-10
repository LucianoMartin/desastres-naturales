import 'dart:async';

import 'package:desastres_naturales/models/alerta.dart';
import 'package:desastres_naturales/models/lugar_vigilado.dart';
import 'package:desastres_naturales/services/lugares_vigilados_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  const casa = LugarVigilado(nombre: 'Casa', ubicacion: LatLng(-34.72, -58.26));
  const facultad = LugarVigilado(
    nombre: 'Facultad',
    ubicacion: LatLng(-34.78, -58.27),
  );
  late StreamController<List<Alerta>> alertas;
  late LugaresVigiladosService servicio;

  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    alertas = StreamController<List<Alerta>>.broadcast(sync: true);
    servicio = LugaresVigiladosService('usuario-1', alertas.stream);
    await Future<void>.delayed(Duration.zero);
  });

  tearDown(() async {
    servicio.dispose();
    await alertas.close();
  });

  test(
    'Publicación, actualización y cierre cambian los lugares afectados',
    () async {
      await servicio.agregar(casa);
      await servicio.agregar(facultad);
      expect(servicio.alertasDisponibles, isFalse);

      final inicio = DateTime.now().subtract(const Duration(hours: 1));
      Alerta evento(double radio, {DateTime? fin}) => Alerta(
        id: 'inundacion',
        tipo: 'Inundación',
        latitud: casa.ubicacion.latitude,
        longitud: casa.ubicacion.longitude,
        radio: radio,
        fechaInicio: inicio,
        fechaFin: fin,
      );

      alertas.add([evento(500)]);
      expect(servicio.alertasDisponibles, isTrue);
      expect(servicio.afectados, {casa});
      expect(servicio.alertasDe(casa).single.id, 'inundacion');
      expect(servicio.alertasDe(facultad), isEmpty);
      alertas.add([evento(10000)]);
      expect(servicio.afectados, {casa, facultad});
      alertas.add([evento(10000, fin: DateTime.now())]);
      expect(servicio.afectados, isEmpty);

      alertas.addError(StateError('Sin acceso a las alertas'));
      expect(servicio.alertasDisponibles, isFalse);
      alertas.add([evento(500)]);
      expect(servicio.afectados, {casa});
    },
  );

  test('Los lugares se recuperan por cuenta y se puede eliminar uno', () async {
    await servicio.agregar(casa);
    final otraCuenta = LugaresVigiladosService('usuario-2', alertas.stream);
    final mismaCuenta = LugaresVigiladosService('usuario-1', alertas.stream);
    addTearDown(otraCuenta.dispose);
    addTearDown(mismaCuenta.dispose);
    await Future<void>.delayed(Duration.zero);
    expect(otraCuenta.lugares, isEmpty);
    expect(mismaCuenta.lugares.single.nombre, casa.nombre);
    expect(mismaCuenta.lugares.single.ubicacion, casa.ubicacion);
    await mismaCuenta.eliminar(mismaCuenta.lugares.single);
    expect(mismaCuenta.lugares, isEmpty);
  });
}
