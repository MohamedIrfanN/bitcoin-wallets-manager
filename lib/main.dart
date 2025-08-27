// lib/main.dart
import 'package:bitcoin_wallet_manager/screens/wallet_detail_page.dart';
import 'package:bitcoin_wallet_manager/screens/wallet_list_page.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// import 'screens/wallet_detail_page.dart';

void main() {
  runApp(const ProviderScope(child: MyApp()));
}

final _router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, __) => const WalletsListPage()),
    GoRoute(
      path: '/wallet/:name',
      builder: (ctx, st) => WalletDetailPage(name: st.pathParameters['name']!),
    ),
  ],
);

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'BTC Wallet Manager (Web)',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF2563EB),
        brightness: Brightness.light,
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          isDense: false,
        ),
      ),
      routerConfig: _router,
    );
  }
}