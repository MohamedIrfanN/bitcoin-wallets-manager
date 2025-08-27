import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/api.dart';

class TxList extends StatefulWidget {
  final String name;
  final Api api;
  const TxList({required this.name, required this.api, super.key});

  @override
  State<TxList> createState() => TxListState();
}

class TxListState extends State<TxList> {
  static const int _pageSize = 10;
  int _limit = _pageSize;
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.api.listTx(widget.name, limit: _limit);
  }

  void _reload() {
    setState(() {
      _future = widget.api.listTx(widget.name, limit: _limit);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (_, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(child: Text('Error: ${snap.error}'));
        }
        final txs = snap.data ?? [];
        if (txs.isEmpty) return _TxEmptyState(onRefresh: _reload);

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Text(
                    'Recent Transactions',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: txs.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final t = txs[i];
                  final txid = (t['txid'] ?? '') as String;
                  final confs = (t['confirmations'] ?? 0) as int;
                  final amountRaw = t['amount'];
                  final num? amount =
                  amountRaw == null ? null : num.tryParse(amountRaw.toString());
                  final confirmed = confs > 0;

                  final bg = confirmed
                      ? scheme.primary.withOpacity(0.10)
                      : scheme.tertiary.withOpacity(0.10);
                  final iconColor = confirmed ? scheme.primary : scheme.tertiary;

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
                        backgroundColor: bg,
                        child: Icon(
                          confirmed ? Icons.check_circle : Icons.access_time,
                          color: iconColor,
                        ),
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _shorten(txid),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _StatusChip(confirmed: confirmed, confs: confs),
                        ],
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (amount != null)
                              Text(
                                '${_fmtSats(amount)}  •  ${_fmtBtc(amount)} BTC',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            Text(
                              'Tap to copy txid',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      trailing: Wrap(
                        spacing: 6,
                        children: [
                          IconButton(
                            tooltip: 'Copy txid',
                            icon: const Icon(Icons.copy_all_outlined),
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: txid));
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Txid copied')),
                              );
                            },
                          ),
                        ],
                      ),
                      onTap: () async {
                        await Clipboard.setData(ClipboardData(text: txid));
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Txid copied')),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
            if (txs.length >= _limit)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.expand_more),
                    label: const Text('Load more'),
                    onPressed: () {
                      setState(() {
                        _limit += _pageSize;
                        _future =
                            widget.api.listTx(widget.name, limit: _limit);
                      });
                    },
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  String _fmtSats(num n) => '${n.toInt()} sats';
  String _fmtBtc(num n) => (n / 100000000).toStringAsFixed(8);
}


class _StatusChip extends StatelessWidget {
  final bool confirmed;
  final int confs;
  const _StatusChip({required this.confirmed, required this.confs});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = confirmed ? scheme.primary : scheme.tertiary;
    final label = confirmed ? 'Confirmed ($confs)' : 'Unconfirmed';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color),
      ),
    );
  }
}

class _TxEmptyState extends StatelessWidget {
  final VoidCallback onRefresh;
  const _TxEmptyState({required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.receipt_long_outlined, size: 48, color: scheme.primary),
            const SizedBox(height: 12),
            Text(
              'No transactions yet',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Create a send transaction or receive testnet coins to see activity here.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
              onPressed: onRefresh,
            ),
          ],
        ),
      ),
    );
  }
}


String _shorten(String s) =>
    s.isEmpty ? '—' : (s.length <= 20 ? s : '${s.substring(0, 10)}…${s.substring(s.length - 8)}');