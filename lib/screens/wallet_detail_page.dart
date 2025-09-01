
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
            titleSpacing: 0,
            title: Row(
              children: [
                const Icon(Icons.wallet),
                const SizedBox(width: 8),
                Text(name),
              ],
            ),
            bottom: const TabBar(
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white,
              indicatorColor: Colors.white,
              tabs: [
                Tab(text: 'Overview', icon: Icon(Icons.dashboard_customize_rounded, color: Colors.white)),
                Tab(text: 'Transactions', icon: Icon(Icons.swap_vert_rounded, color: Colors.white)),
                Tab(text: 'UTXOs', icon: Icon(Icons.account_tree_rounded, color: Colors.white)),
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







