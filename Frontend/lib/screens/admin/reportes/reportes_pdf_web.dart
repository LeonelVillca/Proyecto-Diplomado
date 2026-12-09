import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:frontend/core/utils/network/api_endpoints.dart';
import 'package:universal_html/html.dart' as html;

Future<void> exportarReportePdfWeb(
  Map<String, dynamic> reporte, {
  required String usuario,
}) async {
  final restaurante = _map(reporte['restaurante']);
  final resumen = _map(reporte['resumen']);
  final filtros = _map(reporte['filtros']);
  final comparacion = _map(reporte['comparacion']);
  final generado = DateTime.now();
  final nombre = restaurante['nombre']?.toString() ?? 'Restaurante';
  final logo = _resolverLogo(restaurante['logo']?.toString() ?? '');
  final htmlReport = _documento(
    restaurante: nombre,
    logo: logo,
    usuario: usuario,
    generado: generado,
    filtros: filtros,
    resumen: resumen,
    comparacion: comparacion,
    reporte: reporte,
  );

  final ventana = html.window.open('', '_blank');
  if (ventana == null) {
    throw StateError('El navegador bloqueó la ventana de impresión.');
  }
  final blob = html.Blob([htmlReport], 'text/html;charset=utf-8');
  final url = html.Url.createObjectUrlFromBlob(blob);
  ventana.location.href = url;
}

String _resolverLogo(String valor) {
  final original = valor.trim();
  if (original.isEmpty) return '';
  final uri = Uri.tryParse(original);
  if (uri == null) return '';
  if (uri.hasScheme) return original;
  return Uri.parse(ApiEndpoints.baseUrl).resolve(original).toString();
}

