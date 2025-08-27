import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/api.dart';

class UtxoList extends StatelessWidget {
  final String name;
  final Api api;
  const UtxoList({required this.name, required this.api, super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: api.listUtxos(name),
      builder: (_, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
        final utxos = snap.data ?? [];
        if (utxos.isEmpty) return const Center(child: Text('No UTXOs'));
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: utxos.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final u = utxos[i];
            final txid = (u['txid'] ?? '') as String;
            final vout = u['output_n']?.toString() ?? '?';
            final value = u['value']?.toString() ?? '0';
            final confs = (u['confirmations'] ?? 0) as int;

            return Card(
              elevation: 0.5,
              color: scheme.surfaceContainerHigh,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: scheme.secondary.withOpacity(0.10),
                  child: Icon(Icons.data_object, color: scheme.secondary),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_shorten(txid)}:$vout',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _Badge(label: confs > 0 ? 'conf $confs' : 'new'),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('value: $value sats'),
                ),
                trailing: IconButton(
                  tooltip: 'Copy outpoint',
                  icon: const Icon(Icons.copy_all_outlined),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: '$txid:$vout'));
                    // ignore: use_build_context_synchronously
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Outpoint copied')),
                    );
                  },
                ),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: '$txid:$vout'));
                  // ignore: use_build_context_synchronously
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Outpoint copied')),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  const _Badge({required this.label});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.secondary.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.secondary.withOpacity(0.35)),
      ),
      child: Text(
        label,
        style:
        Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.secondary),
      ),
    );
  }
}

String _shorten(String s) =>
    s.isEmpty ? '—' : (s.length <= 20 ? s : '${s.substring(0, 10)}…${s.substring(s.length - 8)}');