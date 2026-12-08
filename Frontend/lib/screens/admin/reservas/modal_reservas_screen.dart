import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frontend/core/admin/theme_admin.dart';
import 'package:frontend/core/utils/network/api_endpoints.dart';
import 'package:frontend/screens/movil/reservations/reservation_schedule.dart';
import 'package:frontend/services/shared/secure_http.dart' as http;
import 'package:lucide_icons_flutter/lucide_icons.dart';

class NuevaReservaCreada {
  const NuevaReservaCreada({
    required this.nombre,
    required this.fecha,
    required this.hora,
  });
  final String nombre;
  final DateTime fecha;
  final String hora;
}

Future<NuevaReservaCreada?> mostrarModalNuevaReserva(
  BuildContext context, {
  required int idRestaurante,
  required String token,
}) => showGeneralDialog<NuevaReservaCreada>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Cerrar nueva reserva',
  barrierColor: const Color(0x7326201A),
  transitionDuration: const Duration(milliseconds: 300),
  pageBuilder: (dialogContext, _, _) {
    final media = MediaQuery.of(dialogContext);
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
      child: SafeArea(
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            18 + media.viewInsets.bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 600,
                maxHeight: media.size.height - media.viewInsets.bottom - 36,
              ),
              child: ModalReservasScreen(
                idRestaurante: idRestaurante,
                token: token,
              ),
            ),
          ),
        ),
      ),
    );
  },
  transitionBuilder: (_, animation, _, child) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: const Cubic(.3, .9, .3, 1),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, .045),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: .97, end: 1).animate(curved),
          child: child,
        ),
      ),
    );
  },
);

class ModalReservasScreen extends StatefulWidget {
  const ModalReservasScreen({
    super.key,
    required this.idRestaurante,
    required this.token,
  });
  final int idRestaurante;
  final String token;

  @override
  State<ModalReservasScreen> createState() => _ModalReservasScreenState();
}

class _MesaDisponible {
  const _MesaDisponible(this.id, this.numero, this.capacidad);
  final int id;
  final String numero;
  final int capacidad;
}

