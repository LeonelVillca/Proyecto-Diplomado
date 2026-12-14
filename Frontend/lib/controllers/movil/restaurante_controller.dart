import 'package:flutter/widgets.dart';
import 'package:frontend/models/movil/restaurant.dart';
import 'package:frontend/models/movil/restaurant_detail.dart';
import 'package:frontend/services/movil/restaurante_cliente_service.dart';
import 'package:frontend/models/movil/reservation.dart';

class RestauranteController extends ChangeNotifier {
  final RestauranteClienteService? _service;

  bool _isLoading = true;
  List<Restaurant> _restaurants = [];
  List<Restaurant> _ranking = [];
  String? _errorMessage;
  bool _dispuesto = false;
  bool _recargandoPerfil = false;
  bool _recargaPendiente = false;
  int _revisionMenus = 0;

  RestauranteController(String? token)
    : _service = token != null ? RestauranteClienteService(token) : null {
    if (_service == null) {
      _isLoading = false;
      _errorMessage = 'No hay sesión activa para cargar restaurantes.';
    } else {
      actualizarPerfil();
    }
  }

  bool get isLoading => _isLoading;
  List<Restaurant> get restaurants => _restaurants;
  List<Restaurant> get ranking => _ranking;
  String? get errorMessage => _errorMessage;
  int get revisionMenus => _revisionMenus;

  // Mock data quitada. Por ahora devolvemos listas vacías.
  List<dynamic> get promos => [];
  List<dynamic> get zones => [];
  List<Reservation> get reservations => [];

  Restaurant? buscarRestaurante(String id) {
    for (final restaurante in _restaurants) {
      if (restaurante.id == id) return restaurante;
    }
    return null;
  }

  Future<void> actualizarPerfil() async {
    final service = _service;
    if (_dispuesto || service == null) return;
    if (_recargandoPerfil) {
      _recargaPendiente = true;
      return;
    }

    _recargandoPerfil = true;
    try {
      do {
        _recargaPendiente = false;
        try {
          final resultados = await Future.wait([
            service.obtenerRestaurantes(),
            service.obtenerRanking(),
          ]);
          if (_dispuesto) return;
          _restaurants = resultados[0];
          _ranking = resultados[1];
          _errorMessage = null;
        } catch (error) {
          if (_dispuesto) return;
          debugPrint('Error cargando restaurantes: $error');
          if (_isLoading) {
            _errorMessage = 'Error al cargar restaurantes desde el servidor.';
          }
        }
        _isLoading = false;
        notifyListeners();
      } while (_recargaPendiente && !_dispuesto);
    } finally {
      _recargandoPerfil = false;
    }
  }

  void actualizarMenus() {
    if (_dispuesto || _service == null) return;
    _revisionMenus++;
    notifyListeners();
  }

  @override
  void dispose() {
    _dispuesto = true;
    super.dispose();
  }

  Future<List<DishItem>> obtenerPlatos(String restauranteId) async {
    if (_service == null) {
      throw StateError('No hay sesión activa para consultar los menús.');
    }
    // Una lista vacía solo representa una consulta exitosa sin contenido.
    return _service!.obtenerPlatosRestaurante(restauranteId);
  }

  Future<List<ReviewItem>> obtenerResenas(String restauranteId) async {
    if (_service == null) return [];
    try {
      return await _service!.obtenerResenasRestaurante(restauranteId);
    } catch (e) {
      debugPrint('Error al cargar reseñas del backend: $e');
      return [];
    }
  }

  Future<void> crearResena(
    String restauranteId,
    int idUsuario,
    int calificacion,
    String comentario,
  ) async {
    if (_service == null) throw Exception('No session');
    await _service!.crearResena(
      restauranteId,
      idUsuario,
      calificacion,
      comentario,
    );
    await actualizarPerfil();
  }

  Future<void> actualizarResena(
    String resenaId,
    int calificacion,
    String comentario,
  ) async {
    if (_service == null) throw Exception('No session');
    await _service!.actualizarResena(resenaId, calificacion, comentario);
    await actualizarPerfil();
  }

  Future<void> eliminarResena(String resenaId) async {
    if (_service == null) throw Exception('No session');
    await _service!.eliminarResena(resenaId);
    await actualizarPerfil();
  }
}

class RestauranteScope extends InheritedNotifier<RestauranteController> {
  const RestauranteScope({
    super.key,
    required RestauranteController controller,
    required super.child,
  }) : super(notifier: controller);

  static RestauranteController of(BuildContext context, {bool listen = true}) {
    final scope = listen
        ? context.dependOnInheritedWidgetOfExactType<RestauranteScope>()
        : context.getInheritedWidgetOfExactType<RestauranteScope>();
    assert(
      scope != null,
      'Se requiere un RestauranteScope por encima del widget.',
    );
    return scope!.notifier!;
  }
}
