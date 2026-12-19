import 'package:flutter/material.dart';

import 'models/order.dart';
import 'models/product.dart';
import 'screens/change_password.dart';
import 'screens/checkout.dart';
import 'screens/customer/customer_shell.dart';
import 'screens/customer/submit_complaint_screen.dart';
import 'screens/order_success.dart';
import 'screens/product_detail.dart';
import 'screens/recover_password.dart';
import 'screens/rider_signup.dart';
import 'screens/signup.dart';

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
  static const String submitComplaint = '/support/complaint';
  static const String myOrders = '/my-orders';
  static const String productDetail = '/product';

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
      case changePassword:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const ChangePasswordScreen(),
          settings: settings,
        );
      case profile:
        return MaterialPageRoute<dynamic>(
          builder: (_) =>
              const CustomerShell(initialIndex: CustomerShell.profileTab),
          settings: settings,
        );
      case storeMenu:
      case searchAdd:
      case menuAdd:
        return MaterialPageRoute<dynamic>(
          builder: (_) =>
              const CustomerShell(initialIndex: CustomerShell.shopPage),
          settings: settings,
        );
      case myOrders:
        return MaterialPageRoute<dynamic>(
          builder: (_) =>
              const CustomerShell(initialIndex: CustomerShell.ordersTab),
          settings: settings,
        );
      case cart:
        return MaterialPageRoute<dynamic>(
          builder: (_) =>
              const CustomerShell(initialIndex: CustomerShell.cartTab),
          settings: settings,
        );
      case support:
        return MaterialPageRoute<dynamic>(
          builder: (_) =>
              const CustomerShell(initialIndex: CustomerShell.supportTab),
          settings: settings,
        );
      case submitComplaint:
        return MaterialPageRoute<dynamic>(
          builder: (_) => const SubmitComplaintScreen(),
          settings: settings,
        );
      case productDetail:
        final arguments = settings.arguments;
        return MaterialPageRoute<dynamic>(
          builder: (_) => arguments is Product
              ? ProductDetailScreen(product: arguments)
              : const CustomerShell(initialIndex: CustomerShell.shopPage),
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
      default:
        return MaterialPageRoute<dynamic>(
          builder: (_) =>
              const Scaffold(body: Center(child: Text('Page not found.'))),
          settings: settings,
        );
    }
  }
}
