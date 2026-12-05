import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/screens/admin/reservas/modal_reservas_screen.dart';

void main() {
  Future<void> abrirModal(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => mostrarModalNuevaReserva(
                context,
                idRestaurante: 7,
                token: 'token-de-prueba',
              ),
              child: const Text('Abrir modal'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir modal'));
    await tester.pumpAndSettle();
  }

  testWidgets('abre a 375 px y marca los campos obligatorios sin cerrarse', (
    tester,
  ) async {
    await abrirModal(tester, const Size(375, 812));
    expect(find.text('Nueva reserva'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Guardar reserva'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa el nombre del comensal.'), findsOneWidget);
    expect(find.text('Ingresa un teléfono.'), findsOneWidget);
    expect(find.text('Selecciona una fecha.'), findsOneWidget);
    expect(find.text('Selecciona una hora.'), findsOneWidget);
    expect(find.text('Nueva reserva'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Escape cierra el modal en escritorio', (tester) async {
    await abrirModal(tester, const Size(1280, 900));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Nueva reserva'), findsNothing);
  });

  testWidgets('Cancelar, X y clic fuera cierran el modal', (tester) async {
    await abrirModal(tester, const Size(1280, 900));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Nueva reserva'), findsNothing);

    await tester.tap(find.text('Abrir modal'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Nueva reserva'), findsNothing);

    await tester.tap(find.text('Abrir modal'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Nueva reserva'), findsNothing);
  });

  testWidgets('el calendario tacha y bloquea días sin atención', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 620);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    DateTime? elegida;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                elegida = await showDialog<DateTime>(
                  context: context,
                  builder: (_) => CalendarioReserva(
                    disponibles: const {'2026-12-04'},
                    primero: DateTime(2026, 12, 4),
                    ultimo: DateTime(2027, 1, 31),
                    inicial: DateTime(2026, 12, 4),
                  ),
                );
              },
              child: const Text('Elegir fecha'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Elegir fecha'));
    await tester.pumpAndSettle();
    final cerrado = find.byKey(const ValueKey('dia-reserva-2026-12-05'));
    final textoCerrado = find.descendant(
      of: cerrado,
      matching: find.byType(Text),
    );
    expect(
      tester.widget<Text>(textoCerrado).style?.decoration,
      TextDecoration.lineThrough,
    );
    await tester.tap(cerrado);
    await tester.pumpAndSettle();
    expect(elegida, isNull);
    await tester.tap(find.byKey(const ValueKey('dia-reserva-2026-12-04')));
    await tester.pumpAndSettle();
    expect(elegida, DateTime(2026, 12, 4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('la hora ofrece solo franjas de atención de media hora', (
    tester,
  ) async {
    String? elegida;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                elegida = await showDialog<String>(
                  context: context,
                  builder: (_) => const SelectorHoraReserva(
                    horarios: ['12:00', '12:30', '13:00'],
                    seleccionada: null,
                  ),
                );
              },
              child: const Text('Elegir hora'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Elegir hora'));
    await tester.pumpAndSettle();
    expect(find.text('12:30'), findsOneWidget);
    expect(find.text('13:30'), findsNothing);
    await tester.tap(find.text('12:30'));
    await tester.pumpAndSettle();
    expect(elegida, '12:30');
    expect(tester.takeException(), isNull);
  });
}
