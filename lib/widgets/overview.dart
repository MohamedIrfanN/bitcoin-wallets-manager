import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../data/api.dart';
import '../data/providers.dart';

class Overview extends ConsumerStatefulWidget {
  final String name;
  const Overview({super.key, required this.name});

  @override
  ConsumerState<Overview> createState() => _OverviewState();
}

class _OverviewState extends ConsumerState<Overview> {
  bool _showBtc = true;
  bool _sendOpen = false; // controls the collapsible send panel
  late final Future<Map<String, dynamic>> _walletInfoFuture;

  // pass a callback down to open the send panel
  void _openSend() => setState(() => _sendOpen = true);
  void _closeSend() => setState(() => _sendOpen = false);
  void _toggleUnit() => setState(() => _showBtc = !_showBtc);

  @override
  void initState() {
    super.initState();
    final api = ref.read(apiProvider);           // read (don’t watch) to avoid rebuilds
    _walletInfoFuture = api.getWalletInfo(widget.name);  // resolve once
  }

  @override
  Widget build(BuildContext context) {
    final api = ref.watch(apiProvider);
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: LayoutBuilder(
            builder: (context, c) {
              final wide = c.maxWidth >= 1024;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // LEFT: Balance + collapsible Send
                  Expanded(
                    flex: 7,
                    child: _BalanceCard(
                      name: widget.name,
                      showBtc: _showBtc,
                      onToggleUnit: _toggleUnit,
                      onSendPressed: _openSend,
                      sendOpen: _sendOpen,
                      onCloseSend: _closeSend,
                      api: api,
                    ),
                  ),
                  SizedBox(width: wide ? 24 : 16),
                  // RIGHT: Receive — fit content only (no full-screen stretch)
                  Flexible(
                    flex: 5,
                    fit: FlexFit.loose,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ReceiveCard(name: widget.name, api: api),
                            const SizedBox(height: 16),
                            _WalletInfoCard(                   // 👇 use the cached future
                              name: widget.name,
                              infoFuture: _walletInfoFuture,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final String name;
  final bool showBtc;
  final VoidCallback onToggleUnit;
  final VoidCallback onSendPressed;
  final bool sendOpen;
  final VoidCallback onCloseSend;
  final Api api;

  const _BalanceCard({
    required this.name,
    required this.showBtc,
    required this.onToggleUnit,
    required this.onSendPressed,
    required this.sendOpen,
    required this.onCloseSend,
    required this.api,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primaryContainer.withOpacity(0.55),
            scheme.surfaceContainerHigh,
            scheme.surface,
          ],
        ),
        border: Border.all(color: scheme.outlineVariant),
      ),
      padding: const EdgeInsets.all(20),
      child: FutureBuilder<Map<String, dynamic>>(
        future: api.getWalletBalance(name),
        builder: (_, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()));
          }
          if (snap.hasError) {
            return SizedBox(height: 220, child: Center(child: Text('Error: ${snap.error}')));
          }
          final data = snap.data ?? {};
          final sats = (data['balance_sats'] ?? 0) as num;
          final network = (data['network'] ?? 'testnet').toString();
          final btc = sats / 100000000;
          final balanceStr = showBtc ? '${btc.toStringAsFixed(8)} BTC' : _fmtSats(sats);

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.currency_bitcoin, color: scheme.primary, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Text('Balance',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  const Spacer(),
                  _NetworkChip(network: network),
                ],
              ),
              const SizedBox(height: 18),

              // Big balance + unit toggle
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        balanceStr,
                        style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton.icon(
                    onPressed: onToggleUnit,
                    icon: const Icon(Icons.swap_vert_rounded),
                    label: Text(showBtc ? 'Show sats' : 'Show BTC'),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Primary actions row
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.send_rounded),
                      label: const Text('Send'),
                      onPressed: onSendPressed,
                    ),
                  ),
                  // const SizedBox(width: 12),
                  // Expanded(
                  //   child: OutlinedButton.icon(
                  //     icon: const Icon(Icons.call_received_rounded),
                  //     label: const Text('Receive'),
                  //     onPressed: () {
                  //       // The right panel is visible; optionally scroll into view if the page scrolls
                  //       PrimaryScrollController.of(context)?.animateTo(
                  //         0,
                  //         duration: const Duration(milliseconds: 250),
                  //         curve: Curves.easeOut,
                  //       );
                  //     },
                  //   ),
                  // ),
                ],
              ),

              // Collapsible Send panel
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: sendOpen
                    ? Padding(
                  key: const ValueKey('send-open'),
                  padding: const EdgeInsets.only(top: 16),
                  child: _SendForm(
                    walletName: name,
                    onCancel: onCloseSend,
                    currentBalanceSats: sats.toInt(),
                  ),
                )
                    : const SizedBox.shrink(key: ValueKey('send-closed')),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SendForm extends ConsumerStatefulWidget {
  final String walletName;
  final int currentBalanceSats;
  final VoidCallback onCancel;
  const _SendForm({
    required this.walletName,
    required this.onCancel,
    required this.currentBalanceSats,
    super.key,
  });

  @override
  ConsumerState<_SendForm> createState() => _SendFormState();
}

