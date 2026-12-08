import 'package:frontend/core/utils/network/api_endpoints.dart';

class ReservaAdminModel {
  final int id;
  final String estado;
  final int idUsuario;
  final String origen;
  final String nombreComensal;
  final String? telefonoComensal;
  final int idMesa;
  final int idRestaurante;
  final String restauranteNombre;
  final DateTime fechaHora;
  final DateTime? cancelarHasta;
  final int cantidadPersonas;
  final int duracionMinutos;
  final String? requerimientosEspeciales;
  final String? restauranteFoto;
  final String? restauranteLogo;
  final String? numeroMesa;
  final String? motivoCancelacion;
  final DateTime? fechaLlegada;

  ReservaAdminModel({
    required this.id,
    required this.estado,
    required this.idUsuario,
    required this.origen,
    required this.nombreComensal,
    this.telefonoComensal,
    required this.idMesa,
    required this.idRestaurante,
    required this.restauranteNombre,
    required this.fechaHora,
    this.cancelarHasta,
    required this.cantidadPersonas,
    this.duracionMinutos = 60,
    this.requerimientosEspeciales,
    this.restauranteFoto,
    this.restauranteLogo,
    this.numeroMesa,
    this.motivoCancelacion,
    this.fechaLlegada,
  });

  factory ReservaAdminModel.fromJson(Map<String, dynamic> json) {
    final restaurante = json['mesa']?['restaurante'];
    final usuario = json['usuario'];
    final nombreRegistrado = (json['nombreContacto'] as String?)?.trim();
    final nombreUsuario = [
      usuario?['nombre'],
      usuario?['apellido'],
    ].whereType<String>().where((parte) => parte.trim().isNotEmpty).join(' ');
    final telefono = (json['telefonoContacto'] ?? usuario?['telefono'])
        ?.toString()
        .trim();

    String? restauranteImageUrl(dynamic value) {
      final path = value?.toString().trim();
      if (path == null || path.isEmpty) return null;
      final uri = Uri.tryParse(path);
      if (uri != null && uri.hasScheme) return path;
      return Uri.parse(ApiEndpoints.baseUrl).resolve(path).toString();
    }

    // Parse fecha and hora into a single DateTime
    DateTime parseFechaHora() {
      try {
        final fecha = json['fecha'] as String;
        final hora = json['hora'] as String;
        return DateTime.parse('${fecha}T$hora');
      } catch (e) {
        return DateTime.now();
      }
    }

    return ReservaAdminModel(
      id: json['id'],
      estado: json['estado'] ?? 'pendiente',
      idUsuario: json['usuario']?['id'] ?? 0,
      origen: json['origen'] ?? 'app',
      nombreComensal: nombreRegistrado?.isNotEmpty == true
          ? nombreRegistrado!
          : nombreUsuario.isNotEmpty
          ? nombreUsuario
          : 'Comensal',
      telefonoComensal: telefono?.isNotEmpty == true ? telefono : null,
      idMesa: json['mesa']?['id'] ?? 0,
      idRestaurante: json['mesa']?['restaurante']?['id'] ?? 0,
      restauranteNombre:
          json['mesa']?['restaurante']?['nombre'] ?? 'Restaurante',
      fechaHora: parseFechaHora(),
      cancelarHasta: DateTime.tryParse(json['cancelarHasta']?.toString() ?? ''),
      cantidadPersonas: json['numeroPersonas'] ?? 1,
      duracionMinutos: (json['duracionMinutos'] as num?)?.toInt() ?? 60,
      requerimientosEspeciales: json['comentarios'],
      restauranteFoto: restauranteImageUrl(restaurante?['fotoPortada']),
      restauranteLogo: restauranteImageUrl(restaurante?['logo']),
      numeroMesa: json['mesa']?['numeroMesa']?.toString(),
      motivoCancelacion: json['motivoCancelacion'] as String?,
      fechaLlegada: DateTime.tryParse(json['fechaLlegada']?.toString() ?? ''),
    );
  }
}
