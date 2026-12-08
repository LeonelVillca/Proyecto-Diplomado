import 'dart:convert';

import 'package:frontend/core/utils/network/api_endpoints.dart';
import 'package:frontend/services/shared/secure_http.dart' as http;

class ReportesAdminService {
  Future<List<Map<String, dynamic>>> listarRestaurantes(String token) async {
    final response = await http.get(
      Uri.parse('${ApiEndpoints.baseUrl}/api/v1/restaurante/mis-restaurantes'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      throw StateError('No se pudieron cargar tus restaurantes.');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<Map<String, dynamic>> obtenerReporte({
    required String token,
    required int idRestaurante,
    required DateTime desde,
    required DateTime hasta,
    required String agrupacion,
    required String origen,
    required String estado,
  }) async {
    final query = <String, String>{
      'desde': _fecha(desde),
      'hasta': _fecha(hasta),
      'agrupacion': agrupacion,
      'origen': origen,
      'estado': estado,
    };
    final uri = Uri.parse(
      '${ApiEndpoints.baseUrl}/api/v1/reportes/restaurante/$idRestaurante',
    ).replace(queryParameters: query);
    final response = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode != 200) {
      var message = 'No se pudo generar el reporte.';
      try {
        final body = jsonDecode(utf8.decode(response.bodyBytes));
        if (body is Map && body['message'] is String) {
          message = body['message'] as String;
        }
      } catch (_) {}
      throw StateError(message);
    }
    return Map<String, dynamic>.from(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map,
    );
  }

  String _fecha(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}
