import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_routes.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/checkout_provider.dart';
import 'screens/auth_gate.dart';
import 'services/auth_service.dart';
import 'services/complaint_service.dart';
import 'services/firebase_auth_service.dart';
import 'services/order_service.dart';
import 'services/pricing_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const OnlineGroceryStoreApp());
}

class OnlineGroceryStoreApp extends StatelessWidget {
  const OnlineGroceryStoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthService>(create: (_) => FirebaseAuthService()),
        Provider<OrderService>(
          create: (_) => FirestoreOrderService(FirebaseFirestore.instance),
        ),
        Provider<ComplaintService>(
          create: (_) => FirestoreComplaintService(FirebaseFirestore.instance),
        ),
        Provider<PricingService>(create: (_) => PricingService()),
        ChangeNotifierProvider<AuthProvider>(
          create: (context) => AuthProvider(context.read<AuthService>()),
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
        title: 'Online Grocery Store',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(useMaterial3: true),
        home: const AuthGate(),
        onGenerateRoute: AppRoutes.onGenerateRoute,
      ),
    );
  }
}