String _documento({
  required String restaurante,
  required String logo,
  required String usuario,
  required DateTime generado,
  required Map<String, dynamic> filtros,
  required Map<String, dynamic> resumen,
  required Map<String, dynamic> comparacion,
  required Map<String, dynamic> reporte,
}) {
  final periodo = '${_fecha(filtros['desde'])} – ${_fecha(filtros['hasta'])}';
  final periodoAnterior = _map(comparacion['periodoAnterior']);
  final reservasAnteriores = _map(comparacion['reservas']);
  final resenasAnteriores = _map(comparacion['resenas']);
  final agrupacion = _texto(filtros['agrupacion']);
  final origen = _canal(_texto(filtros['origen']));
  final estado = _estado(_texto(filtros['estado']));
  final monograma = _escape(
    restaurante.isEmpty ? 'M' : restaurante[0].toUpperCase(),
  );
  final logoHtml = logo.isEmpty
      ? '<div class="monograma">$monograma</div>'
      : '<div class="logo-wrap"><img class="logo" src="${_escape(logo)}" alt="Logotipo de ${_escape(restaurante)}" onerror="this.style.display=\'none\';this.nextElementSibling.style.display=\'grid\'"><div class="monograma logo-fallback">$monograma</div></div>';

  final estados = <(String, dynamic, String)>[
    ('Confirmadas', resumen['confirmadas'], '#1F7A4D'),
    ('Pendientes', resumen['pendientes'], '#C08A2D'),
    ('Rechazadas', resumen['rechazadas'], '#A99D91'),
    ('Canceladas', resumen['canceladas'], '#BE4B24'),
    ('Finalizadas', resumen['finalizadas'], '#55684B'),
    ('Inasistencias', resumen['inasistencias'], '#C0341B'),
  ];
  final calificaciones = List.generate(5, (index) {
    final estrellas = index + 1;
    final filas = _filas(reporte['distribucionResenas']);
    final fila = filas.where((row) => _n(row['calificacion']) == estrellas);
    return (
      '$estrellas ${estrellas == 1 ? 'estrella' : 'estrellas'}',
      fila.isEmpty ? 0 : fila.first['cantidad'],
      estrellas >= 4 ? '#C08A2D' : '#BE6C4A',
    );
  });
  final kpis = [
    (
      'Reservas',
      _n(resumen['totalReservas']).toString(),
      'En el periodo seleccionado',
      '#BE4B24',
    ),
    (
      'Comensales',
      _n(resumen['personas']).toString(),
      'Personas asociadas a las reservas',
      '#55684B',
    ),
    (
      'Utilización de mesas',
      '${_num(resumen['utilizacionPorcentaje']).toStringAsFixed(1)}%',
      'Estimación según horarios regulares',
      '#1F7A4D',
    ),
    (
      'Confirmación promedio',
      _minutos(resumen['promedioConfirmacionMinutos']),
      'Desde el registro hasta la confirmación',
      '#C08A2D',
    ),
    (
      'Clientes recurrentes',
      _n(resumen['clientesRecurrentes']).toString(),
      'Cuentas con reservas confirmadas o finalizadas',
      '#55684B',
    ),
    (
      'Calificación media',
      _calificacion(resumen['calificacionMedia'], resumen['cantidadResenas']),
      '${_n(resumen['cantidadResenas'])} ${_n(resumen['cantidadResenas']) == 1 ? 'reseña' : 'reseñas'} en el periodo',
      '#BE4B24',
    ),
  ];

  return '''<!doctype html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Reporte · ${_escape(restaurante)}</title>
<style>
  @page { size: A4 landscape; margin: 12mm 12mm 18mm; @bottom-right { content: "Página " counter(page) " de " counter(pages); color: #756a60; font: 9pt Arial, sans-serif; } }
  :root { --ink:#26201a; --muted:#6f6259; --light:#a99d91; --line:#eae1d3; --soft:#f7f1e5; --cream:#faf5ec; --terra:#be4b24; --olive:#55684b; }
  * { box-sizing:border-box; }
  body { margin:0; color:var(--ink); background:#eee8dd; font:10pt Arial, sans-serif; }
  .sheet { width:min(1220px,calc(100% - 48px)); margin:26px auto; padding:34px; background:white; border:1px solid var(--line); border-radius:20px; box-shadow:0 12px 38px #26201a1c; }
  .header { display:flex; align-items:center; gap:16px; padding-bottom:20px; border-bottom:2px solid var(--line); }
  .logo-wrap,.monograma { flex:0 0 62px; width:62px; height:62px; border-radius:16px; }
  .logo-wrap { position:relative; display:grid; place-items:center; overflow:hidden; background:var(--cream); border:1px solid var(--line); }
  .logo { width:100%; height:100%; object-fit:contain; padding:5px; }
  .monograma { display:grid; place-items:center; background:var(--olive); color:#fff; font:bold 24pt Georgia,serif; }
  .logo-fallback { display:none; position:absolute; inset:0; }
  .brand { min-width:0; }
  .eyebrow { margin-bottom:5px; color:var(--terra); font-size:8pt; font-weight:bold; letter-spacing:1.4px; text-transform:uppercase; }
  h1 { margin:0; font:600 23pt Georgia,serif; letter-spacing:-.3px; }
  .restaurant { margin-top:4px; color:var(--muted); font-size:10pt; }
  .meta { margin-left:auto; padding-left:18px; color:var(--muted); text-align:right; font-size:8.5pt; line-height:1.6; }
  .meta strong { color:var(--ink); }
  .filterbar { display:flex; flex-wrap:wrap; gap:8px; padding:15px 0 18px; }
  .filter { padding:7px 11px; border:1px solid var(--line); border-radius:99px; background:var(--cream); color:var(--muted); font-size:8.5pt; }
  .filter b { color:var(--ink); }
  .kpis { display:grid; grid-template-columns:repeat(3,minmax(0,1fr)); gap:10px; margin-bottom:16px; }
  .kpi { position:relative; min-height:82px; padding:13px 15px 12px 18px; overflow:hidden; border:1px solid var(--line); border-radius:14px; background:#fff; }
  .kpi:before { position:absolute; inset:0 auto 0 0; width:4px; background:var(--tone); content:""; }
  .kpi-label { display:block; color:var(--muted); font-size:8.5pt; }
  .kpi-value { display:block; margin:4px 0 2px; font:600 20pt Georgia,serif; }
  .kpi-note { display:block; color:var(--light); font-size:7.5pt; }
  .grid { display:grid; grid-template-columns:repeat(2,minmax(0,1fr)); gap:12px; }
  section { min-width:0; padding:15px 16px; border:1px solid var(--line); border-radius:15px; background:#fff; break-inside:avoid; }
  section.wide { grid-column:1 / -1; }
  h2 { margin:0; font:600 13pt Georgia,serif; }
  .section-note { margin:4px 0 13px; color:var(--muted); font-size:8pt; line-height:1.4; }
  .donut-layout { display:flex; align-items:center; gap:18px; min-height:170px; }
  .donut { flex:0 0 168px; width:168px; height:168px; }
  .legend { flex:1; min-width:0; }
  .legend-row { display:flex; align-items:center; gap:8px; padding:5px 0; border-bottom:1px solid #f3eee5; }
  .dot { width:9px; height:9px; flex:0 0 9px; border-radius:50%; }
  .legend-label { flex:1; color:var(--muted); font-size:8.5pt; }
  .legend-value { color:var(--ink); font-weight:bold; font-size:9pt; }
  .barrow { display:grid; grid-template-columns:minmax(78px,140px) minmax(70px,1fr) 52px; align-items:center; gap:9px; margin:9px 0; break-inside:avoid; }
  .barlabel { overflow:hidden; color:var(--muted); font-size:8pt; text-overflow:ellipsis; white-space:nowrap; }
  .track { height:9px; overflow:hidden; border-radius:99px; background:var(--soft); }
  .fill { height:100%; min-width:0; border-radius:99px; background:linear-gradient(90deg,#ce6033,var(--terra)); }
  .barvalue { color:var(--ink); text-align:right; font-size:8.5pt; font-weight:bold; }
  .empty { display:grid; min-height:105px; place-items:center; color:var(--light); font-size:9pt; text-align:center; }
  .period-total { display:flex; align-items:center; gap:14px; min-height:125px; padding:18px; border-radius:13px; background:var(--cream); }
  .period-total strong { color:var(--terra); font:600 31pt Georgia,serif; }
  .period-total span { color:var(--muted); line-height:1.5; }
  table { width:100%; border-collapse:collapse; font-size:8.5pt; }
  th,td { padding:8px 9px; border-bottom:1px solid #f1eadd; text-align:left; }
  th { background:var(--cream); color:var(--muted); font-size:7.8pt; font-weight:600; }
  td:last-child,th:last-child { text-align:right; }
  .compare { display:grid; grid-template-columns:repeat(2,minmax(0,1fr)); gap:12px; }
  .compare-item { padding:14px 16px; border:1px solid var(--line); border-radius:13px; background:var(--cream); }
  .compare-title { color:var(--muted); font-size:8.5pt; }
  .compare-numbers { display:flex; flex-wrap:wrap; gap:22px; margin-top:8px; }
  .compare-metric small { display:block; color:var(--muted); font-size:7.5pt; }
  .compare-metric strong { display:block; margin-top:3px; font:600 17pt Georgia,serif; }
  .foot { margin:14px 0 0; padding-top:10px; border-top:1px solid var(--line); color:var(--muted); font-size:7.5pt; line-height:1.5; }
  @media screen and (max-width:760px) { .sheet { width:calc(100% - 20px); padding:20px; } .header { align-items:flex-start; flex-wrap:wrap; } .meta { width:100%; margin:4px 0 0 78px; padding:0; text-align:left; } .grid { grid-template-columns:1fr; } section.wide { grid-column:auto; } .kpis { grid-template-columns:repeat(2,minmax(0,1fr)); } }
  @media print { html,body { background:#fff; } body { -webkit-print-color-adjust:exact; print-color-adjust:exact; } .sheet { width:auto; max-width:none; margin:0; padding:0; border:0; border-radius:0; box-shadow:none; } .grid { display:block; font-size:0; } .grid > section { display:inline-block; vertical-align:top; width:calc(50% - 5px); margin:0 5px 9px 0; padding:10px; font-size:9pt; } .grid > section.wide { width:100%; margin-right:0; } .barrow { margin:6px 0; } th,td { padding:5px 7px; } .section-note { margin-bottom:9px; } .donut-layout { min-height:140px; } .donut { flex-basis:140px; width:140px; height:140px; } }
</style></head><body>
<main class="sheet">
  <header class="header">$logoHtml<div class="brand"><div class="eyebrow">Mesa Chapaca · Informe de gestión</div><h1>Reporte de reservas y demanda</h1><div class="restaurant">${_escape(restaurante)}</div></div><div class="meta"><strong>Generado por:</strong> ${_escape(usuario)}<br><strong>Fecha y hora:</strong> ${_fechaHora(generado)}<br><strong>Periodo:</strong> ${_escape(periodo)}</div></header>
  <div class="filterbar"><span class="filter"><b>Restaurante</b> · ${_escape(restaurante)}</span><span class="filter"><b>Agrupación</b> · ${_escape(_agrupacion(agrupacion))}</span><span class="filter"><b>Canal</b> · ${_escape(origen)}</span><span class="filter"><b>Estado</b> · ${_escape(estado)}</span></div>
  <div class="kpis">${kpis.map((item) => '<div class="kpi" style="--tone:${item.$4}"><span class="kpi-label">${_escape(item.$1)}</span><strong class="kpi-value">${_escape(item.$2)}</strong><span class="kpi-note">${_escape(item.$3)}</span></div>').join()}</div>
  <div class="grid">
    <section><h2>Estados de las reservas</h2><p class="section-note">Distribución de solicitudes en el periodo.</p>${_donut(estados, _n(resumen['totalReservas']))}</section>
    <section><h2>Reservas por periodo</h2><p class="section-note">${_escape(_agrupacion(agrupacion))} · valores y cantidades registrados.</p>${_graficoPeriodos(reporte['reservasPorPeriodo'], agrupacion)}</section>
    <section><h2>Días de mayor demanda</h2><p class="section-note">Reservas por día de la semana.</p>${_barrasDias(reporte['demandaPorDia'])}</section>
    <section><h2>Horas con más reservas</h2><p class="section-note">Distribución según la hora de inicio reservada.</p>${_tablaHoras(reporte['demandaPorHora'])}</section>
    <section><h2>Utilización de mesas</h2><p class="section-note">Porcentaje estimado y tiempo reservado por mesa.</p>${_usoMesas(reporte['usoMesas'])}</section>
    <section><h2>Motivos de cancelación</h2><p class="section-note">Causas registradas para las reservas canceladas.</p>${_barras(_filas(reporte['motivosCancelacion']), clave: 'motivo', campo: 'cantidad')}</section>
    <section><h2>Tendencia de reseñas</h2><p class="section-note">Promedio de calificación y cantidad de reseñas: ${_escape(_agrupacion(agrupacion).toLowerCase())}.</p>${_tendenciaResenas(reporte['tendenciaResenas'], agrupacion)}</section>
    <section><h2>Calificaciones recibidas</h2><p class="section-note">Distribución de reseñas según su puntuación.</p>${_donut(calificaciones, _n(resumen['cantidadResenas']))}</section>
    <section class="wide"><h2>Comparación de periodos</h2><p class="section-note">Periodo anterior de igual duración: ${_escape(_fecha(periodoAnterior['desde']))} – ${_escape(_fecha(periodoAnterior['hasta']))}.</p>${_comparacion(resumen, reservasAnteriores, resenasAnteriores)}</section>
  </div>
  <p class="foot">Las reservas se agrupan por fecha programada. La utilización de mesas es una estimación basada en minutos reservados y horarios regulares de atención. Los clientes recurrentes son cuentas de la aplicación con dos o más reservas confirmadas o finalizadas. El promedio de confirmación utiliza las reservas con fecha de confirmación registrada; en reservas anteriores puede no haber datos.</p>
</main>
<script>
window.addEventListener('load', function(){
  const imagenes = Array.from(document.images).map(img => img.complete ? Promise.resolve() : new Promise(resolve => { img.onload = resolve; img.onerror = resolve; }));
  const limite = new Promise(resolve => setTimeout(resolve, 2500));
  Promise.race([Promise.all(imagenes), limite]).then(() => setTimeout(() => window.print(), 250));
});
</script>
</body></html>''';
}

