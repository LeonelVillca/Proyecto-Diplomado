import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:frontend/controllers/movil/auth_controller.dart';
import 'package:frontend/core/admin/theme_admin.dart';
import 'package:frontend/screens/admin/reportes/reportes_pdf_web.dart';
import 'package:frontend/services/admin/reportes_admin_service.dart';
import 'package:frontend/widgets/admin/admin_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ReportesScreen extends StatefulWidget {
  const ReportesScreen({super.key});

  @override
  State<ReportesScreen> createState() => _ReportesScreenState();
}

class _ReportesScreenState extends State<ReportesScreen> {
  final _service = ReportesAdminService();
  List<Map<String, dynamic>> _restaurantes = [];
  int? _idRestaurante;
  DateTimeRange _rango = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 29)),
    end: DateTime.now(),
  );
  String _agrupacion = 'dia';
  String _origen = 'todos';
  String _estado = 'todos';
  int _pestana = 0;
  Map<String, dynamic>? _reporte;
  bool _cargandoInicial = true;
  bool _cargando = false;
  bool _inicializado = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_inicializado) {
      _inicializado = true;
      _inicializar();
    }
  }

  Future<void> _inicializar() async {
    try {
      final auth = AuthScope.of(context, listen: false);
      final restaurantes = await _service.listarRestaurantes(auth.token ?? '');
      if (!mounted) return;
      setState(() {
        _restaurantes = restaurantes;
        if (restaurantes.isNotEmpty) {
          _idRestaurante = _asInt(restaurantes.first['id']);
        }
        _cargandoInicial = false;
      });
      if (_idRestaurante != null) await _cargarReporte();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _cargandoInicial = false;
        _error = _mensaje(error);
      });
    }
  }

  Future<void> _cargarReporte() async {
    final id = _idRestaurante;
    if (id == null) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final auth = AuthScope.of(context, listen: false);
      final reporte = await _service.obtenerReporte(
        token: auth.token ?? '',
        idRestaurante: id,
        desde: _rango.start,
        hasta: _rango.end,
        agrupacion: _agrupacion,
        origen: _origen,
        estado: _estado,
      );
      if (!mounted) return;
      setState(() => _reporte = reporte);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _mensaje(error));
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _elegirPeriodo() async {
    var inicio = _rango.start;
    var fin = _rango.end;
    var mesInicio = DateTime(inicio.year, inicio.month);
    var mesFin = DateTime(fin.year, fin.month);
    final hoy = DateTime.now();
    final elegido = await showDialog<DateTimeRange>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, actualizarDialogo) {
          Widget calendario({required bool esInicio}) => _CalendarioMes(
            mes: esInicio ? mesInicio : mesFin,
            inicio: inicio,
            fin: fin,
            hoy: hoy,
            esSelectorInicio: esInicio,
            onCambiarMes: (mes) => actualizarDialogo(() {
              if (esInicio) {
                mesInicio = mes;
              } else {
                mesFin = mes;
              }
            }),
            onSeleccionar: (fecha) => actualizarDialogo(() {
              if (esInicio) {
                inicio = fecha;
                if (fin.isBefore(inicio)) fin = inicio;
              } else {
                fin = fecha;
                if (inicio.isAfter(fin)) inicio = fin;
              }
              mesInicio = DateTime(inicio.year, inicio.month);
              mesFin = DateTime(fin.year, fin.month);
            }),
          );

          final rangoTexto = '${_formatoFecha(inicio)} – ${_formatoFecha(fin)}';
          return Dialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
            backgroundColor: AdminTheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: AdminTheme.border),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 850,
                maxHeight: MediaQuery.sizeOf(context).height * .88,
              ),
              child: SizedBox(
                width: math
                    .min(MediaQuery.sizeOf(context).width - 48, 820)
                    .toDouble(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AdminTheme.primaryLight,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.date_range_outlined,
                              color: AdminTheme.primaryColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Periodo del reporte',
                                  style: AdminTheme.subtitleStyle.copyWith(
                                    fontSize: 18,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Elige las fechas de inicio y fin.',
                                  style: AdminTheme.bodyStyle.copyWith(
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Cerrar',
                            onPressed: () => Navigator.pop(dialogContext),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: AdminTheme.surfaceMuted,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_month_outlined,
                              size: 18,
                              color: AdminTheme.accentColor,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                rangoTexto,
                                style: AdminTheme.subtitleStyle.copyWith(
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Flexible(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final selectorInicio = calendario(esInicio: true);
                            final selectorFin = calendario(esInicio: false);
                            if (constraints.maxWidth < 700) {
                              return SingleChildScrollView(
                                child: Column(
                                  children: [
                                    selectorInicio,
                                    const SizedBox(height: 12),
                                    selectorFin,
                                  ],
                                ),
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: selectorInicio),
                                const SizedBox(width: 16),
                                Expanded(child: selectorFin),
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            child: const Text('Cancelar'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: () => Navigator.pop(
                              dialogContext,
                              DateTimeRange(start: inicio, end: fin),
                            ),
                            icon: const Icon(Icons.check, size: 17),
                            label: const Text('Usar periodo'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    if (elegido != null) {
      setState(() => _rango = elegido);
    }
  }

  Future<void> _exportarPdf() async {
    final report = _reporte;
    if (report == null) return;
    final auth = AuthScope.of(context, listen: false);
    try {
      await exportarReportePdfWeb(
        report,
        usuario: auth.displayName ?? auth.email ?? 'Administrador',
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo abrir la impresión: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargandoInicial) {
      return const Center(
        child: CircularProgressIndicator(color: AdminTheme.primaryColor),
      );
    }
    if (_restaurantes.isEmpty) {
      return const _MensajeEstado(
        icon: LucideIcons.store,
        title: 'No hay restaurantes asignados',
        message:
            'Los reportes se muestran para los establecimientos que administras.',
      );
    }

    final resumen = _mapa(_reporte?['resumen']);
    final restaurante = _mapa(_reporte?['restaurante']);
    final estados = [
      _BarItem(
        'Confirmadas',
        _asNum(resumen['confirmadas']),
        AdminTheme.success,
      ),
      _BarItem('Pendientes', _asNum(resumen['pendientes']), AdminTheme.warning),
      _BarItem(
        'Rechazadas',
        _asNum(resumen['rechazadas']),
        AdminTheme.textMuted,
      ),
      _BarItem(
        'Canceladas',
        _asNum(resumen['canceladas']),
        AdminTheme.primaryColor,
      ),
      _BarItem(
        'Finalizadas',
        _asNum(resumen['finalizadas']),
        AdminTheme.accentColor,
      ),
      _BarItem(
        'Inasistencias',
        _asNum(resumen['inasistencias']),
        AdminTheme.error,
      ),
    ];
    final mesas = _filas('usoMesas')
        .map(
          (item) => _BarItem(
            'Mesa ${item['mesa'] ?? item['id'] ?? ''}',
            _asNum(item['minutos']),
            AdminTheme.accentColor,
            detail:
                '${_asInt(item['reservas'])} reservas · ${_asInt(item['minutos'])} min · ${_asNum(item['porcentaje']).toStringAsFixed(1)}%',
          ),
        )
        .where((item) => item.value > 0)
        .toList();
    final motivos = _filas('motivosCancelacion')
        .map(
          (item) => _BarItem(
            item['motivo']?.toString() ?? 'Sin motivo registrado',
            _asNum(item['cantidad']),
            AdminTheme.primaryColor,
          ),
        )
        .toList();
    final tendencias = _filas('tendenciaResenas');
    final ratingDistribution = _filas('distribucionResenas');
    final calificaciones = List.generate(5, (index) {
      final estrellas = index + 1;
      final filas = ratingDistribution.where(
        (row) => _asInt(row['calificacion']) == estrellas,
      );
      final fila = filas.isEmpty ? null : filas.first;
      return _BarItem(
        '$estrellas ${estrellas == 1 ? 'estrella' : 'estrellas'}',
        _asNum(fila?['cantidad']),
        estrellas >= 4 ? AdminTheme.gold : AdminTheme.textLight,
      );
    });
    final comparacion = _mapa(_reporte?['comparacion']);
    final comparacionAnterior = _mapa(comparacion['reservas']);

    return ListView(
      padding: const EdgeInsets.fromLTRB(34, 30, 34, 38),
      children: [
        AdminPageHeader(
          kicker: 'ANÁLISIS DEL RESTAURANTE',
          titleBefore: 'Reportes para ',
          titleEmphasis: 'decidir',
          description:
              'Revisa reservas, demanda, mesas y reseñas en el periodo que elijas.',
          actions: [
            OutlinedButton.icon(
              onPressed: _reporte == null || _cargando ? null : _exportarPdf,
              icon: const Icon(LucideIcons.fileDown, size: 17),
              label: const Text('Exportar PDF'),
            ),
          ],
        ),
        const SizedBox(height: 22),
        _filtros(restaurante),
        if (_error != null) ...[
          const SizedBox(height: 16),
          _ErrorBanner(message: _error!),
        ],
        if (_cargando) ...[
          const SizedBox(height: 18),
          const LinearProgressIndicator(color: AdminTheme.primaryColor),
        ],
        if (_reporte != null) ...[
          const SizedBox(height: 18),
          _selectorPestanas(),
          const SizedBox(height: 18),
          _contenidoPestana(
            resumen: resumen,
            comparacion: comparacion,
            comparacionAnterior: comparacionAnterior,
            estados: estados,
            mesas: mesas,
            motivos: motivos,
            tendencias: tendencias,
            calificaciones: calificaciones,
          ),
        ],
      ],
    );
  }

  Widget _selectorPestanas() {
    const pestanas = [
      ('Resumen', Icons.dashboard_outlined),
      ('Reservas', Icons.event_note_outlined),
      ('Ocupación', Icons.pie_chart_outline),
      ('Reseñas', Icons.star_outline),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 0; index < pestanas.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            ChoiceChip(
              selected: _pestana == index,
              onSelected: (_) => setState(() => _pestana = index),
              avatar: Icon(pestanas[index].$2, size: 16),
              label: Text(pestanas[index].$1),
              selectedColor: AdminTheme.primaryLight,
              backgroundColor: AdminTheme.surface,
              side: BorderSide(
                color: _pestana == index
                    ? AdminTheme.primaryColor
                    : AdminTheme.border,
              ),
              labelStyle: AdminTheme.subtitleStyle.copyWith(
                color: _pestana == index
                    ? AdminTheme.primaryDark
                    : AdminTheme.textMuted,
                fontSize: 13,
              ),
              showCheckmark: false,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
          ],
        ],
      ),
    );
  }

  Widget _contenidoPestana({
    required Map<String, dynamic> resumen,
    required Map<String, dynamic> comparacion,
    required Map<String, dynamic> comparacionAnterior,
    required List<_BarItem> estados,
    required List<_BarItem> mesas,
    required List<_BarItem> motivos,
    required List<Map<String, dynamic>> tendencias,
    required List<_BarItem> calificaciones,
  }) {
    final porPeriodo = _filas('reservasPorPeriodo');
    final porDia = _filas('demandaPorDia');
    final porHora = _filas('demandaPorHora');
    switch (_pestana) {
      case 1:
        return _paneles([
          _Panel(
            title: 'Reservas por periodo',
            subtitle: _etiquetaAgrupacion(),
            child: _TrendBars(
              rows: porPeriodo,
              labelKey: 'periodo',
              valueKey: 'reservas',
            ),
          ),
          _Panel(
            title: 'Distribución por estado',
            subtitle: 'Confirma, cancela y finaliza las solicitudes recibidas',
            child: _DonutChart(items: estados),
          ),
          _Panel(
            title: 'Días de mayor demanda',
            subtitle: 'Reservas según el día de la semana',
            child: _WeekdayBars(rows: porDia),
          ),
          _Panel(
            title: 'Horas con más reservas',
            subtitle: 'Distribución según la hora reservada',
            child: _HourChart(rows: porHora),
          ),
          _Panel(
            title: 'Motivos de cancelación',
            subtitle: 'Causas registradas para las reservas canceladas',
            child: _HorizontalBars(
              items: motivos,
              empty: 'No hay cancelaciones en este periodo.',
            ),
          ),
        ]);
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _KpiCard(
              data: _KpiData(
                'Utilización estimada',
                '${_asNum(resumen['utilizacionPorcentaje']).toStringAsFixed(1)}%',
                LucideIcons.chartNoAxesColumn,
                AdminTheme.accentColor,
                '${_asInt(resumen['minutosReservados'])} min reservados de ${_asInt(resumen['minutosDisponibles'])} min de capacidad regular',
              ),
            ),
            const SizedBox(height: 16),
            _paneles([
              _Panel(
                title: 'Uso por mesa',
                subtitle: 'Porcentaje estimado, reservas y minutos por mesa',
                child: _HorizontalBars(
                  items: mesas,
                  empty: 'No hay uso de mesas en este periodo.',
                ),
              ),
              _Panel(
                title: 'Demanda por día',
                subtitle: 'Días de la semana con mayor actividad',
                child: _WeekdayBars(rows: porDia),
              ),
              _Panel(
                title: 'Demanda por hora',
                subtitle: 'Horas de inicio más solicitadas',
                child: _HourChart(rows: porHora),
              ),
            ]),
            const SizedBox(height: 14),
            const _NotaInformativa(
              texto:
                  'La utilización se estima con las reservas pendientes, confirmadas y finalizadas, respecto a la capacidad de mesas calculada a partir de los horarios regulares de atención.',
            ),
          ],
        );
      case 3:
        return _paneles([
          _Panel(
            title: 'Calificaciones en el tiempo',
            subtitle: 'Promedio de estrellas y volumen de reseñas',
            child: _RatingTrend(rows: tendencias),
          ),
          _Panel(
            title: 'Distribución de calificaciones',
            subtitle: 'Reseñas recibidas por cantidad de estrellas',
            child: _DonutChart(items: calificaciones),
          ),
          _Panel(
            title: 'Reseñas por puntuación',
            subtitle: 'Totales para cada calificación',
            child: _RatingDistribution(rows: _filas('distribucionResenas')),
          ),
        ]);
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _resumenPrincipal(resumen, comparacionAnterior),
            const SizedBox(height: 16),
            _paneles([
              _Panel(
                title: 'Estado de las reservas',
                subtitle: 'Distribución de las solicitudes en el periodo',
                child: _DonutChart(items: estados),
              ),
              _Panel(
                title: 'Reservas por periodo',
                subtitle: _etiquetaAgrupacion(),
                child: _TrendBars(
                  rows: porPeriodo,
                  labelKey: 'periodo',
                  valueKey: 'reservas',
                ),
              ),
              _Panel(
                title: 'Días de mayor demanda',
                subtitle: 'Reservas recibidas por día de la semana',
                child: _WeekdayBars(rows: porDia),
              ),
              _ComparacionCard(
                currentReservations: _asInt(resumen['totalReservas']),
                currentPeople: _asInt(resumen['personas']),
                previousReservations: _asInt(comparacionAnterior['reservas']),
                previousPeople: _asInt(comparacionAnterior['personas']),
                previousRange: _mapa(comparacion['periodoAnterior']),
              ),
            ]),
            const SizedBox(height: 14),
            _NotaMetodo(
              clientes: _asInt(resumen['clientesRecurrentes']),
              promedio: resumen['promedioConfirmacionMinutos'],
            ),
          ],
        );
    }
  }

  Widget _paneles(List<Widget> paneles) => LayoutBuilder(
    builder: (context, constraints) => Wrap(
      spacing: 16,
      runSpacing: 16,
      children: paneles
          .map((panel) => _anchoPanel(constraints.maxWidth, panel))
          .toList(),
    ),
  );

  Widget _filtros(Map<String, dynamic> restaurante) {
    final nombre = restaurante['nombre']?.toString() ?? 'Restaurante';
    return AdminSurface(
      padding: const EdgeInsets.all(18),
      radius: AdminTheme.mediumRadius,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compacto = constraints.maxWidth < 860;
          final anchoCompacto = constraints.maxWidth > 540
              ? (constraints.maxWidth - 10) / 2
              : constraints.maxWidth;
          final campos = <Widget>[
            if (_restaurantes.length > 1)
              SizedBox(
                width: compacto ? anchoCompacto : 180,
                child: DropdownButtonFormField<int>(
                  isExpanded: true,
                  value: _idRestaurante,
                  decoration: const InputDecoration(labelText: 'Restaurante'),
                  items: _restaurantes
                      .map(
                        (item) => DropdownMenuItem<int>(
                          value: _asInt(item['id']),
                          child: Text(
                            item['nombre']?.toString() ?? 'Restaurante',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _idRestaurante = value),
                ),
              )
            else
              SizedBox(
                width: compacto ? anchoCompacto : 180,
                child: _FiltroEtiqueta(label: 'Restaurante', value: nombre),
              ),
            SizedBox(
              width: compacto ? anchoCompacto : 230,
              child: OutlinedButton.icon(
                onPressed: _elegirPeriodo,
                icon: const Icon(LucideIcons.calendarDays, size: 17),
                label: Tooltip(
                  message:
                      '${_formatoFecha(_rango.start)} – ${_formatoFecha(_rango.end)}',
                  child: SizedBox(
                    width: compacto ? anchoCompacto - 76 : 160,
                    child: Text(
                      _formatoRangoCorto(_rango.start, _rango.end),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 54),
                  foregroundColor: AdminTheme.textDark,
                  side: const BorderSide(color: AdminTheme.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: compacto ? anchoCompacto : 140,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                value: _agrupacion,
                decoration: const InputDecoration(labelText: 'Agrupar por'),
                selectedItemBuilder: (_) => const [
                  Align(alignment: Alignment.centerLeft, child: Text('Día')),
                  Align(alignment: Alignment.centerLeft, child: Text('Mes')),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Periodo'),
                  ),
                ],
                items: const [
                  DropdownMenuItem(value: 'dia', child: Text('Día')),
                  DropdownMenuItem(value: 'mes', child: Text('Mes')),
                  DropdownMenuItem(
                    value: 'periodo',
                    child: Text('Periodo completo'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _agrupacion = value ?? 'dia'),
              ),
            ),
            SizedBox(
              width: compacto ? anchoCompacto : 150,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                value: _origen,
                decoration: const InputDecoration(labelText: 'Canal'),
                selectedItemBuilder: (_) => const [
                  Align(alignment: Alignment.centerLeft, child: Text('Todos')),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Aplicación'),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Teléfono'),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('WhatsApp'),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Presencial'),
                  ),
                ],
                items: const [
                  DropdownMenuItem(
                    value: 'todos',
                    child: Text(
                      'Todos los canales',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(value: 'app', child: Text('Aplicación')),
                  DropdownMenuItem(value: 'telefono', child: Text('Teléfono')),
                  DropdownMenuItem(value: 'whatsapp', child: Text('WhatsApp')),
                  DropdownMenuItem(
                    value: 'presencial',
                    child: Text('Presencial'),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _origen = value ?? 'todos'),
              ),
            ),
            SizedBox(
              width: compacto ? anchoCompacto : 145,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                value: _estado,
                decoration: const InputDecoration(labelText: 'Estado'),
                selectedItemBuilder: (_) => const [
                  Align(alignment: Alignment.centerLeft, child: Text('Todos')),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Pendiente'),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Confirmada'),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Rechazada'),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Cancelada'),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Finalizada'),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('No asistió'),
                  ),
                ],
                items: const [
                  DropdownMenuItem(
                    value: 'todos',
                    child: Text('Todos los estados'),
                  ),
                  DropdownMenuItem(
                    value: 'pendiente',
                    child: Text(
                      'Pendiente',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'confirmada',
                    child: Text(
                      'Confirmada',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'rechazada',
                    child: Text(
                      'Rechazada',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'cancelada',
                    child: Text(
                      'Cancelada',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'finalizada',
                    child: Text(
                      'Finalizada',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'no_asistio',
                    child: Text(
                      'No asistió',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _estado = value ?? 'todos'),
              ),
            ),
            FilledButton.icon(
              onPressed: _cargando ? null : _cargarReporte,
              icon: const Icon(Icons.assessment_outlined, size: 18),
              label: const Text('Generar reporte'),
              style: FilledButton.styleFrom(
                backgroundColor: AdminTheme.accentColor,
                minimumSize: Size(compacto ? anchoCompacto : 180, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: campos,
              ),
              const SizedBox(height: 10),
              Text(
                'Configura los criterios y pulsa «Generar reporte» para actualizar los resultados.',
                style: AdminTheme.bodyStyle.copyWith(fontSize: 11),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _resumenPrincipal(
    Map<String, dynamic> resumen,
    Map<String, dynamic> anterior,
  ) {
    final total = _asInt(resumen['totalReservas']);
    final totalAnterior = _asInt(anterior['reservas']);
    final cambio = total - totalAnterior;
    final pct = totalAnterior == 0 ? null : (cambio * 100 / totalAnterior);
    final cards = [
      _KpiData(
        'Reservas del periodo',
        '$total',
        LucideIcons.calendarCheck,
        AdminTheme.primaryColor,
        pct == null
            ? 'Sin periodo anterior comparable'
            : '${cambio >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}% frente al periodo anterior',
      ),
      _KpiData(
        'Utilización de mesas',
        '${_asNum(resumen['utilizacionPorcentaje']).toStringAsFixed(1)}%',
        LucideIcons.chartNoAxesColumn,
        AdminTheme.accentColor,
        '${_asInt(resumen['minutosReservados'])} de ${_asInt(resumen['minutosDisponibles'])} min disponibles',
      ),
      _KpiData(
        'Confirmación promedio',
        _duracion(resumen['promedioConfirmacionMinutos']),
        LucideIcons.timer,
        AdminTheme.gold,
        'Desde el registro hasta la primera confirmación',
      ),
      _KpiData(
        'Clientes recurrentes',
        '${_asInt(resumen['clientesRecurrentes'])}',
        LucideIcons.userRoundCheck,
        AdminTheme.success,
        'Cuentas de la app con 2 o más reservas confirmadas o finalizadas',
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final ancho = constraints.maxWidth < 660
            ? constraints.maxWidth
            : (constraints.maxWidth - 18) / 2;
        return Wrap(
          spacing: 18,
          runSpacing: 14,
          children: cards
              .map(
                (card) => SizedBox(
                  width: ancho,
                  child: _KpiCard(data: card),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _anchoPanel(double maxWidth, Widget child) => SizedBox(
    width: maxWidth < 720 ? maxWidth : (maxWidth - 18) / 2,
    child: child,
  );

  List<Map<String, dynamic>> _filas(String clave) =>
      (_reporte?[clave] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  Map<String, dynamic> _mapa(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  int _asInt(dynamic value) =>
      value is num ? value.round() : int.tryParse('$value') ?? 0;
  double _asNum(dynamic value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

  String _formatoFecha(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String _formatoRangoCorto(DateTime inicio, DateTime fin) {
    const meses = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    final inicioTexto = '${inicio.day} ${meses[inicio.month - 1]}';
    final finTexto = '${fin.day} ${meses[fin.month - 1]}';
    if (inicio.year != fin.year) {
      return '$inicioTexto ${inicio.year} – $finTexto ${fin.year}';
    }
    return '$inicioTexto – $finTexto ${fin.year}';
  }

  String _etiquetaAgrupacion() => switch (_agrupacion) {
    'mes' => 'Reservas por mes',
    'periodo' => 'Total del periodo seleccionado',
    _ => 'Reservas por día',
  };

  String _duracion(dynamic value) {
    if (value == null) return '—';
    final minutes = _asNum(value).round();
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return remainder == 0 ? '${hours} h' : '${hours} h ${remainder} min';
  }

  String _mensaje(Object error) => error is StateError
      ? error.message
      : 'Ocurrió un error al cargar los reportes.';
}

class _CalendarioMes extends StatelessWidget {
  const _CalendarioMes({
    required this.mes,
    required this.inicio,
    required this.fin,
    required this.hoy,
    required this.esSelectorInicio,
    required this.onCambiarMes,
    required this.onSeleccionar,
  });

  final DateTime mes;
  final DateTime inicio;
  final DateTime fin;
  final DateTime hoy;
  final bool esSelectorInicio;
  final ValueChanged<DateTime> onCambiarMes;
  final ValueChanged<DateTime> onSeleccionar;

  static const _meses = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];
  static const _dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

  @override
  Widget build(BuildContext context) {
    final primero = DateTime(mes.year, mes.month, 1);
    final desplazamiento = primero.weekday - DateTime.monday;
    final diasDelMes = DateUtils.getDaysInMonth(mes.year, mes.month);
    final minimo = DateTime(2020, 1);
    final mesActual = DateTime(hoy.year, hoy.month);
    final anteriorDisponible = DateTime(mes.year, mes.month).isAfter(minimo);
    final siguienteDisponible = DateTime(
      mes.year,
      mes.month,
    ).isBefore(mesActual);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: BoxDecoration(
        color: AdminTheme.surface,
        border: Border.all(color: AdminTheme.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      esSelectorInicio ? 'Fecha de inicio' : 'Fecha de fin',
                      style: AdminTheme.bodyStyle.copyWith(fontSize: 11),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_meses[mes.month - 1]} ${mes.year}',
                      style: AdminTheme.subtitleStyle.copyWith(fontSize: 16),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Mes anterior',
                onPressed: anteriorDisponible
                    ? () => onCambiarMes(DateTime(mes.year, mes.month - 1))
                    : null,
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Mes siguiente',
                onPressed: siguienteDisponible
                    ? () => onCambiarMes(DateTime(mes.year, mes.month + 1))
                    : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final dia in _dias)
                Expanded(
                  child: Center(
                    child: Text(
                      dia,
                      style: AdminTheme.bodyStyle.copyWith(fontSize: 10),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 42,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: 34,
              mainAxisSpacing: 2,
              crossAxisSpacing: 2,
            ),
            itemBuilder: (context, index) {
              final numero = index - desplazamiento + 1;
              if (numero < 1 || numero > diasDelMes) {
                return const SizedBox.shrink();
              }
              final fecha = DateTime(mes.year, mes.month, numero);
              final deshabilitada = DateUtils.dateOnly(
                fecha,
              ).isAfter(DateUtils.dateOnly(hoy));
              final esInicio = DateUtils.isSameDay(fecha, inicio);
              final esFin = DateUtils.isSameDay(fecha, fin);
              final dentroDelRango =
                  fecha.isAfter(inicio) && fecha.isBefore(fin);
              final seleccionado = esInicio || esFin;
              return Tooltip(
                message:
                    '${numero.toString().padLeft(2, '0')}/${mes.month.toString().padLeft(2, '0')}/${mes.year}',
                child: Material(
                  color: seleccionado
                      ? AdminTheme.primaryColor
                      : dentroDelRango
                      ? AdminTheme.primaryLight
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(seleccionado ? 99 : 8),
                  child: InkWell(
                    onTap: deshabilitada ? null : () => onSeleccionar(fecha),
                    borderRadius: BorderRadius.circular(seleccionado ? 99 : 8),
                    child: Center(
                      child: Text(
                        '$numero',
                        style: AdminTheme.bodyStyle.copyWith(
                          fontSize: 12,
                          color: seleccionado
                              ? Colors.white
                              : deshabilitada
                              ? AdminTheme.textLight
                              : AdminTheme.textDark,
                          fontWeight: seleccionado
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _KpiData {
  const _KpiData(this.label, this.value, this.icon, this.color, this.note);
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String note;
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.data});
  final _KpiData data;

  @override
  Widget build(BuildContext context) => AdminSurface(
    padding: const EdgeInsets.all(18),
    radius: AdminTheme.mediumRadius,
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: data.color.withOpacity(.11),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(data.icon, color: data.color, size: 21),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.label,
                style: AdminTheme.bodyStyle.copyWith(fontSize: 12),
              ),
              const SizedBox(height: 3),
              Text(
                data.value,
                style: AdminTheme.titleStyle.copyWith(fontSize: 25),
              ),
              const SizedBox(height: 3),
              Text(
                data.note,
                style: AdminTheme.bodyStyle.copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.subtitle,
    required this.child,
  });
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => AdminSurface(
    padding: const EdgeInsets.fromLTRB(20, 19, 20, 20),
    radius: AdminTheme.mediumRadius,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AdminTheme.subtitleStyle.copyWith(fontSize: 17)),
        const SizedBox(height: 4),
        Text(subtitle, style: AdminTheme.bodyStyle.copyWith(fontSize: 12)),
        const SizedBox(height: 16),
        child,
      ],
    ),
  );
}

class _TrendBars extends StatelessWidget {
  const _TrendBars({
    required this.rows,
    required this.labelKey,
    required this.valueKey,
  });
  final List<Map<String, dynamic>> rows;
  final String labelKey;
  final String valueKey;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty)
      return const _EmptyChart(
        message: 'No hay reservas para el periodo seleccionado.',
      );
    final values = rows.map((row) => _number(row[valueKey])).toList();
    final max = values.fold<double>(1, (a, b) => math.max(a, b).toDouble());
    return Column(
      children: [
        SizedBox(
          height: 170,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < rows.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Tooltip(
                      message:
                          '${_fechaCorta(rows[i][labelKey])}: ${values[i].round()} reservas',
                      child: Semantics(
                        label:
                            '${_fechaCorta(rows[i][labelKey])}: ${values[i].round()} reservas',
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              '${values[i].round()}',
                              style: AdminTheme.bodyStyle.copyWith(
                                fontSize: 10,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: 120 * values[i] / max + 3,
                              decoration: BoxDecoration(
                                color: i == values.indexOf(max)
                                    ? AdminTheme.primaryColor
                                    : AdminTheme.primaryLight,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(5),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < rows.length; i++)
              Expanded(
                child: Text(
                  _indiceVisible(i, rows.length)
                      ? _fechaCorta(rows[i][labelKey])
                      : '',
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: AdminTheme.bodyStyle.copyWith(fontSize: 9),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Total: ${values.fold<double>(0, (sum, value) => sum + value).round()} reservas',
          style: AdminTheme.subtitleStyle.copyWith(fontSize: 12),
        ),
      ],
    );
  }
}

class _HorizontalBars extends StatelessWidget {
  const _HorizontalBars({required this.items, required this.empty});
  final List<_BarItem> items;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final visible = items.where((item) => item.value > 0).take(7).toList();
    if (visible.isEmpty) return _EmptyChart(message: empty);
    final max = visible
        .map((item) => item.value)
        .fold<double>(1, (a, b) => math.max(a, b).toDouble());
    return Column(
      children: [
        for (final item in visible)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(
              label: '${item.label}: ${item.detail ?? item.value.round()}',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AdminTheme.bodyStyle.copyWith(
                            color: AdminTheme.textDark,
                          ),
                        ),
                      ),
                      Text(
                        item.detail ?? '${item.value.round()}',
                        style: AdminTheme.subtitleStyle.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      minHeight: 8,
                      value: item.value / max,
                      backgroundColor: AdminTheme.surfaceMuted,
                      valueColor: AlwaysStoppedAnimation(item.color),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _DonutChart extends StatelessWidget {
  const _DonutChart({required this.items});
  final List<_BarItem> items;

  @override
  Widget build(BuildContext context) {
    final visibles = items.where((item) => item.value > 0).toList();
    final total = visibles.fold<double>(0, (sum, item) => sum + item.value);
    if (total == 0) {
      return const _EmptyChart(message: 'No hay datos para este periodo.');
    }

    final grafico = SizedBox(
      width: 158,
      height: 158,
      child: CustomPaint(
        painter: _DonutPainter(items: visibles, total: total),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${total.round()}',
                style: AdminTheme.titleStyle.copyWith(fontSize: 25),
              ),
              Text(
                'REGISTROS',
                style: AdminTheme.bodyStyle.copyWith(
                  fontSize: 9,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final leyenda = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in visibles)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: item.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AdminTheme.bodyStyle.copyWith(
                      fontSize: 12,
                      color: AdminTheme.textDark,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${item.value.round()}',
                  style: AdminTheme.subtitleStyle.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 370
          ? Column(children: [grafico, const SizedBox(height: 12), leyenda])
          : Row(
              children: [
                grafico,
                const SizedBox(width: 14),
                Expanded(child: leyenda),
              ],
            ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({required this.items, required this.total});
  final List<_BarItem> items;
  final double total;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = math.min(size.width, size.height).toDouble() * .15;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (math.min(size.width, size.height).toDouble() - stroke) / 2,
    );
    final base = Paint()
      ..color = AdminTheme.surfaceMuted
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);

    var inicio = -math.pi / 2;
    for (final item in items) {
      final barrido = math.pi * 2 * item.value / total;
      final paint = Paint()
        ..color = item.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, inicio, barrido, false, paint);
      inicio += barrido;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => true;
}

class _WeekdayBars extends StatelessWidget {
  const _WeekdayBars({required this.rows});
  final List<Map<String, dynamic>> rows;
  static const _days = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  @override
  Widget build(BuildContext context) {
    final map = {
      for (final row in rows) _int(row['diaSemana']): _number(row['reservas']),
    };
    return _HorizontalBars(
      items: List.generate(
        7,
        (index) => _BarItem(
          _days[index],
          map[index + 1] ?? 0,
          index > 3 ? AdminTheme.gold : AdminTheme.accentColor,
        ),
      ),
      empty: 'No hay demanda registrada en este periodo.',
    );
  }
}

class _HourChart extends StatelessWidget {
  const _HourChart({required this.rows});
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    final values = List<double>.filled(24, 0);
    for (final row in rows) {
      final hour = _int(row['hora']);
      if (hour >= 0 && hour < 24) values[hour] = _number(row['reservas']);
    }
    if (values.every((value) => value <= 0)) {
      return const _EmptyChart(
        message: 'No hay reservas por hora en este periodo.',
      );
    }
    final max = values.fold<double>(1, (a, b) => math.max(a, b).toDouble());
    return Column(
      children: [
        SizedBox(
          height: 142,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var hour = 0; hour < 24; hour++)
                Expanded(
                  child: Tooltip(
                    message:
                        '${hour.toString().padLeft(2, '0')}:00 · ${values[hour].round()} reservas',
                    child: Semantics(
                      label:
                          '${hour.toString().padLeft(2, '0')}:00, ${values[hour].round()} reservas',
                      child: Container(
                        height:
                            110 * values[hour] / max +
                            (values[hour] > 0 ? 3 : 0),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: values[hour] == max && values[hour] > 0
                              ? AdminTheme.primaryColor
                              : AdminTheme.accentSoft,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: const [
            Text('00:00'),
            Text('06:00'),
            Text('12:00'),
            Text('18:00'),
            Text('23:00'),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Distribución de reservas según hora de inicio',
          style: AdminTheme.bodyStyle.copyWith(fontSize: 12),
        ),
      ],
    );
  }
}

class _RatingTrend extends StatelessWidget {
  const _RatingTrend({required this.rows});
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty)
      return const _EmptyChart(message: 'No hay reseñas en este periodo.');
    final values = rows.map((row) => _number(row['promedio'])).toList();
    final max = math.max(5.0, values.fold<double>(0, math.max));
    return Column(
      children: [
        SizedBox(
          height: 138,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var index = 0; index < rows.length; index++)
                Expanded(
                  child: Tooltip(
                    message:
                        '${_fechaCorta(rows[index]['periodo'])}: ${values[index].toStringAsFixed(1)} / 5 · ${_int(rows[index]['cantidad'])} reseñas',
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          values[index].toStringAsFixed(1),
                          style: AdminTheme.bodyStyle.copyWith(fontSize: 10),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: 108 * values[index] / max + 3,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: AdminTheme.gold,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${rows.fold<int>(0, (total, row) => total + _int(row['cantidad']))} reseñas registradas',
          style: AdminTheme.subtitleStyle.copyWith(fontSize: 12),
        ),
      ],
    );
  }
}

class _RatingDistribution extends StatelessWidget {
  const _RatingDistribution({required this.rows});
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    final map = {
      for (final row in rows)
        _int(row['calificacion']): _number(row['cantidad']),
    };
    return _HorizontalBars(
      items: List.generate(5, (index) {
        final stars = index + 1;
        return _BarItem(
          '$stars ${stars == 1 ? 'estrella' : 'estrellas'}',
          map[stars] ?? 0,
          stars >= 4 ? AdminTheme.gold : AdminTheme.textLight,
        );
      }),
      empty: 'No hay calificaciones en este periodo.',
    );
  }
}

class _ComparacionCard extends StatelessWidget {
  const _ComparacionCard({
    required this.currentReservations,
    required this.currentPeople,
    required this.previousReservations,
    required this.previousPeople,
    required this.previousRange,
  });
  final int currentReservations;
  final int currentPeople;
  final int previousReservations;
  final int previousPeople;
  final Map<String, dynamic> previousRange;

  @override
  Widget build(BuildContext context) {
    final delta = currentReservations - previousReservations;
    final color = delta >= 0 ? AdminTheme.success : AdminTheme.error;
    final range =
        '${_fechaCorta(previousRange['desde'])} – ${_fechaCorta(previousRange['hasta'])}';
    return AdminSurface(
      padding: const EdgeInsets.all(20),
      radius: AdminTheme.mediumRadius,
      child: LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: 30,
          runSpacing: 16,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: constraints.maxWidth < 600 ? constraints.maxWidth : 280,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Comparación de periodos',
                    style: AdminTheme.subtitleStyle.copyWith(fontSize: 17),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Periodo anterior: $range',
                    style: AdminTheme.bodyStyle.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
            _ComparacionDato(
              label: 'Reservas',
              actual: currentReservations,
              anterior: previousReservations,
              color: color,
            ),
            _ComparacionDato(
              label: 'Comensales',
              actual: currentPeople,
              anterior: previousPeople,
              color: AdminTheme.accentColor,
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                color: color.withOpacity(.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${delta >= 0 ? '+' : ''}$delta reservas',
                style: AdminTheme.subtitleStyle.copyWith(
                  fontSize: 12,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparacionDato extends StatelessWidget {
  const _ComparacionDato({
    required this.label,
    required this.actual,
    required this.anterior,
    required this.color,
  });
  final String label;
  final int actual;
  final int anterior;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: AdminTheme.bodyStyle.copyWith(fontSize: 12)),
      const SizedBox(height: 4),
      Text(
        '$actual',
        style: AdminTheme.titleStyle.copyWith(fontSize: 21, color: color),
      ),
      Text(
        'antes: $anterior',
        style: AdminTheme.bodyStyle.copyWith(fontSize: 11),
      ),
    ],
  );
}

class _NotaInformativa extends StatelessWidget {
  const _NotaInformativa({required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AdminTheme.surfaceMuted,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 17, color: AdminTheme.accentColor),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            texto,
            style: AdminTheme.bodyStyle.copyWith(fontSize: 12),
          ),
        ),
      ],
    ),
  );
}

class _NotaMetodo extends StatelessWidget {
  const _NotaMetodo({required this.clientes, required this.promedio});
  final int clientes;
  final dynamic promedio;

  @override
  Widget build(BuildContext context) {
    final minutos = promedio == null ? null : _number(promedio).round();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      decoration: BoxDecoration(
        color: AdminTheme.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        'Clientes recurrentes: $clientes cuentas de la app con 2 o más reservas confirmadas o finalizadas. '
        'El promedio de confirmación considera reservas con fecha de confirmación registrada${minutos == null ? '' : ', aproximadamente $minutos minutos'}; las fechas históricas anteriores al registro de ese dato pueden aparecer sin promedio. '
        'La utilización estima los minutos reservados frente a la capacidad de mesas calculada con los horarios regulares de atención.',
        style: AdminTheme.bodyStyle.copyWith(fontSize: 11),
      ),
    );
  }
}

class _FiltroEtiqueta extends StatelessWidget {
  const _FiltroEtiqueta({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 0),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: AdminTheme.surfaceMuted,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AdminTheme.bodyStyle.copyWith(fontSize: 10)),
        const SizedBox(height: 2),
        Text(value, style: AdminTheme.subtitleStyle.copyWith(fontSize: 13)),
      ],
    ),
  );
}

class _BarItem {
  const _BarItem(this.label, this.value, this.color, {this.detail});
  final String label;
  final double value;
  final Color color;
  final String? detail;
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AdminTheme.errorSoft,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(LucideIcons.circleAlert, color: AdminTheme.error, size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: AdminTheme.bodyStyle.copyWith(color: AdminTheme.error),
          ),
        ),
      ],
    ),
  );
}

class _EmptyChart extends StatelessWidget {
  const _EmptyChart({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 130,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LucideIcons.chartNoAxesColumn,
            color: AdminTheme.textLight,
            size: 24,
          ),
          const SizedBox(height: 9),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AdminTheme.bodyStyle.copyWith(fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

class _MensajeEstado extends StatelessWidget {
  const _MensajeEstado({
    required this.icon,
    required this.title,
    required this.message,
  });
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: AdminTheme.accentColor),
          const SizedBox(height: 12),
          Text(
            title,
            style: AdminTheme.titleStyle.copyWith(fontSize: 23),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: AdminTheme.bodyStyle,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

double _number(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
int _int(dynamic value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;

bool _indiceVisible(int index, int length) {
  if (length <= 7) return true;
  final salto = (length / 6).ceil();
  return index == 0 || index == length - 1 || index % salto == 0;
}

String _fechaCorta(dynamic value) {
  if (value == null) return '';
  final parsed = DateTime.tryParse(value.toString());
  if (parsed == null) return value.toString();
  return '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}';
}
