import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/network/api_client.dart';
import 'design/app_design.dart';
import 'design/design_widgets.dart';
import 'features/account/presentation/about_app_page.dart';
import 'features/account/presentation/account_page.dart';
import 'features/account/presentation/addresses_page.dart';
import 'features/account/presentation/app_reviews_page.dart';
import 'features/account/presentation/first_sign_in_page.dart';
import 'features/account/presentation/profile_page.dart';
import 'features/account/presentation/session_pages.dart';
import 'features/account/presentation/favorite_kitchens_page.dart';
import 'features/account/presentation/support_pages.dart';
import 'features/checkout/presentation/basket_page.dart';
import 'features/checkout/presentation/baskets_page.dart';
import 'features/checkout/presentation/order_tracking_page.dart';
import 'features/checkout/presentation/orders_page.dart';
import 'features/kitchen/domain/catalog.dart';
import 'features/kitchen/presentation/buyer_home_page.dart';
import 'features/kitchen/presentation/dish_details_page.dart';
import 'features/kitchen/presentation/kitchen_catalog_page.dart';
import 'features/kitchen/presentation/kitchen_info_page.dart';
import 'features/kitchen/presentation/kitchen_page.dart';
import 'features/management/presentation/admin_dashboard.dart';
import 'features/management/presentation/cook_dashboard.dart';
import 'features/management/presentation/cook_sign_in_page.dart';

const _buyerDestinations = ['home', 'discover', 'orders', 'account'];

final appRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigator = GlobalKey<NavigatorState>();
  final router = GoRouter(
    navigatorKey: rootNavigator,
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/sign-in',
        name: 'signIn',
        builder: (_, _) => const SignInPage(),
      ),
      GoRoute(
        path: '/admin',
        name: 'adminDashboard',
        builder: (_, _) => const AdminDashboard(),
      ),
      if (adminOnly) GoRoute(path: '/', redirect: (_, _) => '/admin'),
      if (!adminOnly) ...[
        GoRoute(
          path: '/welcome',
          name: 'firstSignIn',
          builder: (_, _) => const FirstSignInPage(),
        ),
        GoRoute(
          path: '/addresses',
          name: 'addresses',
          builder: (_, state) =>
              AddressesPage(choose: state.uri.queryParameters['choose'] == '1'),
        ),
        GoRoute(
          path: '/profile',
          name: 'profile',
          builder: (_, _) => const ProfilePage(),
        ),
        GoRoute(
          path: '/cook-sign-in',
          name: 'cookSignIn',
          builder: (_, _) => const CookSignInPage(),
        ),
        GoRoute(
          path: '/cook',
          name: 'cookDashboard',
          builder: (_, _) => const CookDashboard(),
          routes: [
            GoRoute(
              path: 'apply',
              name: 'kitchenApplication',
              builder: (_, _) => const KitchenApplicationPage(),
            ),
          ],
        ),
        GoRoute(
          path: '/basket',
          name: 'baskets',
          builder: (context, state) => const BasketsPage(),
        ),
        ShellRoute(
          builder: (context, state, child) =>
              _BuyerShell(path: state.uri.path, child: child),
          routes: [
            GoRoute(
              path: '/',
              name: 'home',
              builder: (context, state) => const BuyerHomePage(),
            ),
            GoRoute(
              path: '/discover',
              name: 'discover',
              builder: (context, state) {
                final parameters = state.uri.queryParameters;
                return KitchenCatalogPage(
                  key: ValueKey(state.uri.query),
                  initialQuery: parameters['q'] ?? '',
                  initialCategory: FoodCategory.fromId(parameters['category']),
                  initialReadyOnly: parameters['ready'] == '1',
                  initialView: switch (parameters['view']) {
                    'dishes' => CatalogView.dishes,
                    'cooks' => CatalogView.cooks,
                    _ => CatalogView.kitchens,
                  },
                  initialFeaturedOnly: parameters['featured'] == '1',
                );
              },
            ),
            GoRoute(
              path: '/orders',
              name: 'orders',
              builder: (context, state) => const OrdersPage(),
              routes: [
                GoRoute(
                  parentNavigatorKey: rootNavigator,
                  path: ':orderNumber/track',
                  name: 'orderTracking',
                  builder: (context, state) => OrderTrackingPage(
                    state.pathParameters['orderNumber'] ?? '',
                  ),
                ),
              ],
            ),
            GoRoute(
              path: '/account',
              name: 'account',
              builder: (context, state) => const AccountPage(),
              routes: [
                GoRoute(
                  parentNavigatorKey: rootNavigator,
                  path: 'favorites',
                  name: 'favorites',
                  builder: (context, state) => const FavoriteKitchensPage(),
                ),
                GoRoute(
                  parentNavigatorKey: rootNavigator,
                  path: 'tickets',
                  redirect: (_, _) => '/account/whatsapp-support',
                ),
                GoRoute(
                  parentNavigatorKey: rootNavigator,
                  path: 'whatsapp-support',
                  name: 'whatsappSupport',
                  builder: (_, _) => const WhatsAppSupportPage(),
                ),
                GoRoute(
                  parentNavigatorKey: rootNavigator,
                  path: 'about',
                  name: 'aboutApp',
                  builder: (_, _) => const AboutAppPage(),
                ),
                GoRoute(
                  parentNavigatorKey: rootNavigator,
                  path: 'app-reviews',
                  name: 'appReviews',
                  builder: (_, _) => const AppReviewsPage(),
                ),
              ],
            ),
            GoRoute(
              path: '/kitchens/:kitchenId',
              name: 'kitchenDetails',
              builder: (context, state) =>
                  KitchenPage(kitchenId: state.pathParameters['kitchenId']!),
              routes: [
                GoRoute(
                  parentNavigatorKey: rootNavigator,
                  path: 'info',
                  name: 'kitchenInfo',
                  builder: (context, state) => KitchenInfoPage(
                    kitchenId: state.pathParameters['kitchenId']!,
                  ),
                ),
                GoRoute(
                  parentNavigatorKey: rootNavigator,
                  path: 'dishes/:dishId',
                  name: 'dishDetails',
                  builder: (context, state) => DishDetailsPage(
                    kitchenId: state.pathParameters['kitchenId']!,
                    dishId: state.pathParameters['dishId']!,
                  ),
                ),
                GoRoute(
                  parentNavigatorKey: rootNavigator,
                  path: 'basket',
                  name: 'basket',
                  builder: (context, state) =>
                      BasketPage(kitchenId: state.pathParameters['kitchenId']!),
                ),
              ],
            ),
          ],
        ),
      ],
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class _BuyerShell extends StatelessWidget {
  const _BuyerShell({required this.path, required this.child});

  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final index = switch (path) {
      '/discover' => 1,
      '/orders' => 2,
      '/account' || '/account/favorites' => 3,
      _ => 0,
    };

    return Scaffold(
      body: child,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppDesign.maxContentWidth,
            ),
            child: BuyerNavigation(
              selectedIndex: index,
              onDestinationSelected: (destination) =>
                  context.goNamed(_buyerDestinations[destination]),
            ),
          ),
        ),
      ),
    );
  }
}
