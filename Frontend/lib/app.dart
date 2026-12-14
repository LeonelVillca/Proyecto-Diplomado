import 'dart:async';

import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:frontend/core/movil/api_config.dart';
import 'package:frontend/core/movil/theme.dart';
import 'package:frontend/core/movil/consumer_design.dart';
import 'package:frontend/controllers/movil/auth_controller.dart';
import 'package:frontend/controllers/movil/restaurante_controller.dart';
import 'package:frontend/screens/movil/shell/root_screen.dart';
import 'package:frontend/widgets/shared/session_navigation.dart';
// Descomentar para modo mixto/web
// import 'package:frontend/screens/admin/public/landing_screen.dart';
// import 'package:frontend/screens/admin/auth/crear_contrasena_screen.dart';

class AppScopeManager extends StatefulWidget {
  final Widget child;
  const AppScopeManager({super.key, required this.child});
  @override
  State<AppScopeManager> createState() => _AppScopeManagerState();
}

class _AppScopeManagerState extends State<AppScopeManager>
    with WidgetsBindingObserver {
  RestauranteController? _restauranteController;
  String? _lastToken;
  io.Socket? _socketCatalogo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _socketCatalogo?.dispose();
    _restauranteController?.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final token = AuthScope.of(context).token;
    if (_restauranteController != null && _lastToken == token) return;

    _socketCatalogo?.dispose();
    _socketCatalogo = null;
    _restauranteController?.dispose();
    _lastToken = token;
    final controller = RestauranteController(token);
    _restauranteController = controller;
    if (token == null) return;

    final socket = io.io(ApiConfig.baseUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'forceNew': true,
      'auth': {'token': token},
    });
    _socketCatalogo = socket;
    socket.onConnect((_) {
      if (_socketCatalogo == socket) _sincronizarCatalogo();
    });
    socket.on('catalogo_actualizado', (tipo) {
      if (_socketCatalogo != socket) return;
      if (tipo == 'perfil') unawaited(controller.actualizarPerfil());
      if (tipo == 'menu') controller.actualizarMenus();
    });
    socket.connect();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sincronizarCatalogo();
  }

  void _sincronizarCatalogo() {
    final controller = _restauranteController;
    if (controller == null || _lastToken == null) return;
    unawaited(controller.actualizarPerfil());
    controller.actualizarMenus();
  }

  @override
  Widget build(BuildContext context) {
    return RestauranteScope(
      controller: _restauranteController!,
      child: widget.child,
    );
  }
}

/// Punto de entrada inteligente que decide qué interfaz mostrar.
class ResponsiveEntryPoint extends StatelessWidget {
  const ResponsiveEntryPoint({super.key});

  @override
  Widget build(BuildContext context) {
    // Para compilar la app móvil nativa, forzamos RootScreen y comentamos la parte web
    // para evitar errores de compilación con librerías exclusivas de web (ej. dart:html)
    return const RootScreen();
  }
}

/// Configuración principal de la aplicación (MaterialApp).
class App extends StatelessWidget {
  const App({super.key, this.authController, this.initialScreen});

  /// Proveedor de autenticación (se inyecta desde `main`).
  final AuthController? authController;

  /// Pantalla inicial explícita (opcional, aunque ya no la usaremos).
  final Widget? initialScreen;

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      authController: authController ?? AuthController(),
      child: AppScopeManager(
        child: SessionNavigation(
          loginBuilder: (_) => const RootScreen(showOnboarding: false),
          builder: (context, navigatorKey) => MaterialApp(
            navigatorKey: navigatorKey,
            title: 'Mesa Chapaca',
            debugShowCheckedModeBanner: false,
            theme: AuthScope.of(context).isAuthenticated
                ? ConsumerTheme.light
                : AppTheme.light,
            home: initialScreen ?? const ResponsiveEntryPoint(),
            onGenerateRoute: (settings) {
              // if (settings.name != null && settings.name!.startsWith('/crear-contrasena')) {
              //   final uri = Uri.parse(settings.name!);
              //   final token = uri.queryParameters['token'];
              //   return MaterialPageRoute(
              //     builder: (context) => CrearContrasenaScreen(token: token),
              //   );
              // }
              return null;
            },
          ),
        ),
      ),
    );
  }
}
