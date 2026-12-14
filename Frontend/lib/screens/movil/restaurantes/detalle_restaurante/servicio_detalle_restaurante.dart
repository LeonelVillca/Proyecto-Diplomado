part of '../restaurant_detail_screen.dart';

extension _ServicioDetalleRestaurante on _RestaurantDetailScreenState {
  Future<void> _cargarPlatos() async {
    final restauranteId = widget.restaurant.id;
    if (_restauranteCargandoPlatos == restauranteId) {
      _recargaPlatosPendiente = true;
      return;
    }

    _restauranteCargandoPlatos = restauranteId;
    final solicitud = ++_solicitudPlatos;
    try {
      do {
        _recargaPlatosPendiente = false;
        final ctrl = RestauranteScope.of(context, listen: false);
        try {
          final platos = await ctrl.obtenerPlatos(restauranteId);
          if (!mounted || solicitud != _solicitudPlatos) return;
          if (!_recargaPlatosPendiente) {
            setState(() {
              _dishes = platos;
              _errorPlatos = null;
            });
          }
        } catch (_) {
          if (!mounted || solicitud != _solicitudPlatos) return;
          if (!_recargaPlatosPendiente) {
            setState(() {
              _dishes = null;
              _errorPlatos =
                  'No se pudieron recuperar los menús y platos. Revisa tu conexión e inténtalo de nuevo.';
            });
          }
        }
      } while (_recargaPlatosPendiente);
    } finally {
      if (solicitud == _solicitudPlatos) _restauranteCargandoPlatos = null;
    }
  }

  Future<void> _cargarResenas() async {
    final ctrl = RestauranteScope.of(context, listen: false);
    final restauranteId = widget.restaurant.id;
    final revs = await ctrl.obtenerResenas(restauranteId);
    if (mounted && widget.restaurant.id == restauranteId) {
      setState(() => _reviews = revs);
    }
  }
}
