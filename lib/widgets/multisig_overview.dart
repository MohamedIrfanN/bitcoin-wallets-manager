import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/api.dart';
import '../data/providers.dart';

class MsOverview extends ConsumerStatefulWidget {
  final String name;
  const MsOverview({super.key, required this.name});

  @override
  ConsumerState<MsOverview> createState() => MsOverviewState();
}

class MsOverviewState extends ConsumerState<MsOverview> {
  bool _showBtc = true;
  bool _psbtOpen = false;

  void _toggleUnit() => setState(() => _showBtc = !_showBtc);

  late final Future<Map<String, dynamic>> _walletInfoFuture;

  @override
  void initState() {
    super.initState();
    final api = ref.read(apiProvider);
    _walletInfoFuture = api.getMsWalletInfo(widget.name);
  }

  @override
  Widget build(BuildContext context) {
    final api = ref.watch(apiProvider);
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      child: Center(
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
                    Expanded(
                      flex: 7,
                      child: _MsBalanceAndPsbtCard(
                        name: widget.name,
                        showBtc: _showBtc,
                        onToggleUnit: _toggleUnit,
                        api: api,
                      ),
                    ),
                    SizedBox(width: wide ? 24 : 16),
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
                              WalletInfoCard(walletName: widget.name, infoFuture: _walletInfoFuture)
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
      ),
    );
  }
}

class _MsBalanceAndPsbtCard extends StatefulWidget {
  final String name;
  final bool showBtc;
  final VoidCallback onToggleUnit;
  final Api api;

  const _MsBalanceAndPsbtCard({
    super.key,
    required this.name,
    required this.showBtc,
    required this.onToggleUnit,
    required this.api,
  });

  @override
  State<_MsBalanceAndPsbtCard> createState() => _MsBalanceAndPsbtCardState();
}

class _MsBalanceAndPsbtCardState extends State<_MsBalanceAndPsbtCard>
    with TickerProviderStateMixin {

  bool _psbtOpen = false; // local PSBT panel state

  late Future<Map<String, dynamic>> _balanceFuture;

  @override
  void initState() {
    super.initState();
    _balanceFuture = widget.api.getWalletBalance(widget.name); // memoize once
  }

  // Optional: expose a refresh if you ever need it:
  Future<void> _refreshBalance() async {
    setState(() {
      _balanceFuture = widget.api.getWalletBalance(widget.name);
    });
  }
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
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
        future: _balanceFuture,
        builder: (_, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: const [
                  SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 10),
                  Text('Loading balance…'),
                ],
              ),
            );
          }
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Error: ${snap.error}'),
            );
          }

          final data = snap.data ?? {};
          final sats = (data['balance_sats'] ?? 0) as num;
          final network = (data['network'] ?? 'testnet').toString();
          final btc = sats / 100000000;
          final balanceStr = widget.showBtc ? '${btc.toStringAsFixed(8)} BTC' : _fmtSats(sats);

          return AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.security_rounded, color: scheme.primary, size: 28),
                    ),
                    const SizedBox(width: 12),
                    Text('Multisig Wallet',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const Spacer(),
                    _NetworkChip(network: network),
                  ],
                ),
                const SizedBox(height: 18),

                // balance
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
                        child: Text(balanceStr,
                            style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    TextButton.icon(
                      onPressed: widget.onToggleUnit,
                      icon: const Icon(Icons.swap_vert_rounded),
                      label: Text(widget.showBtc ? 'Show sats' : 'Show BTC'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // open PSBT builder
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.description_outlined),
                    label: const Text('Create & Sign PSBT'),
                    onPressed: () => setState(() => _psbtOpen = true),
                  ),
                ),

                // collapsible PSBT panel; starts closed (takes no height)
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, anim) =>
                      SizeTransition(sizeFactor: anim, axisAlignment: -1.0, child: child),
                  child: _psbtOpen
                      ? Padding(
                    key: const ValueKey('psbt-open'),
                    padding: const EdgeInsets.only(top: 16),
                    child: _CreateSignPsbtForm(
                      walletName: widget.name,
                      onCancel: () => setState(() => _psbtOpen = false),
                    ),
                  )
                      : const SizedBox.shrink(key: ValueKey('psbt-closed')),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CreateSignPsbtForm extends ConsumerStatefulWidget {
  final String walletName;
  final VoidCallback onCancel;
  const _CreateSignPsbtForm({required this.walletName, required this.onCancel, super.key});

  @override
  ConsumerState<_CreateSignPsbtForm> createState() => _CreateSignPsbtFormState();
}