class _ModalReservasScreenState extends State<ModalReservasScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _telefono = TextEditingController();
  final _personas = TextEditingController(text: '2');
  final _fechaTexto = TextEditingController();
  final _horaTexto = TextEditingController();
  final _comentario = TextEditingController();
  final _nombreFocus = FocusNode();
  Timer? _personasTimer;
  DateTime? _fecha;
  TimeOfDay? _hora;
  String _origen = 'telefono';
  int? _idMesa;
  List<_MesaDisponible> _mesas = [];
  int _solicitudMesas = 0;
  bool _cargandoMesas = false;
  bool _guardando = false;
  bool _mostrarErrores = false;
  String? _errorMesas;
  List<WeeklyHours> _horariosSemana = [];
  List<HoursException> _excepcionesHorario = [];
  bool _horariosCargados = false;
  bool _cargandoHorarios = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nombreFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _personasTimer?.cancel();
    for (final controller in [
      _nombre,
      _telefono,
      _personas,
      _fechaTexto,
      _horaTexto,
      _comentario,
    ]) {
      controller.dispose();
    }
    _nombreFocus.dispose();
    super.dispose();
  }

  String _fechaApi(DateTime fecha) =>
      '${fecha.year.toString().padLeft(4, '0')}-'
      '${fecha.month.toString().padLeft(2, '0')}-'
      '${fecha.day.toString().padLeft(2, '0')}';

  String _horaApi(TimeOfDay hora) =>
      '${hora.hour.toString().padLeft(2, '0')}:'
      '${hora.minute.toString().padLeft(2, '0')}';

  int get _cantidadPersonas {
    final n = int.tryParse(_personas.text.trim());
    return n == null || n < 1 || n > 30 ? 2 : n;
  }

  void _cerrar() {
    if (!_guardando) Navigator.of(context).pop();
  }

  Future<bool> _asegurarHorarios() async {
    if (_horariosCargados) return true;
    if (_cargandoHorarios) return false;
    setState(() => _cargandoHorarios = true);
    try {
      final base = ApiEndpoints.baseUrl;
      final id = widget.idRestaurante;
      final headers = {'Authorization': 'Bearer ${widget.token}'};
      final respuestas = await Future.wait([
        http.get(
          Uri.parse('$base/api/v1/horario-atencion/restaurante/$id'),
          headers: headers,
        ),
        http.get(
          Uri.parse(
            '$base/api/v1/horario-atencion/excepciones/restaurante/$id',
          ),
          headers: headers,
        ),
      ]);
      if (respuestas.any((respuesta) => respuesta.statusCode != 200)) {
        throw Exception('No se pudieron cargar los horarios de atención.');
      }
      final semana =
          jsonDecode(utf8.decode(respuestas[0].bodyBytes)) as List<dynamic>;
      final excepciones =
          jsonDecode(utf8.decode(respuestas[1].bodyBytes)) as List<dynamic>;
      if (!mounted) return false;
      setState(() {
        _horariosSemana = [
          for (final item in semana)
            WeeklyHours(
              weekday: (item['diaSemana'] as num).toInt(),
              start: item['horaInicio'] as String,
              end: item['horaFin'] as String,
            ),
        ];
        _excepcionesHorario = [
          for (final item in excepciones)
            HoursException(
              date: item['fecha'] as String,
              closed: item['cerrado'] as bool,
              start: item['horaInicio'] as String?,
              end: item['horaFin'] as String?,
            ),
        ];
        _horariosCargados = true;
      });
      return true;
    } catch (error) {
      if (mounted) {
        ReservaToast.mostrar(
          context,
          error.toString().replaceFirst('Exception: ', ''),
          error: true,
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _cargandoHorarios = false);
    }
  }

  Map<String, List<String>> _diasConHorarios(DateTime now) {
    final ultimo = DateTime(now.year + 2, now.month, now.day);
    final dias = reservationDays(
      now: now,
      weekly: _horariosSemana,
      exceptions: _excepcionesHorario,
      horizonDays:
          ultimo.difference(DateTime(now.year, now.month, now.day)).inDays + 1,
      durationMinutes: 60,
      minimumNoticeMinutes: 30,
    );
    return {for (final dia in dias) reservationDateKey(dia.date): dia.slots};
  }

  Future<void> _elegirFecha() async {
    if (!await _asegurarHorarios() || !mounted) return;
    final hoy = DateTime.now();
    final minimo = DateTime(hoy.year, hoy.month, hoy.day);
    final disponibles = _diasConHorarios(hoy);
    final elegida = await showDialog<DateTime>(
      context: context,
      builder: (_) => CalendarioReserva(
        disponibles: disponibles.keys.toSet(),
        primero: minimo,
        ultimo: DateTime(hoy.year + 2, hoy.month, hoy.day),
        inicial: _fecha ?? minimo,
      ),
    );
    if (elegida == null || !mounted) return;
    setState(() {
      _fecha = elegida;
      if (!disponibles[reservationDateKey(elegida)]!.contains(
        _hora == null ? '' : _horaApi(_hora!),
      )) {
        _hora = null;
        _horaTexto.clear();
      }
      _fechaTexto.text =
          '${elegida.day.toString().padLeft(2, '0')}/'
          '${elegida.month.toString().padLeft(2, '0')}/${elegida.year}';
    });
    if (_mostrarErrores) _formKey.currentState?.validate();
    await _cargarMesas();
  }

  Future<void> _elegirHora() async {
    if (_fecha == null) {
      ReservaToast.mostrar(
        context,
        'Selecciona primero una fecha.',
        error: true,
      );
      return;
    }
    if (!await _asegurarHorarios() || !mounted) return;
    final horarios = _diasConHorarios(
      DateTime.now(),
    )[reservationDateKey(_fecha!)];
    if (horarios == null || horarios.isEmpty) {
      ReservaToast.mostrar(
        context,
        'Ya no hay horarios de atención para ese día. Elige otra fecha.',
        error: true,
      );
      return;
    }
    final elegida = await showDialog<String>(
      context: context,
      builder: (_) => SelectorHoraReserva(
        horarios: horarios,
        seleccionada: _hora == null ? null : _horaApi(_hora!),
      ),
    );
    if (elegida == null || !mounted) return;
    final partes = elegida.split(':');
    setState(() {
      _hora = TimeOfDay(
        hour: int.parse(partes[0]),
        minute: int.parse(partes[1]),
      );
      _horaTexto.text = elegida;
    });
    if (_mostrarErrores) _formKey.currentState?.validate();
    await _cargarMesas();
  }

  Future<void> _cargarMesas() async {
    final fecha = _fecha;
    final hora = _hora;
    final solicitud = ++_solicitudMesas;
    if (!mounted) return;
    setState(() {
      _idMesa = null;
      _mesas = [];
      _errorMesas = null;
      _cargandoMesas = fecha != null && hora != null;
    });
    if (fecha == null || hora == null) return;
    try {
      final uri =
          Uri.parse(
            '${ApiEndpoints.baseUrl}/api/v1/reservas/disponibilidad',
          ).replace(
            queryParameters: {
              'idRestaurante': '${widget.idRestaurante}',
              'fecha': _fechaApi(fecha),
              'hora': _horaApi(hora),
              'numeroPersonas': '$_cantidadPersonas',
              'duracionMinutos': '60',
            },
          );
      final respuesta = await http.get(
        uri,
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      if (respuesta.statusCode != 200) {
        throw Exception(
          _mensajeApi(
            respuesta.bodyBytes,
            'No se pudo consultar la disponibilidad.',
          ),
        );
      }
      final data = jsonDecode(utf8.decode(respuesta.bodyBytes));
      final disponibles = (data['mesas'] as List<dynamic>)
          .map(
            (mesa) => _MesaDisponible(
              (mesa['idMesa'] as num).toInt(),
              mesa['numeroMesa'].toString(),
              (mesa['capacidad'] as num).toInt(),
            ),
          )
          .toList();
      if (!mounted || solicitud != _solicitudMesas) return;
      setState(() {
        _mesas = disponibles;
        _cargandoMesas = false;
      });
    } catch (error) {
      if (!mounted || solicitud != _solicitudMesas) return;
      setState(() {
        _errorMesas = error.toString().replaceFirst('Exception: ', '');
        _cargandoMesas = false;
      });
    }
  }

  String _mensajeApi(List<int> bodyBytes, String fallback) {
    try {
      final body = jsonDecode(utf8.decode(bodyBytes));
      final mensaje = body['message'];
      if (mensaje is String && mensaje.isNotEmpty) return mensaje;
      if (mensaje is List && mensaje.isNotEmpty) return mensaje.join('. ');
    } catch (_) {}
    return fallback;
  }

  Future<void> _guardar() async {
    if (_guardando) return;
    setState(() => _mostrarErrores = true);
    if (!_formKey.currentState!.validate()) {
      ReservaToast.mostrar(
        context,
        'Completa los campos marcados en rojo.',
        error: true,
      );
      return;
    }
    if (!_horariosCargados ||
        !(_diasConHorarios(DateTime.now())[reservationDateKey(_fecha!)] ??
                const <String>[])
            .contains(_horaApi(_hora!))) {
      ReservaToast.mostrar(
        context,
        'El horario elegido ya no está disponible. Selecciona otra fecha u hora.',
        error: true,
      );
      return;
    }
    if (_cargandoMesas || _idMesa == null) {
      ReservaToast.mostrar(
        context,
        _cargandoMesas
            ? 'Espera mientras consultamos las mesas.'
            : 'Selecciona una mesa disponible.',
        error: true,
      );
      return;
    }
    final fecha = _fecha!;
    final hora = _horaApi(_hora!);
    setState(() => _guardando = true);
    try {
      final respuesta = await http.post(
        Uri.parse(
          '${ApiEndpoints.baseUrl}/api/v1/reservas/'
          'restaurante/${widget.idRestaurante}/externas',
        ),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'idMesa': _idMesa,
          'fecha': _fechaApi(fecha),
          'hora': hora,
          'numeroPersonas': _cantidadPersonas,
          'origen': _origen,
          'nombreContacto': _nombre.text.trim(),
          'telefonoContacto': _telefono.text.trim(),
          if (_comentario.text.trim().isNotEmpty)
            'comentarios': _comentario.text.trim(),
        }),
      );
      if (respuesta.statusCode != 200 && respuesta.statusCode != 201) {
        throw Exception(
          _mensajeApi(respuesta.bodyBytes, 'No se pudo registrar la reserva.'),
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(
        NuevaReservaCreada(
          nombre: _nombre.text.trim(),
          fecha: fecha,
          hora: hora,
        ),
      );
    } catch (error) {
      if (mounted) {
        ReservaToast.mostrar(
          context,
          error.toString().replaceFirst('Exception: ', ''),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Widget _etiqueta(String texto, {bool requerido = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: RichText(
      text: TextSpan(
        style: const TextStyle(
          fontFamily: 'InstrumentSans',
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AdminTheme.textDark,
        ),
        children: [
          TextSpan(text: texto),
          if (requerido)
            const TextSpan(
              text: ' *',
              style: TextStyle(color: AdminTheme.primaryColor),
            ),
        ],
      ),
    ),
  );

  InputDecoration _decoracion(String ayuda, {IconData? icono}) {
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AdminTheme.border, width: 1.5),
    );
    return InputDecoration(
      hintText: ayuda,
      hintStyle: const TextStyle(color: Color(0xFFB8ADA2), fontSize: 14),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      suffixIcon: icono == null
          ? null
          : Icon(icono, size: 17, color: AdminTheme.textMuted),
      border: borde,
      enabledBorder: borde,
      focusedBorder: borde.copyWith(
        borderSide: const BorderSide(
          color: AdminTheme.primaryColor,
          width: 1.5,
        ),
      ),
      errorBorder: borde.copyWith(
        borderSide: const BorderSide(color: AdminTheme.error, width: 1.5),
      ),
      focusedErrorBorder: borde.copyWith(
        borderSide: const BorderSide(color: AdminTheme.error, width: 1.5),
      ),
      errorStyle: const TextStyle(
        color: AdminTheme.error,
        fontFamily: 'InstrumentSans',
        fontSize: 11,
      ),
    );
  }

  Widget _campo(
    String titulo,
    TextEditingController controller, {
    bool requerido = false,
    String ayuda = '',
    TextInputType? tipo,
    FocusNode? focusNode,
    bool soloLectura = false,
    VoidCallback? alTocar,
    ValueChanged<String>? alCambiar,
    IconData? icono,
    int lineas = 1,
    String? Function(String?)? validar,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _etiqueta(titulo, requerido: requerido),
      TextFormField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: tipo,
        readOnly: soloLectura,
        onTap: alTocar,
        onChanged: alCambiar,
        maxLines: lineas,
        style: const TextStyle(
          fontFamily: 'InstrumentSans',
          fontSize: 14,
          color: AdminTheme.textDark,
        ),
        decoration: _decoracion(ayuda, icono: icono),
        validator: validar,
      ),
    ],
  );

  Widget _fila(Widget izquierdo, Widget derecho, bool unaColumna) {
    if (unaColumna) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [izquierdo, const SizedBox(height: 14), derecho],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: izquierdo),
        const SizedBox(width: 14),
        Expanded(child: derecho),
      ],
    );
  }

  Widget _selectorOrigen() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _etiqueta('Recibida por', requerido: true),
      DropdownButtonFormField<String>(
        initialValue: _origen,
        isExpanded: true,
        decoration: _decoracion('Selecciona el canal'),
        items: const [
          DropdownMenuItem(value: 'telefono', child: Text('Teléfono')),
          DropdownMenuItem(value: 'whatsapp', child: Text('WhatsApp')),
          DropdownMenuItem(value: 'presencial', child: Text('Presencial')),
        ],
        onChanged: (valor) {
          if (valor != null) setState(() => _origen = valor);
        },
      ),
    ],
  );

  Widget _selectorMesa() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _etiqueta('Mesa', requerido: true),
      DropdownButtonFormField<int>(
        key: ValueKey('mesa-$_solicitudMesas'),
        initialValue: _idMesa,
        isExpanded: true,
        decoration: _decoracion(
          _cargandoMesas
              ? 'Buscando mesas...'
              : _fecha == null || _hora == null
              ? 'Elige fecha y hora'
              : 'Selecciona una mesa',
        ),
        items: _mesas
            .map(
              (mesa) => DropdownMenuItem(
                value: mesa.id,
                child: Text(
                  'Mesa ${mesa.numero} · ${mesa.capacidad} personas',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(),
        onChanged: _cargandoMesas || _mesas.isEmpty
            ? null
            : (valor) => setState(() => _idMesa = valor),
        validator: (valor) =>
            valor == null ? 'Selecciona una mesa disponible.' : null,
      ),
      if (_errorMesas != null ||
          (!_cargandoMesas &&
              _mesas.isEmpty &&
              _fecha != null &&
              _hora != null))
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            _errorMesas ?? 'No hay mesas disponibles en ese horario.',
            style: const TextStyle(
              fontFamily: 'InstrumentSans',
              fontSize: 12,
              color: AdminTheme.error,
            ),
          ),
        ),
      if (_errorMesas != null)
        TextButton.icon(
          onPressed: _cargarMesas,
          icon: const Icon(LucideIcons.refreshCw, size: 14),
          label: const Text('Reintentar'),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final unaColumna = MediaQuery.sizeOf(context).width < 760;
    return Focus(
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          _cerrar();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Material(
        color: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AdminTheme.border),
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Color(0x2926201A),
                blurRadius: 60,
                offset: Offset(0, 24),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 16, 18),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AdminTheme.primaryLight,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        LucideIcons.calendarPlus,
                        size: 20,
                        color: AdminTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nueva reserva',
                            style: AdminTheme.titleStyle.copyWith(fontSize: 19),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Completa los datos del comensal.',
                            style: TextStyle(
                              fontFamily: 'InstrumentSans',
                              fontSize: 12,
                              color: AdminTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _guardando ? null : _cerrar,
                      tooltip: 'Cerrar',
                      style: IconButton.styleFrom(
                        backgroundColor: AdminTheme.background,
                        side: const BorderSide(color: AdminTheme.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(LucideIcons.x, size: 15),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AdminTheme.border),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(22),
                  child: Form(
                    key: _formKey,
                    autovalidateMode: _mostrarErrores
                        ? AutovalidateMode.onUserInteraction
                        : AutovalidateMode.disabled,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _campo(
                          'Nombre del comensal',
                          _nombre,
                          requerido: true,
                          ayuda: 'Ej: Carla Mendoza',
                          focusNode: _nombreFocus,
                          validar: (valor) =>
                              valor == null || valor.trim().isEmpty
                              ? 'Ingresa el nombre del comensal.'
                              : valor.trim().length > 150
                              ? 'Máximo 150 caracteres.'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        _fila(
                          _campo(
                            'Teléfono',
                            _telefono,
                            requerido: true,
                            ayuda: 'Ej: 712 34567',
                            tipo: TextInputType.phone,
                            validar: (valor) =>
                                valor == null || valor.trim().isEmpty
                                ? 'Ingresa un teléfono.'
                                : valor.trim().length > 30
                                ? 'Máximo 30 caracteres.'
                                : null,
                          ),
                          _campo(
                            'Personas',
                            _personas,
                            ayuda: '2',
                            tipo: TextInputType.number,
                            alCambiar: (_) {
                              _personasTimer?.cancel();
                              _personasTimer = Timer(
                                const Duration(milliseconds: 350),
                                _cargarMesas,
                              );
                            },
                          ),
                          unaColumna,
                        ),
                        const SizedBox(height: 14),
                        _fila(
                          _campo(
                            'Fecha',
                            _fechaTexto,
                            requerido: true,
                            ayuda: 'dd/mm/aaaa',
                            soloLectura: true,
                            alTocar: _elegirFecha,
                            icono: LucideIcons.calendarDays,
                            validar: (_) =>
                                _fecha == null ? 'Selecciona una fecha.' : null,
                          ),
                          _campo(
                            'Hora',
                            _horaTexto,
                            requerido: true,
                            ayuda: '--:--',
                            soloLectura: true,
                            alTocar: _elegirHora,
                            icono: LucideIcons.clock,
                            validar: (_) {
                              if (_hora == null) return 'Selecciona una hora.';
                              if (_fecha == null) return null;
                              final momento = DateTime(
                                _fecha!.year,
                                _fecha!.month,
                                _fecha!.day,
                                _hora!.hour,
                                _hora!.minute,
                              );
                              return momento.isAfter(DateTime.now())
                                  ? null
                                  : 'Elige un horario futuro.';
                            },
                          ),
                          unaColumna,
                        ),
                        const SizedBox(height: 14),
                        _fila(_selectorOrigen(), _selectorMesa(), unaColumna),
                        const SizedBox(height: 14),
                        const Text(
                          'Las reservas pendientes se cancelan automáticamente si no se confirman hasta 30 minutos antes de su hora.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AdminTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _campo(
                          'Comentario',
                          _comentario,
                          ayuda:
                              'Ej: Mesa junto a la ventana, es cumpleaños...',
                          lineas: 3,
                          validar: (valor) =>
                              valor != null && valor.trim().length > 255
                              ? 'Máximo 255 caracteres.'
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Divider(height: 1, color: AdminTheme.border),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 20),
                child: unaColumna
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _botonGuardar(),
                          const SizedBox(height: 8),
                          _botonCancelar(),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          _botonCancelar(),
                          const SizedBox(width: 10),
                          _botonGuardar(),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _botonCancelar() => OutlinedButton(
    onPressed: _guardando ? null : _cerrar,
    style: OutlinedButton.styleFrom(
      foregroundColor: AdminTheme.textDark,
      backgroundColor: Colors.white,
      side: const BorderSide(color: AdminTheme.border, width: 1.5),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
    ),
    child: const Text(
      'Cancelar',
      style: TextStyle(
        fontFamily: 'InstrumentSans',
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _botonGuardar() => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: AdminTheme.pillRadius,
      boxShadow: [
        BoxShadow(
          color: Color(0x47BE4B24),
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: FilledButton.icon(
      onPressed: _guardando ? null : _guardar,
      style: FilledButton.styleFrom(
        backgroundColor: AdminTheme.primaryColor,
        disabledBackgroundColor: AdminTheme.primaryColor,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      ),
      icon: _guardando
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(LucideIcons.check, size: 16),
      label: Text(
        _guardando ? 'Guardando...' : 'Guardar reserva',
        style: const TextStyle(
          fontFamily: 'InstrumentSans',
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

class CalendarioReserva extends StatefulWidget {
  const CalendarioReserva({
    super.key,
    required this.disponibles,
    required this.primero,
    required this.ultimo,
    required this.inicial,
  });

  final Set<String> disponibles;
  final DateTime primero;
  final DateTime ultimo;
  final DateTime inicial;

  @override
  State<CalendarioReserva> createState() => _CalendarioReservaState();
}

class _CalendarioReservaState extends State<CalendarioReserva> {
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
  late DateTime _mes = DateTime(widget.inicial.year, widget.inicial.month);

  Widget _diaCalendario(int index, int inicio, int total) {
    final numero = index - inicio + 1;
    if (numero < 1 || numero > total) return const SizedBox.shrink();
    final fecha = DateTime(_mes.year, _mes.month, numero);
    final disponible = widget.disponibles.contains(reservationDateKey(fecha));
    final seleccionada =
        reservationDateKey(fecha) == reservationDateKey(widget.inicial);
    return Semantics(
      button: true,
      enabled: disponible,
      selected: disponible && seleccionada,
      label:
          '$numero de ${_meses[_mes.month - 1]}${disponible ? ', disponible' : ', cerrado o sin horario'}',
      child: InkWell(
        key: ValueKey('dia-reserva-${reservationDateKey(fecha)}'),
        borderRadius: BorderRadius.circular(12),
        onTap: disponible ? () => Navigator.of(context).pop(fecha) : null,
        child: Center(
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: disponible && seleccionada
                  ? AdminTheme.primaryColor
                  : null,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$numero',
              style: TextStyle(
                fontFamily: 'InstrumentSans',
                color: !disponible
                    ? AdminTheme.textLight
                    : seleccionada
                    ? Colors.white
                    : AdminTheme.textDark,
                decoration: disponible ? null : TextDecoration.lineThrough,
                fontWeight: disponible ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primerMes = DateTime(widget.primero.year, widget.primero.month);
    final ultimoMes = DateTime(widget.ultimo.year, widget.ultimo.month);
    final inicio = _mes.weekday - 1;
    final total = DateTime(_mes.year, _mes.month + 1, 0).day;
    final cantidad = ((inicio + total + 6) ~/ 7) * 7;
    final hayDias = widget.disponibles.any(
      (key) => key.startsWith(
        '${_mes.year}-${_mes.month.toString().padLeft(2, '0')}-',
      ),
    );

    return AlertDialog(
      scrollable: true,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Fecha de la reserva',
        style: TextStyle(fontFamily: 'Fraunces', fontSize: 21),
      ),
      content: SizedBox(
        width: 350,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_meses[_mes.month - 1][0].toUpperCase()}${_meses[_mes.month - 1].substring(1)} ${_mes.year}',
                    style: const TextStyle(
                      fontFamily: 'InstrumentSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Mes anterior',
                  onPressed: _mes.isAfter(primerMes)
                      ? () => setState(
                          () => _mes = DateTime(_mes.year, _mes.month - 1),
                        )
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: 'Mes siguiente',
                  onPressed: _mes.isBefore(ultimoMes)
                      ? () => setState(
                          () => _mes = DateTime(_mes.year, _mes.month + 1),
                        )
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final dia in ['L', 'M', 'Mi', 'J', 'V', 'S', 'D'])
                  Expanded(
                    child: Center(
                      child: Text(
                        dia,
                        style: TextStyle(
                          color: AdminTheme.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 7),
            Column(
              children: [
                for (var fila = 0; fila < cantidad ~/ 7; fila++)
                  SizedBox(
                    height: 44,
                    child: Row(
                      children: [
                        for (var columna = 0; columna < 7; columna++)
                          Expanded(
                            child: _diaCalendario(
                              fila * 7 + columna,
                              inicio,
                              total,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              hayDias
                  ? 'Los días tachados no tienen atención disponible.'
                  : 'No hay atención disponible este mes.',
              style: const TextStyle(
                fontFamily: 'InstrumentSans',
                color: AdminTheme.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}

class SelectorHoraReserva extends StatelessWidget {
  const SelectorHoraReserva({
    super.key,
    required this.horarios,
    required this.seleccionada,
  });

  final List<String> horarios;
  final String? seleccionada;

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    title: const Text(
      'Hora de la reserva',
      style: TextStyle(fontFamily: 'Fraunces', fontSize: 21),
    ),
    content: SizedBox(
      width: 350,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Horarios de atención cada 30 minutos. La reserva dura 1 hora.',
            style: TextStyle(
              fontFamily: 'InstrumentSans',
              color: AdminTheme.textMuted,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final horario in horarios)
                    SizedBox(
                      width: 82,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(horario),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          foregroundColor: horario == seleccionada
                              ? Colors.white
                              : AdminTheme.textDark,
                          backgroundColor: horario == seleccionada
                              ? AdminTheme.primaryColor
                              : Colors.white,
                          side: BorderSide(
                            color: horario == seleccionada
                                ? AdminTheme.primaryColor
                                : AdminTheme.border,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(horario),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
    ],
  );
}

class ReservaToast {
  const ReservaToast._();
  static OverlayEntry? _actual;
  static Timer? _temporizador;

  static void mostrar(
    BuildContext context,
    String mensaje, {
    bool error = false,
  }) {
    _temporizador?.cancel();
    _actual?.remove();
    _actual?.dispose();
    final overlay = Overlay.of(context, rootOverlay: true);
    final entrada = OverlayEntry(
      builder: (overlayContext) => Positioned(
        left: 16,
        right: 16,
        bottom: 20 + MediaQuery.viewPaddingOf(overlayContext).bottom,
        child: IgnorePointer(
          child: Center(
            child: SizedBox(
              width: MediaQuery.sizeOf(overlayContext).width < 520
                  ? MediaQuery.sizeOf(overlayContext).width - 32
                  : 480,
              child: Material(
                color: AdminTheme.textDark,
                borderRadius: AdminTheme.pillRadius,
                elevation: 12,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: error
                            ? AdminTheme.error
                            : const Color(0xFF4CAF87),
                        child: Icon(
                          error ? LucideIcons.x : LucideIcons.check,
                          color: Colors.white,
                          size: 14,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          mensaje,
                          style: const TextStyle(
                            fontFamily: 'InstrumentSans',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFFDF8F1),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    _actual = entrada;
    overlay.insert(entrada);
    _temporizador = Timer(const Duration(seconds: 4), () {
      if (_actual == entrada) {
        entrada.remove();
        entrada.dispose();
        _actual = null;
      }
    });
  }
}
