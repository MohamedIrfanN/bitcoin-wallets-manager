import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:io' show File;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:path_provider/path_provider.dart'; // for saving .psbt on mobile/desktop

import '../data/api.dart';
import '../data/providers.dart';
import '../widgets/multisig_overview.dart';
import '../widgets/tx_list.dart';
import '../widgets/utxo_list.dart';

class MultisigWalletPage extends ConsumerWidget {
  final String name;
  const MultisigWalletPage({super.key, required this.name});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.watch(apiProvider);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Row(
            children: [
              const Icon(Icons.security_rounded),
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
            MsOverview(name: name),                  // Multisig Overview (no broadcast)
            TxList(name: name, api: api,),                      // You can replace with your single-sig Transactions tab widget
            UtxoList(name: name,api: api,),                    // You can replace with your single-sig UTXOs tab widget
          ],
        ),
      ),
    );
  }
}