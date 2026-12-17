import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_routes.dart';
import 'config/app_config.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/catalog_provider.dart';
import 'providers/checkout_provider.dart';
import 'screens/auth_gate.dart';
import 'services/auth_service.dart';
import 'services/catalog_service.dart';
import 'services/complaint_service.dart';
import 'services/firebase_auth_service.dart';
import 'services/location_service.dart';
import 'services/notification_service.dart';
import 'services/order_service.dart';
import 'services/pricing_service.dart';
import 'services/role_service.dart';
import 'services/route_service.dart';
import 'theme/app_theme.dart';

/// Handles data-only or notification messages while the app is terminated or
/// in the background. System notification payloads are displayed by FCM; the
/// handler simply keeps Firebase initialized for the background isolate.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  final notificationService = NotificationService();
  await notificationService.initialize();
  runApp(OnlineGroceryStoreApp(notificationService: notificationService));
}

class OnlineGroceryStoreApp extends StatelessWidget {
  const OnlineGroceryStoreApp({super.key, this.notificationService});

  final NotificationService? notificationService;

  @override
  Widget build(BuildContext context) {
    final notifications = notificationService;
    return MultiProvider(
      providers: [
        if (notifications != null)
          Provider<NotificationService>.value(value: notifications),
        Provider<AuthService>(create: (_) => FirebaseAuthService()),
        Provider<RoleService>(
          create: (_) => FirestoreRoleService(FirebaseFirestore.instance),
        ),
        Provider<CatalogService>(
          create: (_) => FirestoreCatalogService(FirebaseFirestore.instance),
        ),
        Provider<OrderService>(
          create: (_) => FirestoreOrderService(FirebaseFirestore.instance),
        ),
        Provider<ComplaintService>(
          create: (_) => FirestoreComplaintService(FirebaseFirestore.instance),
        ),
        Provider<RouteService>(
          create: (_) =>
              AppConfig.hasOrsApiKey ? OrsRouteService() : OsmRouteService(),
        ),
        Provider<LocationService>(
          create: (_) => const GeolocatorLocationService(),
        ),
        Provider<PricingService>(create: (_) => PricingService()),
        ChangeNotifierProvider<AuthProvider>(
          create: (context) => AuthProvider(
            context.read<AuthService>(),
            roleService: context.read<RoleService>(),
            onBeforeLogout: notifications?.unregisterCurrentDevice,
          ),
        ),
        ChangeNotifierProxyProvider<AuthProvider, CatalogProvider>(
          create: (context) {
            final catalog = CatalogProvider(context.read<CatalogService>());
            catalog.setCurrentUser(context.read<AuthProvider>().user?.uid);
            return catalog;
          },
          update: (context, auth, previous) {
            final catalog =
                previous ?? CatalogProvider(context.read<CatalogService>());
            catalog.setCurrentUser(auth.user?.uid);
            return catalog;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, CartProvider>(
          create: (context) {
            final cart = CartProvider(context.read<PricingService>());
            cart.setCurrentUser(context.read<AuthProvider>().user?.uid);
            return cart;
          },
          update: (context, auth, previous) {
            final cart =
                previous ?? CartProvider(context.read<PricingService>());
            cart.setCurrentUser(auth.user?.uid);
            return cart;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, CheckoutProvider>(
          create: (context) {
            final checkout = CheckoutProvider(
              orderService: context.read<OrderService>(),
              pricingService: context.read<PricingService>(),
            );
            checkout.setCurrentUser(context.read<AuthProvider>().user?.uid);
            return checkout;
          },
          update: (context, auth, previous) {
            final checkout =
                previous ??
                CheckoutProvider(
                  orderService: context.read<OrderService>(),
                  pricingService: context.read<PricingService>(),
                );
            checkout.setCurrentUser(auth.user?.uid);
            return checkout;
          },
        ),
      ],
      child: MaterialApp(
        title: 'Grocery Store',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        themeMode: ThemeMode.light,
        home: const AuthGate(),
        onGenerateRoute: AppRoutes.onGenerateRoute,
      ),
    );
  }
}
