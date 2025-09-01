import 'package:bitcoin_wallet_manager/screens/create_wallet_page.dart';
import 'package:bitcoin_wallet_manager/screens/multisig_wallet_page.dart';
import 'package:bitcoin_wallet_manager/screens/restore_wallet_page.dart';
import 'package:bitcoin_wallet_manager/screens/sign_transaction_page.dart';
import 'package:bitcoin_wallet_manager/screens/wallet_detail_page.dart';
import 'package:bitcoin_wallet_manager/screens/wallet_list_page.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';


void main() {
  runApp(const ProviderScope(child: MyApp()));
}

final _router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, __) => const WalletsListPage()),
    GoRoute(
      path: '/wallet/create',
      builder: (context, state) => const CreateWalletPage(),
    ),
    GoRoute(
      path: '/wallet/restore',
      builder: (context, state) => const RestoreWalletPage(),
    ),
    GoRoute(
      path: '/wallet/:name',
      builder: (ctx, st) => WalletDetailPage(name: st.pathParameters['name']!),
    ),
    GoRoute(
      path: '/ms/:name',
      builder: (context, state) => MultisigWalletPage(name: state.pathParameters['name']!),
    ),
    GoRoute(
      path: '/tx/sign',
      builder: (context, state) => const SignTransactionPage(),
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
        colorSchemeSeed: Colors.blue.shade900,
        brightness: Brightness.light,
        inputDecorationTheme: const InputDecorationTheme(
          isDense: true,
          border: OutlineInputBorder(),
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          labelStyle: TextStyle(fontSize: 13),
          helperStyle: TextStyle(fontSize: 11),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.blue.shade900,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 3,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: 56,
          centerTitle: false,
          titleTextStyle: ThemeData.light().textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: Colors.white,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: Colors.blue.shade900,
            foregroundColor: Colors.white,
          ),
        ),
      ),
      routerConfig: _router,
    );
  }
}