import 'package:flutter/material.dart';

import 'models/order.dart';
import 'screens/cart.dart';
import 'screens/change_password.dart';
import 'screens/checkout.dart';
import 'screens/menu_add.dart';
import 'screens/my_orders.dart';
import 'screens/order_success.dart';
import 'screens/profile.dart';
import 'screens/recover_password.dart';
import 'screens/rider_signup.dart';
import 'screens/search_add.dart';
import 'screens/signup.dart';
import 'screens/store_menu.dart';
import 'screens/support.dart';

/// Named routes for every pushed screen. AuthGate is the home route.
class AppRoutes {
  AppRoutes._();

  static const String signup = '/signup';
  static const String riderSignup = '/rider-signup';
  static const String recoverPassword = '/recover-password';
  static const String profile = '/profile';
  static const String changePassword = '/change-password';
  static const String storeMenu = '/store';
  static const String searchAdd = '/store/search';
  static const String menuAdd = '/store/menu';
  static const String cart = '/cart';
  static const String checkout = '/checkout';
  static const String orderSuccess = '/order-success';
  static const String support = '/support';
  static const String myOrders = '/my-orders';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case signup:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const SignupScreen(),
          settings: settings,
        );
      case riderSignup:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const RiderSignupScreen(),
          settings: settings,
        );
      case recoverPassword:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const RecoverPasswordScreen(),
          settings: settings,
        );
      case profile:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const ProfileScreen(),
          settings: settings,
        );
      case changePassword:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const ChangePasswordScreen(),
          settings: settings,
        );
      case storeMenu:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const StoreMenuScreen(),
          settings: settings,
        );
      case searchAdd:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const SearchAddScreen(),
          settings: settings,
        );
      case menuAdd:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const MenuAddScreen(),
          settings: settings,
        );
      case cart:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const CartScreen(),
          settings: settings,
        );
      case checkout:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const CheckoutScreen(),
          settings: settings,
        );
      case orderSuccess:
        final arguments = settings.arguments;
        return MaterialPageRoute<dynamic>(
          builder: (_) =>
              OrderSuccessScreen(order: arguments is Order ? arguments : null),
          settings: settings,
        );
      case support:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const SupportScreen(),
          settings: settings,
        );
      case myOrders:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const MyOrdersScreen(),
          settings: settings,
        );
      default:
        return MaterialPageRoute<dynamic>(
          builder: (_) =>
              const Scaffold(body: Center(child: Text('Page not found.'))),
          settings: settings,
        );
    }
  }
}