String _donut(List<(String, dynamic, String)> items, int total) {
  final suma = items.fold<int>(0, (valor, item) => valor + _n(item.$2));
  if (suma == 0)
    return '<div class="empty">No hay datos para este periodo.</div>';
  const radio = 48.0;
  const longitud = 2 * math.pi * radio;
  var recorrido = 0.0;
  final segmentos = items.where((item) => _n(item.$2) > 0).map((item) {
    final valor = _n(item.$2);
    final tramo = longitud * valor / suma;
    final svg =
        '<circle cx="60" cy="60" r="$radio" fill="none" stroke="${item.$3}" stroke-width="16" stroke-dasharray="${tramo.toStringAsFixed(2)} ${longitud.toStringAsFixed(2)}" stroke-dashoffset="-${recorrido.toStringAsFixed(2)}" transform="rotate(-90 60 60)"/>';
    recorrido += tramo;
    return svg;
  }).join();
  final leyenda = items
      .map(
        (item) =>
            '<div class="legend-row"><span class="dot" style="background:${item.$3}"></span><span class="legend-label">${_escape(item.$1)}</span><strong class="legend-value">${_n(item.$2)}</strong></div>',
      )
      .join();
  return '<div class="donut-layout"><svg class="donut" viewBox="0 0 120 120" role="img" aria-label="Distribución, total $total"><circle cx="60" cy="60" r="$radio" fill="none" stroke="#f1eadd" stroke-width="16"/>$segmentos<text x="60" y="57" text-anchor="middle" fill="#26201a" font-family="Georgia,serif" font-size="20" font-weight="bold">$total</text><text x="60" y="72" text-anchor="middle" fill="#6f6259" font-family="Arial,sans-serif" font-size="6" letter-spacing="1">TOTAL</text></svg><div class="legend">$leyenda</div></div>';
}

