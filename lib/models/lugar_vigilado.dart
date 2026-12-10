import 'package:latlong2/latlong.dart';

class LugarVigilado {
  final String nombre;
  final LatLng ubicacion;

  const LugarVigilado({required this.nombre, required this.ubicacion});

  factory LugarVigilado.fromJson(Map<String, dynamic> json) => LugarVigilado(
    nombre: json['nombre'] as String,
    ubicacion: LatLng(
      (json['latitud'] as num).toDouble(),
      (json['longitud'] as num).toDouble(),
    ),
  );

  Map<String, dynamic> toJson() => {
    'nombre': nombre,
    'latitud': ubicacion.latitude,
    'longitud': ubicacion.longitude,
  };
}
