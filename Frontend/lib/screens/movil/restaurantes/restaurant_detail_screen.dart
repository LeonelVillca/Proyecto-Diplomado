import 'package:frontend/core/movil/consumer_design.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:frontend/models/movil/restaurant.dart';
import 'package:frontend/models/movil/restaurant_detail.dart';
import 'package:frontend/controllers/movil/restaurante_controller.dart';
import 'package:frontend/screens/movil/reservations/reservation_screen.dart';
import 'package:frontend/widgets/movil/restaurant/detail_menu_tab.dart';
import 'package:frontend/widgets/movil/restaurant/inline_error_banner.dart';
import 'package:frontend/widgets/movil/restaurant/detail_info_tab.dart';
import 'package:frontend/widgets/movil/restaurant/detail_reviews_tab.dart';
import 'package:frontend/widgets/movil/restaurant/create_review_modal.dart';
import 'package:frontend/screens/movil/restaurantes/galeria_screen.dart';

part 'detalle_restaurante/servicio_detalle_restaurante.dart';
part 'detalle_restaurante/acciones_detalle_restaurante.dart';
part 'detalle_restaurante/resumen_restaurante_detalle.dart';
part '../../../widgets/movil/detalle_restaurante/portada_restaurante.dart';
part '../../../widgets/movil/detalle_restaurante/boton_redondo_detalle.dart';
part '../../../widgets/movil/detalle_restaurante/resumen_restaurante_detalle.dart';
part '../../../widgets/movil/detalle_restaurante/pestanas_detalle_restaurante.dart';
part '../../../widgets/movil/detalle_restaurante/barras_accion_restaurante.dart';

class RestaurantDetailScreen extends StatefulWidget {
  const RestaurantDetailScreen({super.key, required this.restaurant});
  final Restaurant restaurant;

  @override
  State<RestaurantDetailScreen> createState() => _RestaurantDetailScreenState();
}

class _RestaurantDetailScreenState extends State<RestaurantDetailScreen> {
  static const double _heroHeight = 325;
  static const double _summaryHeight = 174;
  static const double _summaryOverlap = 28;

  int _activeTab = 0;
  List<DishItem>? _dishes;
  String? _errorPlatos;
  int _solicitudPlatos = 0;
  String? _restauranteCargandoPlatos;
  bool _recargaPlatosPendiente = false;
  RestauranteController? _catalogo;
  int? _revisionMenus;
  List<ReviewItem>? _reviews;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _cargarResenas();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final catalogo = RestauranteScope.of(context);
    if (_catalogo == catalogo && _revisionMenus == catalogo.revisionMenus) {
      return;
    }
    _catalogo = catalogo;
    _revisionMenus = catalogo.revisionMenus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargarPlatos();
    });
  }

  @override
  void didUpdateWidget(covariant RestaurantDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.restaurant.id != widget.restaurant.id) {
      _dishes = null;
      _errorPlatos = null;
      _reviews = null;
      _cargarPlatos();
      _cargarResenas();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = RestauranteScope.of(context);
    final perfilActual = ctrl.buscarRestaurante(widget.restaurant.id);
    String? errorGeneral;
    if (ctrl.errorMessage != null) {
      errorGeneral =
          'No se pudo recuperar la información del restaurante. Revisa tu conexión e inténtalo de nuevo.';
    } else if (!ctrl.isLoading && perfilActual == null) {
      errorGeneral = 'La información de este restaurante no está disponible.';
    }
    if (errorGeneral != null) {
      return Scaffold(
        backgroundColor: ConsumerColors.paper,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BotonRedondoDetalle(
                icon: LucideIcons.arrowLeft,
                onTap: () => Navigator.pop(context),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: InlineErrorBanner(message: errorGeneral),
              ),
            ],
          ),
        ),
      );
    }
    final restaurante = perfilActual ?? widget.restaurant;
    final openStatus = _obtenerEstadoApertura(restaurante);
    return Scaffold(
      backgroundColor: ConsumerColors.paper,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          controller: _scrollController,
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: _heroHeight + _summaryHeight - _summaryOverlap,
                child: Stack(
                  children: [
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: _heroHeight,
                      child: PortadaRestaurante(restaurant: restaurante),
                    ),
                    Positioned(
                      top: 10,
                      left: 8,
                      child: BotonRedondoDetalle(
                        icon: LucideIcons.arrowLeft,
                        onTap: () => Navigator.pop(context),
                      ),
                    ),
                    Positioned(
                      top: _heroHeight - _summaryOverlap,
                      left: 0,
                      right: 0,
                      child: _construirResumenRestaurante(
                        context,
                        restaurante,
                        openStatus,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: PestanasDetalleRestaurante(
                activeIndex: _activeTab,
                onChanged: _seleccionarPestana,
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  _activeTab == 0 ? 0 : 20,
                  14,
                  _activeTab == 0 ? 0 : 20,
                  20,
                ),
                child: KeyedSubtree(
                  key: ValueKey(_activeTab),
                  child: _construirContenidoPestana(restaurante),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _activeTab == 2
          ? BarraResenasRestaurante(onTap: () => _mostrarCrearResena(context))
          : BarraReservaRestaurante(restaurant: restaurante),
    );
  }
}