String _graficoPeriodos(dynamic datos, String agrupacion) {
  final filas = _filas(datos);
  if (filas.isEmpty)
    return '<div class="empty">No hay reservas para este periodo.</div>';
  if (agrupacion == 'periodo') {
    final personas = filas.fold<int>(
      0,
      (total, fila) => total + _n(fila['personas']),
    );
    final reservas = filas.fold<int>(
      0,
      (total, fila) => total + _n(fila['reservas']),
    );
    return '<div class="period-total"><strong>$reservas</strong><span>reservas en el periodo completo<br>$personas comensales registrados</span></div>';
  }
  return _barras(
    filas,
    clave: 'periodo',
    campo: 'reservas',
    etiqueta: (valor) => _periodo(valor, agrupacion),
  );
}

String _tendenciaResenas(dynamic datos, String agrupacion) {
  final filas = _filas(datos);
  if (filas.isEmpty)
    return '<div class="empty">No hay reseñas para este periodo.</div>';
  final barras = filas
      .map(
        (fila) => {
          'label': _periodo(fila['periodo'], agrupacion),
          'value': _num(fila['promedio']),
          'color': '#BE4B24',
        },
      )
      .toList();
  final tabla = _tabla(
    filas
        .map(
          (fila) => {
            'periodo': _periodo(fila['periodo'], agrupacion),
            'cantidad': fila['cantidad'],
          },
        )
        .toList(),
    ['periodo', 'cantidad'],
    ['Periodo', 'Reseñas'],
  );
  return '${_barras(barras, sufijo: ' / 5')}$tabla';
}

