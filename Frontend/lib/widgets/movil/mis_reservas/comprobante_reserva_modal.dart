import 'package:flutter/material.dart';
import 'package:frontend/core/movil/consumer_design.dart';
import 'package:frontend/models/admin/reserva_admin_model.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

Future<void> mostrarComprobanteReserva(
  BuildContext context,
  ReservaAdminModel reserva,
) async {
  if (reserva.estado.toLowerCase() != 'confirmada') return;
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: ConsumerColors.ink.withValues(alpha: .48),
    builder: (context) => FractionallySizedBox(
      heightFactor: .92,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: _ComprobanteReservaSheet(reserva: reserva),
        ),
      ),
    ),
  );
}

class _ComprobanteReservaSheet extends StatelessWidget {
  const _ComprobanteReservaSheet({required this.reserva});

  final ReservaAdminModel reserva;

  static const _meses = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  String get _fecha {
    final fecha = reserva.fechaHora;
    return '${fecha.day} de ${_meses[fecha.month - 1]} de ${fecha.year}';
  }

  String get _hora =>
      '${reserva.fechaHora.hour.toString().padLeft(2, '0')}:'
      '${reserva.fechaHora.minute.toString().padLeft(2, '0')}';

  String get _duracion {
    final minutos = reserva.duracionMinutos;
    if (minutos % 60 == 0) {
      final horas = minutos ~/ 60;
      return '$horas ${horas == 1 ? 'hora' : 'horas'}';
    }
    return '$minutos minutos';
  }

  @override
  Widget build(BuildContext context) {
    final codigo = 'MC-${reserva.id.toString().padLeft(6, '0')}';
    final theme = Theme.of(context);
    return Material(
      color: ConsumerColors.card,
      clipBehavior: Clip.antiAlias,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: ConsumerColors.successSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    LucideIcons.ticketCheck,
                    color: ConsumerColors.success,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Comprobante de reserva',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: ConsumerColors.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Presenta estos datos al llegar al restaurante',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: ConsumerColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar comprobante',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x, size: 20),
                  style: IconButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: ConsumerColors.inkSoft,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: ConsumerColors.line),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _EstadoConfirmado(),
                  const SizedBox(height: 16),
                  _CodigoReserva(codigo: codigo),
                  const SizedBox(height: 16),
                  _Restaurante(reserva: reserva),
                  const SizedBox(height: 20),
                  Text(
                    'DATOS DE LA RESERVA',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: ConsumerColors.inkSoft,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _DatoReserva(
                    icono: LucideIcons.calendarDays,
                    etiqueta: 'Fecha',
                    valor: _fecha,
                  ),
                  _DatoReserva(
                    icono: LucideIcons.clock3,
                    etiqueta: 'Hora',
                    valor: _hora,
                  ),
                  _DatoReserva(
                    icono: LucideIcons.users,
                    etiqueta: 'Comensales',
                    valor:
                        '${reserva.cantidadPersonas} '
                        '${reserva.cantidadPersonas == 1 ? 'persona' : 'personas'}',
                  ),
                  _DatoReserva(
                    icono: LucideIcons.timer,
                    etiqueta: 'Duración',
                    valor: _duracion,
                  ),
                  if ((reserva.numeroMesa ?? '').trim().isNotEmpty)
                    _DatoReserva(
                      icono: LucideIcons.armchair,
                      etiqueta: 'Mesa',
                      valor: reserva.numeroMesa!,
                    ),
                  const SizedBox(height: 18),
                  Text(
                    'A NOMBRE DE',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: ConsumerColors.inkSoft,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _DatoReserva(
                    icono: LucideIcons.userRound,
                    etiqueta: 'Cliente',
                    valor: reserva.nombreComensal,
                  ),
                  if ((reserva.telefonoComensal ?? '').trim().isNotEmpty)
                    _DatoReserva(
                      icono: LucideIcons.phone,
                      etiqueta: 'Teléfono',
                      valor: reserva.telefonoComensal!,
                    ),
                  if ((reserva.requerimientosEspeciales ?? '')
                      .trim()
                      .isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: ConsumerColors.paper,
                        border: Border.all(color: ConsumerColors.line),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            LucideIcons.messageSquareText,
                            size: 17,
                            color: ConsumerColors.wine,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Comentario',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: ConsumerColors.ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  reserva.requerimientosEspeciales!,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: ConsumerColors.inkSoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: ConsumerColors.wineSoft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          LucideIcons.info,
                          size: 17,
                          color: ConsumerColors.wineDark,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Tienes hasta 15 minutos después de la hora '
                            'reservada para llegar.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: ConsumerColors.wineDark,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: ConsumerColors.wine,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: const Text('Listo'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EstadoConfirmado extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: ConsumerColors.successSoft,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: ConsumerColors.success.withValues(alpha: .18)),
    ),
    child: Row(
      children: [
        const Icon(
          LucideIcons.circleCheck,
          color: ConsumerColors.success,
          size: 21,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'Tu reserva está confirmada',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: ConsumerColors.success,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );
}

class _CodigoReserva extends StatelessWidget {
  const _CodigoReserva({required this.codigo});

  final String codigo;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: ConsumerColors.paper,
      border: Border.all(color: ConsumerColors.line),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        const Icon(LucideIcons.hash, color: ConsumerColors.wine, size: 20),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Código de reserva',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: ConsumerColors.inkSoft),
              ),
              const SizedBox(height: 3),
              Text(
                codigo,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: ConsumerColors.ink,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Restaurante extends StatelessWidget {
  const _Restaurante({required this.reserva});

  final ReservaAdminModel reserva;

  @override
  Widget build(BuildContext context) {
    final image = reserva.restauranteLogo ?? reserva.restauranteFoto;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: ConsumerColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: SizedBox(
              width: 52,
              height: 52,
              child: image == null
                  ? const ColoredBox(
                      color: ConsumerColors.paperDeep,
                      child: Icon(
                        LucideIcons.utensils,
                        color: ConsumerColors.wine,
                      ),
                    )
                  : Image.network(
                      image,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const ColoredBox(
                        color: ConsumerColors.paperDeep,
                        child: Icon(
                          LucideIcons.utensils,
                          color: ConsumerColors.wine,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              reserva.restauranteNombre,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: ConsumerColors.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DatoReserva extends StatelessWidget {
  const _DatoReserva({
    required this.icono,
    required this.etiqueta,
    required this.valor,
  });

  final IconData icono;
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 18, color: ConsumerColors.wine),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            etiqueta,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: ConsumerColors.inkSoft),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            valor,
            textAlign: TextAlign.right,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: ConsumerColors.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}
