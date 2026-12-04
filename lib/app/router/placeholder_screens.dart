import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/app/router/routes.dart';
import 'package:ipr_mobile/features/cart/cart.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/tokens/spacing_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Pantalla provisional de una ruta cuya feature se construye en una
/// rebanada posterior (M1..M5). No contiene lógica de negocio.
class PlaceholderScreen extends StatelessWidget {
  const new({required this.title, super.key, this.showAppBar = true});

  final String title;
  final bool showAppBar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final body = Center(
      child: Padding(
        padding: const EdgeInsets.all(IprSpace.s5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: theme.textTheme.headlineMedium),
            const SizedBox(height: IprSpace.s2),
            Text(
              l10n.placeholderBody,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
    if (!showAppBar) return body;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: body,
    );
  }
}

/// Raíces de las 4 pestañas, en el orden de la barra inferior.
const tabRoots = <String>[
  Routes.home,
  Routes.catalog,
  Routes.cart,
  Routes.account,
];

/// Pestaña a la que pertenece [path], o `null` si no es de ninguna en
/// particular (ficha, sedes, ayuda…): ahí se conserva la última pestaña usada.
///
/// Las secciones que son «de una pestaña» la mantienen marcada: el catálogo y
/// sus listados, el flujo de compra con Carrito, y lo relativo a la persona
/// (login, pedidos, perfil) con Cuenta.
int? tabIndexForPath(String path) {
  bool under(String root) => path == root || path.startsWith('$root/');
  if (path == Routes.home) return 0;
  if (under(Routes.catalog) || under(Routes.search)) return 1;
  if (under(Routes.cart) || under(Routes.checkout)) return 2;
  if (under(Routes.account) ||
      under(Routes.orders) ||
      path == Routes.login ||
      path == Routes.register ||
      path == Routes.passwordRecovery) {
    return 3;
  }
  return null;
}

/// Marco de la app: la barra inferior de 4 destinos (Inicio, Catálogo,
/// Carrito, Cuenta) se muestra en TODAS las pantallas, no solo en las
/// pestañas (ADR-005). Envuelve al resto de rutas como un `ShellRoute`.
class AppNavigationFrame extends ConsumerStatefulWidget {
  const new({required this.location, required this.child, super.key});

  /// Ruta actual (solo el `path`, sin parámetros).
  final String location;
  final Widget child;

  @override
  ConsumerState<AppNavigationFrame> createState() => _AppNavigationFrameState();
}

class _AppNavigationFrameState extends ConsumerState<AppNavigationFrame> {
  /// Última pestaña conocida: se mantiene marcada en pantallas que no
  /// pertenecen a ninguna (p. ej. una ficha abierta desde Inicio).
  int _lastTab = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cartUnits = ref.watch(cartUnitCountProvider);
    _lastTab = tabIndexForPath(widget.location) ?? _lastTab;
    Widget cartIcon(IconData icon) => cartUnits == 0
        ? Icon(icon)
        : Badge(
            label: Text(cartUnits > 99 ? '99+' : '$cartUnits'),
            child: Icon(icon),
          );
    return Scaffold(
      body: widget.child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _lastTab,
        onDestinationSelected: (index) {
          // `go` descarta lo apilado encima (ficha, listados…); cada pestaña
          // conserva su propio estado en el `StatefulShellRoute`.
          if (widget.location != tabRoots[index]) context.go(tabRoots[index]);
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: l10n.tabHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.category_outlined),
            selectedIcon: const Icon(Icons.category),
            label: l10n.tabCatalog,
          ),
          NavigationDestination(
            icon: cartIcon(Icons.shopping_cart_outlined),
            selectedIcon: cartIcon(Icons.shopping_cart),
            label: l10n.tabCart,
            tooltip: cartUnits == 0 ? null : l10n.tabCartWithCount(cartUnits),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: l10n.tabAccount,
          ),
        ],
      ),
    );
  }
}

/// `/update-required`: versión por debajo del mínimo o 426 del servidor.
class UpdateRequiredScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(IprSpace.s5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.updateRequiredTitle,
                  style: theme.textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: IprSpace.s3),
                Text(
                  l10n.updateRequiredBody,
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