String _usoMesas(dynamic datos) {
  final filas = _filas(datos);
  if (filas.isEmpty)
    return '<div class="empty">No hay mesas disponibles para mostrar.</div>';
  final barras = filas
      .map(
        (fila) => {
          'label': _nombreMesa(fila['mesa']),
          'value': _num(fila['porcentaje']),
          'color': '#55684B',
        },
      )
      .toList();
  final detalles = filas
      .map(
        (fila) => {
          'mesa': _nombreMesa(fila['mesa']),
          'reservas': _n(fila['reservas']),
          'minutos': _n(fila['minutos']),
        },
      )
      .toList();
  return '${_barras(barras, sufijo: '%')}${_tabla(detalles, ['mesa', 'reservas', 'minutos'], ['Mesa', 'Reservas', 'Minutos reservados'])}';
}

String _comparacion(
  Map<String, dynamic> actual,
  Map<String, dynamic> anterior,
  Map<String, dynamic> resenasAnteriores,
) {
  final actualReservas = _n(actual['totalReservas']);
  final anteriorReservas = _n(anterior['reservas']);
  final variacion = actualReservas - anteriorReservas;
  final signo = variacion > 0 ? '+' : '';
  final resumenVariacion = anteriorReservas == 0
      ? 'Sin periodo anterior comparable'
      : '$signo$variacion reservas respecto al periodo anterior';
  final anteriores = [
    {
      'dato': 'Reservas',
      'actual': actualReservas,
      'anterior': anteriorReservas,
    },
    {
      'dato': 'Comensales',
      'actual': _n(actual['personas']),
      'anterior': _n(anterior['personas']),
    },
    {
      'dato': 'Calificación media',
      'actual': _calificacion(
        actual['calificacionMedia'],
        actual['cantidadResenas'],
      ),
      'anterior': _calificacion(
        resenasAnteriores['promedio'],
        resenasAnteriores['cantidad'],
      ),
    },
  ];
  return '<div class="compare"><div class="compare-item"><div class="compare-title">Periodo actual</div><div class="compare-numbers"><div class="compare-metric"><small>Reservas</small><strong>$actualReservas</strong></div><div class="compare-metric"><small>Comensales</small><strong>${_n(actual['personas'])}</strong></div><div class="compare-metric"><small>Calificación</small><strong>${_calificacion(actual['calificacionMedia'], actual['cantidadResenas'])}</strong></div></div></div><div class="compare-item"><div class="compare-title">Periodo anterior</div><div class="compare-numbers"><div class="compare-metric"><small>Reservas</small><strong>$anteriorReservas</strong></div><div class="compare-metric"><small>Comensales</small><strong>${_n(anterior['personas'])}</strong></div><div class="compare-metric"><small>Calificación</small><strong>${_calificacion(resenasAnteriores['promedio'], resenasAnteriores['cantidad'])}</strong></div></div></div></div><p class="section-note">${_escape(resumenVariacion)}</p>${_tabla(anteriores, ['dato', 'actual', 'anterior'], ['Indicador', 'Actual', 'Anterior'])}';
}