class _CreateSignPsbtFormState extends ConsumerState<_CreateSignPsbtForm> {
  final _addr = TextEditingController();
  final _amount = TextEditingController();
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
    _addr.removeListener(_onAddrChanged);
    _addr.dispose();
    _amount.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onAddrChanged() {
    _debounce?.cancel();
    final text = _addr.text.trim();

    if (text.isEmpty) {
      if (!mounted) return;
      setState(() => _addrError = null);
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted) return; // widget may have been disposed before timer fires
      setState(() => _checking = true);

      try {
        final api = ref.read(apiProvider);
        final ok = await api.validateRecipient(text);

        if (!mounted) return; // widget may be gone while awaiting
        setState(() => _addrError = ok ? null : 'Invalid address for this network');
      } catch (_) {
        if (!mounted) return;
        setState(() => _addrError = 'Unable to validate right now');
      } finally {
        if (!mounted) return;
        setState(() => _checking = false);
      }
    });
  }

  Future<void> _savePsbtFile(String base64Psbt) async {
    final bytes = Uint8List.fromList(base64Decode(base64Psbt));
    final fname = 'psbt_${widget.walletName}_${DateTime.now().millisecondsSinceEpoch}.psbt';


    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fname');
    await file.writeAsBytes(bytes);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved ${file.path}')));
    }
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
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: scheme.primary.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.description_outlined, color: scheme.primary),
                ),
                const SizedBox(width: 10),
                Text('Create & Sign PSBT',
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
            Row(
              children: [
                Expanded(
                  flex: 6,
                  child: TextFormField(
                    controller: _addr,
                    decoration: InputDecoration(
                      labelText: 'Recipient address',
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
                    validator: (_) => _addrError,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 4,
                  child: TextFormField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: false),
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Amount (sats)',
                      hintText: 'e.g. 12000',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Enter amount';
                      final n = int.tryParse(v);
                      if (n == null || n <= 0) return 'Invalid amount';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: _busy
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.save_alt_rounded),
                    label: Text(_busy ? 'Creating…' : 'Create & Save TX'),
                    onPressed: _busy
                        ? null
                        : () async {
                      if (!_formKey.currentState!.validate()) return;
                      setState(() => _busy = true);
                      try {
                        final api = ref.read(apiProvider);
                        final to = _addr.text.trim();
                        final amt = int.parse(_amount.text.trim());

                        final res = await api.createAndSaveTx(
                          wallet: widget.walletName,
                          toAddress: to,
                          amountSats: amt,
                        );

                        if (!mounted) return;
                        final txid = res['txid']?.toString();
                        final savedTo = res['saved_to']?.toString();
                        await showTxSuccessDialog(
                          context,
                          title: 'Transaction created successfully',
                          txid: txid,
                          savedTo: savedTo,
                        );

                        widget.onCancel(); // collapse the form
                      } catch (e) {
                        if (!mounted) return;
                        await showTxErrorDialog(
                          context,
                          title: 'Failed to create transaction',
                          message: e.toString(),
                        );
                      } finally {
                        if (mounted) setState(() => _busy = false);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(onPressed: _busy ? null : widget.onCancel, child: const Text('Cancel')),
              ],
            ),
          ],
        ),
      ),
    );
  }


  Future<void> showTxSuccessDialog(
      BuildContext context, {
        required String title,
        String? txid,
        String? savedTo,
      }) async {
    final scheme = Theme.of(context).colorScheme;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.primary.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.check_rounded, size: 48, color: scheme.primary),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            // details
            if (txid != null && txid.isNotEmpty) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Txid', style: Theme.of(context).textTheme.labelMedium),
              ),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.surfaceVariant.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: SelectableText(
                  txid,
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ),
            ],
            if (savedTo != null && savedTo.isNotEmpty) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Saved file', style: Theme.of(context).textTheme.labelMedium),
              ),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.surfaceVariant.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: SelectableText(
                  savedTo,
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (txid != null && txid.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.copy_all_rounded),
              label: const Text('Copy txid'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: txid));
                // ignore: use_build_context_synchronously
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Txid copied')),
                );
              },
            ),
          if (savedTo != null && savedTo.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy path'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: savedTo));
                // ignore: use_build_context_synchronously
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Path copied')),
                );
              },
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> showTxErrorDialog(
      BuildContext context, {
        required String title,
        required String message,
      }) async {
    final scheme = Theme.of(context).colorScheme;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.error.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.error_outline_rounded, size: 48, color: scheme.error),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.error,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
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

    // a pleasant green that works in light/dark
    final receiveGreen = Colors.green.shade600;

    return Card(
      elevation: 4,
      surfaceTintColor: Colors.white, // keep Material3 from washing the color
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: receiveGreen.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.call_received_rounded, color: receiveGreen),
                ),
                const SizedBox(width: 12),
                Text(
                  'Receive',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                Row(
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: _loading ? null : () => _fetchAddr(fresh: true),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('New address'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: _loading ? null : _showHistorySheet,
                      icon: const Icon(Icons.history),
                      label: const Text('History'),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Body
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text(_error!)),
              )
            else ...[
                SelectableText(
                  addr,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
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
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Address copied')),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Share this address to receive BTC.',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // QR tile with subtle elevation
                Center(
                  child: Material(
                    elevation: 3,
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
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
                ),
              ],
          ],
        ),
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
                    child: Builder(
                      builder: (ctx) {
                        final scrollCtrl = ScrollController();
                        return FutureBuilder<List<Map<String, dynamic>>>(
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
                              controller: scrollCtrl,           // <-- attach here
                              thumbVisibility: true,
                              child: ListView.separated(
                                controller: scrollCtrl,        // <-- and here
                                primary: false,                // avoid PrimaryScrollController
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
                                      child: Text(
                                        idx == null ? '—' : idx.toString(),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    title: SelectableText(
                                      addr,
                                      style: Theme.of(ctx)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(fontFamily: 'monospace'),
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


// --- Compact Wallet Info Card -------------------------------------------------

class WalletInfoCard extends StatelessWidget {
  final String walletName;
  final Future<Map<String, dynamic>> infoFuture;
  const WalletInfoCard({
    super.key,
    required this.walletName,
    required this.infoFuture,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FutureBuilder<Map<String, dynamic>>(
          future: infoFuture,
          builder: (_, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const SizedBox(height: 140, child: Center(child: CircularProgressIndicator()));
            }
            if (snap.hasError) {
              return SizedBox(height: 140, child: Center(child: Text('Error: ${snap.error}')));
            }

            final data          = snap.data ?? const {};
            final network       = (data['network'] ?? 'testnet').toString();
            final masterAddress = (data['master_address'] ?? '').toString();
            final privateWif    = (data['private_wif'] ?? '').toString();
            final mRequired     = data['sign_required'];        // may be null for single-sig
            final cosigners     = (data['cosigners_pub'] as List?)?.cast<String>() ?? const <String>[];

            return LayoutBuilder(
              builder: (context, c) {
                final twoCols = c.maxWidth >= 520;
                final left = <Widget>[
                  _Header(icon: Icons.key_rounded, title: 'Wallet Info'),
                  const SizedBox(height: 8),
                  _KV(label: 'Wallet', value: walletName),
                  _KV(label: 'Network', value: network),
                  _KV(label: 'Master address', value: masterAddress, copyable: true),
                  _KV(label: 'Private key (WIF)', value: privateWif, copyable: true),
                ];

                final right = <Widget>[
                  if (mRequired != null) ...[
                    const _SectionDivider(),
                    _KV(label: 'Signatures required', value: '$mRequired'),
                  ],
                  if (cosigners.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    _CosignersBlock(cosigners: cosigners),
                  ],
                ];

                return twoCols
                    ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: left)),
                    const SizedBox(width: 16),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: right)),
                  ],
                )
                    : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...left,
                    if (right.isNotEmpty) ...[
                      const _SectionDivider(),
                      ...right,
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

// --- Small section divider (tight spacing) ------------------------------------

class _SectionDivider extends StatelessWidget {
  const _SectionDivider();

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.outlineVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Divider(height: 1, thickness: 1, color: c),
    );
  }
}

// --- Compact header -----------------------------------------------------------

class _Header extends StatelessWidget {
  final IconData icon;
  final String title;
  const _Header({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: scheme.primary.withOpacity(0.10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: scheme.primary),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

// --- Key/Value row (dense, no overflow) --------------------------------------

class _KV extends StatelessWidget {
  final String label;
  final String value;
  final bool copyable;

  const _KV({
    required this.label,
    required this.value,
    this.copyable = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontFamily: 'monospace',
      height: 1.15, // tighter line-height
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(width: 8),
          // Full value, fully visible (wraps across lines as needed)
          Expanded(
            child: SelectableText(
              value.isEmpty ? '—' : value,
              style: textStyle,
              // fully visible
            ),
          ),
          if (copyable)
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              tooltip: 'Copy',
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: value.isEmpty
                  ? null
                  : () async {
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



class _CosignersBlock extends StatelessWidget {
  final List<String> cosigners;
  const _CosignersBlock({required this.cosigners});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: scheme.secondary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.group_rounded, color: scheme.secondary, size: 18),
            ),
            const SizedBox(width: 8),
            Text('Cosigners (${cosigners.length})',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
        children: [
          const SizedBox(height: 4),
          ...List.generate(cosigners.length, (i) {
            final k = cosigners[i];
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 128,
                    child: Text('Cosigner ${i + 1}',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SelectableText(
                      k,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontFamily: 'monospace',
                        height: 1.15,
                      ),
                    ),
                  ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                    tooltip: 'Copy',
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    onPressed: () => Clipboard.setData(ClipboardData(text: k)),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 4),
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