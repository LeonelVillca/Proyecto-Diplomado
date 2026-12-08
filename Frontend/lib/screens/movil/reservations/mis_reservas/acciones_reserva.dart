part of '../reservations_screen.dart';

extension _AccionesReserva on _ReservationsScreenState {
  Future<void> _cancelarReserva(ReservaAdminModel reserva) async {
    if (_reservaEnCancelacionId != null) return;
    final motivo = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('¿Por qué cancelas la reserva?'),
        children: [
          for (final opcion in const [
            'Imprevisto personal',
            'Cambio de horario',
            'Reserva duplicada',
            'Error en los datos',
            'Otro motivo',
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, opcion),
              child: Text(opcion),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Volver'),
          ),
        ],
      ),
    );
    if (!mounted || motivo == null) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirmar cancelación'),
        content: Text('Se registrará el motivo: $motivo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancelar reserva'),
          ),
        ],
      ),
    );
    if (!mounted || confirmar != true) return;
    if (!DateTime.now().isBefore(_obtenerLimiteCancelacion(reserva))) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Solo puedes cancelar hasta 15 minutos antes de la reserva.',
          ),
        ),
      );
      return;
    }

    setState(() => _reservaEnCancelacionId = reserva.id);
    try {
      final response = await http.patch(
        Uri.parse(
          '${ApiEndpoints.baseUrl}/api/v1/reservas/${reserva.id}/cancelar',
        ),
        headers: {
          'Authorization':
              'Bearer ${AuthScope.of(context, listen: false).token}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'motivoCancelacion': motivo}),
      );
      if (response.statusCode != 200) {
        String message = 'No se pudo cancelar la reserva.';
        try {
          final body = jsonDecode(utf8.decode(response.bodyBytes));
          if (body is Map && body['message'] is String) {
            message = body['message'] as String;
          }
        } catch (_) {}
        throw StateError(message);
      }
      await _cargarReservas();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Reserva cancelada.')));
      }
    } catch (error) {
      if (mounted) {
        final message = error is StateError
            ? error.message
            : 'No se pudo cancelar la reserva. Inténtalo nuevamente.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _reservaEnCancelacionId = null);
    }
  }
}