String _barras(
  List<Map<String, dynamic>> filas, {
  String? clave,
  String? campo,
  String sufijo = '',
  String Function(dynamic)? etiqueta,
}) {
  if (filas.isEmpty ||
      filas.every(
        (fila) => _num(campo == null ? fila['value'] : fila[campo]) <= 0,
      )) {
    return '<div class="empty">No hay datos para este periodo.</div>';
  }
  final valorKey = campo ?? 'value';
  final etiquetaKey = clave ?? 'label';
  final maximo = filas
      .map((fila) => _num(fila[valorKey]))
      .fold<num>(1, (a, b) => a > b ? a : b);
  return filas.map((fila) {
    final valor = _num(fila[valorKey]);
    final texto = etiqueta == null
        ? _texto(fila[etiquetaKey])
        : etiqueta(fila[etiquetaKey]);
    final porcentaje = (100 * valor / maximo).clamp(0, 100);
    final mostrado = sufijo == '%' || sufijo.replaceAll(' ', '').contains('/5')
        ? valor.toStringAsFixed(1)
        : _n(valor).toString();
    final color = fila['color']?.toString() ?? '#BE4B24';
    return '<div class="barrow"><span class="barlabel">${_escape(texto)}</span><div class="track"><div class="fill" style="width:$porcentaje%;background:$color"></div></div><strong class="barvalue">$mostrado$sufijo</strong></div>';
  }).join();
}

String _barrasDias(dynamic datos) {
  final filas = _filas(datos);
  const dias = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];
  final valores = <int, int>{
    for (final fila in filas) _n(fila['diaSemana']): _n(fila['reservas']),
  };
  if (valores.values.every((value) => value == 0))
    return '<div class="empty">No hay reservas por día para este periodo.</div>';
  final maximo = valores.values.fold<int>(1, (a, b) => a > b ? a : b);
  return dias.asMap().entries.map((entry) {
    final valor = valores[entry.key + 1] ?? 0;
    return _filaBarra(entry.value, valor, maximo);
  }).join();
}