class _SendFormState extends ConsumerState<_SendForm> {
  final _addr = TextEditingController();
  final _amount = TextEditingController();
  final _message = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _busy = false;
  String? _addrError;
  bool _checking = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _addr.addListener(_onAddrChanged);
  }

  @override
  void dispose() {
    _addr.dispose();
    _amount.dispose();
    _message.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onAddrChanged() {
    _debounce?.cancel();
    final text = _addr.text.trim();
    if (text.isEmpty) {
      setState(() => _addrError = null);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      setState(() => _checking = true);
      try {
        final api = ref.read(apiProvider);
        final ok = await api.validateRecipient(text);
        setState(() => _addrError = ok ? null : 'Invalid address for this network');
      } catch (_) {
        setState(() => _addrError = 'Unable to validate right now');
      } finally {
        if (mounted) setState(() => _checking = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface.withOpacity(0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            // Title row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: scheme.primary.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.send_rounded, color: scheme.primary),
                ),
                const SizedBox(width: 10),
                Text('Send BTC',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const Spacer(),
                TextButton.icon(
                  onPressed: _busy ? null : widget.onCancel,
                  icon: const Icon(Icons.close_rounded),
                  label: const Text('Close'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Fields
            Row(
              children: [
                // Address
                Expanded(
                  flex: 6,
                  child: TextField(
                    controller: _addr,
                    decoration: InputDecoration(
                      labelText: 'Recipient address',
                      labelStyle: TextStyle(color: Colors.grey.shade600),
                      border: const OutlineInputBorder(),
                      errorText: _addrError,
                      suffixIcon: _checking
                          ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                          : (_addrError == null && _addr.text.isNotEmpty)
                          ? const Icon(Icons.check_circle_outline)
                          : null,
                    ),
                    autofillHints: const [AutofillHints.oneTimeCode], // harmless helper
                  ),
                ),
                const SizedBox(width: 12),
                // Amount
                Expanded(
                  flex: 4,
                  child: TextFormField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: false),
                    decoration: InputDecoration(
                      labelText: 'Amount (sats)',
                      hintText: 'e.g. 12000',
                      prefixIcon: const Icon(Icons.numbers_rounded),
                      suffixIcon: IconButton(
                        tooltip: 'Use max (minus fee)',
                        onPressed: _busy
                            ? null
                            : () {
                          _amount.text = widget.currentBalanceSats.toString();
                          setState(() {});
                        },
                        icon: const Icon(Icons.speed_rounded),
                      ),
                      border: const OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.transparent
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Enter amount';
                      final n = int.tryParse(v);
                      if (n == null || n <= 0) return 'Invalid amount';
                      if (n > widget.currentBalanceSats) return 'Insufficient funds';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Optional OP_RETURN message
            TextFormField(
              controller: _message,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Message (OP_RETURN, optional)',
                hintText: 'Short text (<=80 bytes is safe)',
                prefixIcon: Icon(Icons.notes_outlined),
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.transparent
              ),
            ),
            const SizedBox(height: 14),

            // Actions
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.lock_outline),
                    label: Text(_busy ? 'Creating…' : 'Send'),
                    onPressed: _busy
                        ? null
                        : () async {
                      if (!_formKey.currentState!.validate()) return;
                      setState(() => _busy = true);
                      try {
                        final api = ref.read(apiProvider);

                        final to = _addr.text.trim();
                        final amt = int.parse(_amount.text.trim());
                        final msg = _message.text.trim().isEmpty ? null : _message.text.trim();

                        final res = await api.createAndBroadcast(
                          wallet: widget.walletName,
                          toAddress: to,
                          amountSats: amt,
                          message: msg,
                        );
                        final txid = res['txid']?.toString();

                        if (!mounted) return;
                        if (txid != null && txid.isNotEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Broadcasted ✓  txid: $txid')),
                          );
                          widget.onCancel(); // collapse the form
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Created, but no txid returned')),
                          );
                        }
                      } catch (e) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Failed: $e')),
                        );
                      } finally {
                        if (mounted) setState(() => _busy = false);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: _busy ? null : widget.onCancel,
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiveCard extends StatefulWidget {
  final String name;
  final Api api;
  const _ReceiveCard({required this.name, required this.api, Key? key}) : super(key: key);

  @override
  State<_ReceiveCard> createState() => _ReceiveCardState();
}

class _ReceiveCardState extends State<_ReceiveCard> {
  String? _addr;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchAddr(fresh: false); // load initial/default address
  }

  Future<void> _fetchAddr({required bool fresh}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.api.getReceiveAddress(widget.name, fresh: fresh);
      final a = (res['address'] ?? '').toString();
      setState(() => _addr = a.isNotEmpty ? a : null);
      if (fresh && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('New address generated')),
        );
      }
    } catch (e) {
      setState(() => _error = 'Error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final addr = _addr ?? '—';

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.secondary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.call_received_rounded, color: scheme.secondary),
              ),
              const SizedBox(width: 12),
              Text('Receive',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const Spacer(),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _loading ? null : () => _fetchAddr(fresh: true),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('New address'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _showHistorySheet,
                    icon: const Icon(Icons.history),
                    label: const Text('History'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            SizedBox(height: 220, child: Center(child: Text(_error!)))
          else ...[
              SelectableText(
                addr,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.copy_all_outlined),
                    label: const Text('Copy address'),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: addr));
                      if (!mounted) return;
                      ScaffoldMessenger.of(context)
                          .showSnackBar(const SnackBar(content: Text('Address copied')));
                    },
                  ),
                  const SizedBox(width: 8),
                  Text('Share this address to receive BTC.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: 16),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: QrImageView(
                    data: addr,
                    version: QrVersions.auto,
                    size: 180,
                    gapless: true,
                  ),
                ),
              ),
            ],
        ],
      ),
    );
  }




  Future<void> _showHistorySheet() async {
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: SizedBox(
            height: 420, // fixed height, scrollable list inside
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.history, color: scheme.primary),
                      const SizedBox(width: 8),
                      Text('Receive address history',
                          style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded),
                        label: const Text('Close'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Divider(height: 1),

                  // Load history here, not via setState on the parent
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: widget.api.getReceiveHistory(widget.name, limit: 50),
                      builder: (ctx, snap) {
                        if (snap.connectionState != ConnectionState.done) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snap.hasError) {
                          return Center(child: Text('Failed to load: ${snap.error}'));
                        }
                        final items = snap.data ?? const [];
                        if (items.isEmpty) {
                          return const Center(child: Text('No history yet'));
                        }
                        return Scrollbar(
                          thumbVisibility: true,
                          child: ListView.separated(
                            padding: const EdgeInsets.only(top: 8),
                            itemCount: items.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final it = items[i];
                              final idx = it['index'];
                              final addr = (it['address'] ?? '').toString();
                              return ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                                leading: CircleAvatar(
                                  radius: 14,
                                  child: Text(idx == null ? '—' : idx.toString(), style: const TextStyle(fontSize: 12)),
                                ),
                                title: SelectableText(
                                  addr,
                                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(fontFamily: 'monospace'),
                                ),
                                trailing: IconButton(
                                  tooltip: 'Copy',
                                  icon: const Icon(Icons.copy_all_rounded),
                                  onPressed: () async {
                                    await Clipboard.setData(ClipboardData(text: addr));
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      const SnackBar(content: Text('Address copied')),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}



class _WalletInfoCard extends StatelessWidget {
  final String name;
  final Future<Map<String, dynamic>> infoFuture;
  const _WalletInfoCard({required this.name, required this.infoFuture, Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      padding: const EdgeInsets.all(20),
      child: FutureBuilder<Map<String, dynamic>>(
        future: infoFuture, // ← same future every build = no refetch, no spinner
        builder: (_, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()));
          }
          if (snap.hasError) {
            return SizedBox(height: 160, child: Center(child: Text('Error: ${snap.error}')));
          }

          final data = snap.data ?? {};
          final network = (data['network'] ?? 'testnet').toString();
          final masterAddress = (data['master_address'] ?? '').toString();
          final privateKey = (data['private_wif'] ?? '').toString();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.key, color: scheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Text('Wallet Info',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 12),
              _InfoRow(label: 'Wallet', value: name),
              _InfoRow(label: 'Network', value: network),
              _InfoRow(label: 'Master Address', value: masterAddress, copyable: true),
              _InfoRow(label: 'Private Key (WIF)', value: privateKey, copyable: true,),
            ],
          );
        },
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool copyable;

  const _InfoRow({
    required this.label,
    required this.value,
    this.copyable = false,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                fontFamily: 'monospace',
              ),
            ),
          ),
          if (copyable)
            IconButton(
              tooltip: 'Copy',
              icon: const Icon(Icons.copy_all_rounded),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: value));
                // ignore: use_build_context_synchronously
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$label copied')),
                );
              },
            ),
        ],
      ),
    );
  }
}








class _NetworkChip extends StatelessWidget {
  final String network;
  const _NetworkChip({required this.network});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.primary.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.primary.withOpacity(0.30)),
      ),
      child: Text(network, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.primary)),
    );
  }
}

String _fmtSats(num n) {
  final i = n.toInt();
  final s = i.toString();
  final sb = StringBuffer();
  for (int j = 0; j < s.length; j++) {
    final k = s.length - j;
    sb.write(s[j]);
    if (k > 1 && k % 3 == 1) sb.write(',');
  }
  return '${sb.toString()} sats';
}