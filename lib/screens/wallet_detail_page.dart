
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/providers.dart';
import '../widgets/overview.dart';
import '../widgets/tx_list.dart';
import '../widgets/utxo_list.dart';

class WalletDetailPage extends ConsumerWidget {
  final String name;
  const WalletDetailPage({super.key, required this.name});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.watch(apiProvider);
    final scheme = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 3,
      child: Container(
        // Soft gradient background for web
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              scheme.surfaceContainerHighest,
              scheme.surfaceContainer.withOpacity(0.65),
              scheme.surface,
            ],
          ),
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(name),
            centerTitle: false,
            elevation: 0,
            scrolledUnderElevation: 2,
            bottom: TabBar(
              labelStyle: const TextStyle(fontWeight: FontWeight.w700),
              tabs: const [
                Tab(text: 'Overview'),
                Tab(text: 'Transactions'),
                Tab(text: 'UTXOs'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              Overview(name: name),
              TxList(name: name, api: api),
              UtxoList(name: name, api: api),
            ],
          ),
        ),
      ),
    );
  }
}