String _tablaHoras(dynamic datos) {
  final filas = _filas(datos);
  if (filas.isEmpty)
    return '<div class="empty">No hay reservas por hora para este periodo.</div>';
  final maximo = filas
      .map((fila) => _n(fila['reservas']))
      .fold<int>(1, (a, b) => a > b ? a : b);
  return filas.map((fila) {
    final hora = _n(fila['hora']).toString().padLeft(2, '0');
    return _filaBarra('$hora:00', _n(fila['reservas']), maximo);
  }).join();
}

String _filaBarra(String etiqueta, num valor, num maximo) {
  final porcentaje = maximo == 0 ? 0 : (100 * valor / maximo).clamp(0, 100);
  return '<div class="barrow"><span class="barlabel">${_escape(etiqueta)}</span><div class="track"><div class="fill" style="width:$porcentaje%"></div></div><strong class="barvalue">${_n(valor)}</strong></div>';
}

String _agrupacion(String valor) => switch (valor) {
  'dia' => 'Por día',
  'mes' => 'Por mes',
  'periodo' => 'Periodo completo',
  _ => 'Por día',
};

String _canal(String valor) => switch (valor) {
  'app' => 'Aplicación',
  'telefono' => 'Teléfono',
  'whatsapp' => 'WhatsApp',
  'presencial' => 'Presencial',
  'todos' => 'Todos',
  _ => valor,
};

String _estado(String valor) => switch (valor) {
  'todos' => 'Todos',
  'no_asistio' => 'No asistió',
  _ => valor.isEmpty ? 'Todos' : valor[0].toUpperCase() + valor.substring(1),
};

String _periodo(dynamic valor, String agrupacion) {
  if (agrupacion == 'periodo') return 'Periodo completo';
  final texto = valor?.toString() ?? '';
  if (texto.length < 10) return texto;
  final y = int.tryParse(texto.substring(0, 4));
  final m = int.tryParse(texto.substring(5, 7));
  final d = int.tryParse(texto.substring(8, 10));
  if (y == null || m == null || d == null || m < 1 || m > 12) return texto;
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
  return agrupacion == 'mes'
      ? '${meses[m - 1]} $y'
      : '${d.toString().padLeft(2, '0')}/${m.toString().padLeft(2, '0')}/$y';
}

String _fecha(dynamic valor) {
  final texto = valor?.toString() ?? '';
  if (texto.length < 10) return texto;
  final y = texto.substring(0, 4);
  final m = texto.substring(5, 7);
  final d = texto.substring(8, 10);
  return '$d/$m/$y';
}

List<Map<String, dynamic>> _filas(dynamic value) => value is List
    ? value
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList()
    : <Map<String, dynamic>>[];

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
String _texto(dynamic value) => value?.toString() ?? '—';
int _n(dynamic value) =>
    value is num ? value.round() : int.tryParse('$value') ?? 0;
num _num(dynamic value) => value is num ? value : num.tryParse('$value') ?? 0;
String _minutos(dynamic value) {
  if (value == null) return '—';
  final minutes = _n(value);
  return minutes < 60
      ? '$minutes min'
      : '${minutes ~/ 60} h ${minutes % 60} min';
}

String _tabla(dynamic datos, List<String> campos, List<String> titulos) {
  final rows = _filas(datos);
  if (rows.isEmpty)
    return '<div class="empty">No hay datos para mostrar.</div>';
  final head = titulos.map((item) => '<th>${_escape(item)}</th>').join();
  final body = rows
      .map(
        (row) =>
            '<tr>${campos.map((campo) => '<td>${_escape(_texto(row[campo]))}</td>').join()}</tr>',
      )
      .join();
  return '<table><thead><tr>$head</tr></thead><tbody>$body</tbody></table>';
}

String _escape(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

String _fechaHora(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

String _nombreMesa(dynamic valor) {
  final nombre = _texto(valor).trim();
  return RegExp(r'^mesa\b', caseSensitive: false).hasMatch(nombre)
      ? nombre
      : 'Mesa $nombre';
}

String _calificacion(dynamic promedio, dynamic cantidad) => _n(cantidad) == 0
    ? 'Sin reseñas'
    : '${_num(promedio).toStringAsFixed(1)} / 5';
