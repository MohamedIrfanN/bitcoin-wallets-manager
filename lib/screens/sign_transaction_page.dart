import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/providers.dart';

class SignTransactionPage extends ConsumerStatefulWidget {
  final String? walletName; // optional
  const SignTransactionPage({super.key, this.walletName});

  @override
  ConsumerState<SignTransactionPage> createState() => _SignTransactionPageState();
}

class _SignTransactionPageState extends ConsumerState<SignTransactionPage> {
  final _formKey = GlobalKey<FormState>();
  final _mnemonicKey = GlobalKey<FormFieldState<String>>();

  final _pathCtrl = TextEditingController();
  final _mnemonicCtrl = TextEditingController();

  bool _checkBusy = false;
  bool _signBusy = false;
  bool _broadcastBusy = false;

  bool _verified = false;
  bool _saved = false;
  bool _showMnemonic = false; // only shown when not verified
  bool _obscureMnemonic = true;

  int _signs = 0;        // collected so far
  int _neededRem = 0;    // remaining to reach threshold (NOT total)
  Map<String, dynamic>? _txInfo;

  String? _txid; // set after broadcasting
  bool _infoExpanded = false;

  // used only to skip mnemonic validation on "Check"
  bool _isCheckButton = true;

  // ---- helpers --------------------------------------------------------------

  int _asInt(dynamic v) {
    if (v is int) return v;
    if (v is String) return int.tryParse(v) ?? 0;
    // allow num
    if (v is num) return v.toInt();
    return 0;
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _dialog({
    required String title,
    required List<String> lines,
    required bool success,
  }) async {
    final c = Theme.of(context).colorScheme;
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (success ? c.primary : c.error).withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                success ? Icons.check_rounded : Icons.error_outline_rounded,
                size: 48,
                color: success ? c.primary : c.error,
              ),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            if (lines.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...lines.map(
                    (l) => SelectableText(
                  l,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ),
            ],
          ],
        ),
        actions: [TextButton(onPressed: ()  {
          Navigator.of(context).pop();
          _check(showDialogue: false);
        }, child: const Text('Close'))],
      ),
    );
  }

  String _prettyJson(Map<String, dynamic> data) {
    try {
      return const JsonEncoder.withIndent('  ').convert(data);
    } catch (_) {
      return data.toString();
    }
  }

  // ---- actions --------------------------------------------------------------

  Future<void> _check({bool showDialogue = true}) async {
    final path = _pathCtrl.text.trim();
    if (path.isEmpty) {
      _snack('Enter a file path first');
      return;
    }

    setState(() {
      _checkBusy = true;
      _txInfo = null;
      _verified = false;
      _saved = false;
      _showMnemonic = false;
      _txid = null;
      _signs = 0;
      _neededRem = 0;
    });

    try {
      final api = ref.read(apiProvider);
      final res = await api.msCheckTx(path: path);

      final verified = res['verified'] == true;
      final info = (res['info'] is Map<String, dynamic>)
          ? (res['info'] as Map<String, dynamic>)
          : (res['info'] == null ? null : Map<String, dynamic>.from(res['info'] as Map));
      final signs = _asInt(res['signs']);
      final neededRem = _asInt(res['signs_needed']);

      if (!mounted) return;
      setState(() {
        _verified = verified;
        _txInfo = info;
        _showMnemonic = !verified;   // only ask for mnemonic if not verified yet
        _signs = signs;
        _neededRem = neededRem;
      });
      if(showDialogue)
      {
        _dialog(
          title: verified ? 'Transaction is already verified' : 'Transaction not fully signed',
          lines: [
            'Verified: $verified',
            if (info != null) 'Info received (expand below).',
          ],
          success: verified,
        );
      }
    } catch (e) {
      _dialog(title: 'Check failed', lines: ['$e'], success: false);
    } finally {
      if (mounted) setState(() => _checkBusy = false);
    }
  }

  Future<void> _sign() async {
    final path = _pathCtrl.text.trim();
    _isCheckButton = false;
    if (path.isEmpty) {
      _snack('Enter a file path first');
      return;
    }

    // validate mnemonic only when field is visible
    if (_showMnemonic) {
      final ok = _mnemonicKey.currentState?.validate() ?? false;
      if (!ok) return;
    }

    setState(() {
      _signBusy = true;
      _saved = false;
      _txid = null;
    });

    try {
      final api = ref.read(apiProvider);
      final res = await api.msSignTx(
        path: path,
        mnemonic: _mnemonicCtrl.text.trim(),
      );

      final saved = res['saved'] == true;
      final verified = res['verified'] == true;
      final info = (res['info'] is Map<String, dynamic>)
          ? (res['info'] as Map<String, dynamic>)
          : (res['info'] == null ? null : Map<String, dynamic>.from(res['info'] as Map));
      final signs = _asInt(res['signs']);
      final neededRem = _asInt(res['signs_needed']);

      if (!mounted) return;
      setState(() {
        _saved = saved;
        _verified = verified;
        if (info != null) _txInfo = info;
        _showMnemonic = !verified; // keep asking for mnemonic if still not verified
        _signs = signs;
        _neededRem = neededRem;
      });

      _dialog(
        title: saved ? 'Transaction signed' : 'Signing failed',
        lines: ['Saved: $saved', 'Verified: $verified'],
        success: saved,
      );
    } catch (e) {
      _dialog(title: 'Signing failed', lines: ['$e'], success: false);
    } finally {
      if (mounted) setState(() => _signBusy = false);
    }
  }

  Future<void> _broadcast() async {
    final path = _pathCtrl.text.trim();
    if (path.isEmpty) {
      _snack('Enter a file path first');
      return;
    }
    // enable broadcast only when verified AND no signatures remaining
    final canBroadcast = _verified && _neededRem <= 0;
    if (!canBroadcast) {
      _snack('Not enough signatures yet');
      return;
    }

    setState(() => _broadcastBusy = true);
    try {
      final api = ref.read(apiProvider);
      final res = await api.msBroadcastTx(path: path);
      final txid = res['txid']?.toString();

      if (!mounted) return;
      setState(() => _txid = txid);

      _dialog(
        title: (txid != null && txid.isNotEmpty) ? 'Broadcasted successfully' : 'Broadcast failed',
        lines: [
          if (txid != null && txid.isNotEmpty) 'Txid: $txid',
        ],
        success: txid != null && txid.isNotEmpty,
      );
    } catch (e) {
      _dialog(title: 'Broadcast failed', lines: ['$e'], success: false);
    } finally {
      if (mounted) setState(() => _broadcastBusy = false);
    }
  }

  // ---- build ---------------------------------------------------------------

  @override
  void dispose() {
    _pathCtrl.dispose();
    _mnemonicCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final verifiedChip = Chip(
      label: Text(_verified ? 'Verified' : 'Not verified'),
      avatar: Icon(
        _verified ? Icons.verified_rounded : Icons.verified_outlined,
        size: 18,
        color: _verified ? Colors.green : scheme.onSurfaceVariant,
      ),
      backgroundColor: _verified ? Colors.green.withOpacity(0.12) : scheme.surfaceContainerHighest,
      shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
    );

    final canBroadcast = _verified && _neededRem <= 0 && !_broadcastBusy && !_checkBusy && !_signBusy;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: const [
            Icon(Icons.edit_document, size: 20),
            SizedBox(width: 8),
            Text('Sign Transaction'),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.primary.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.shield_outlined, color: scheme.primary),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Multisig — Sign & Broadcast',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const Spacer(),
                          verifiedChip,
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Path + Check row
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _pathCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Transaction file path',
                                hintText: r'Examples: C:\Users\..   or   /Users/..',
                                prefixIcon: Icon(Icons.drive_file_move_outline),
                                border: OutlineInputBorder(),
                                helperText: 'Absolute path to a .tx file on this machine.',
                              ),
                              style: const TextStyle(fontFamily: 'monospace'),
                              validator: (v) {
                                final s = (v ?? '').trim();
                                if (s.isEmpty) return 'Please enter an absolute file path';
                                if (!s.toLowerCase().endsWith('.tx')) return 'Path should point to a .tx file';
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          FilledButton.icon(
                            onPressed: (_checkBusy || _signBusy || _broadcastBusy)
                                ? null
                                : () {
                              _isCheckButton = true;
                              if (_formKey.currentState?.validate() ?? false) _check();
                            },
                            icon: _checkBusy
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.search_rounded),
                            label: Text(_checkBusy ? 'Checking…' : 'Check'),
                          ),
                        ],
                      ),

                      // info + signature status
                      if (_txInfo != null) ...[
                        const SizedBox(height: 12),
                        _SignatureStatus(signs: _signs, neededRemaining: _neededRem),
                        const SizedBox(height: 12),
                        Theme(
                          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            initiallyExpanded: _infoExpanded,
                            onExpansionChanged: (v) => setState(() => _infoExpanded = v),
                            tilePadding: const EdgeInsets.symmetric(horizontal: 8),
                            childrenPadding: const EdgeInsets.only(bottom: 8, left: 8, right: 8),
                            leading: const Icon(Icons.info_outline_rounded),
                            title: const Text('Transaction info', style: TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(
                              _verified ? 'Verified ✅' : 'Not verified ❌',
                              style: TextStyle(
                                color: _verified ? Colors.green : Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            children: [
                              Container(
                                height: 300,
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: SingleChildScrollView(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      SelectableText(
                                        _prettyJson(_txInfo!),
                                        style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5, height: 1.2),
                                      ),
                                      const SizedBox(height: 10),
                                      OutlinedButton.icon(
                                        onPressed: () async {
                                          await Clipboard.setData(ClipboardData(text: _prettyJson(_txInfo!)));
                                          if (!mounted) return;
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Transaction info copied')),
                                          );
                                        },
                                        icon: const Icon(Icons.copy_all_rounded),
                                        label: const Text('Copy JSON'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Mnemonic (only if not verified after check/sign)
                      if (_showMnemonic) ...[
                        const SizedBox(height: 12),
                        StatefulBuilder(
                          builder: (context, setLocal) {
                            final hidden = _obscureMnemonic;
                            return TextFormField(
                              key: _mnemonicKey,
                              controller: _mnemonicCtrl,
                              obscureText: hidden,
                              obscuringCharacter: '•',
                              enableSuggestions: false,
                              autocorrect: false,
                              minLines: 1,  // obscured fields cannot be multiline
                              maxLines: 1,
                              decoration: InputDecoration(
                                labelText: 'Cosigner mnemonic (BIP39)',
                                hintText: 'twelve to twenty-four words…',
                                prefixIcon: const Icon(Icons.key_rounded),
                                border: const OutlineInputBorder(),
                                suffixIcon: IconButton(
                                  tooltip: hidden ? 'Show' : 'Hide',
                                  onPressed: () => setState(() => _obscureMnemonic = !_obscureMnemonic),
                                  icon: Icon(hidden ? Icons.visibility : Icons.visibility_off),
                                ),
                                helperText: 'We derive keys locally to sign. Keep this secret.',
                              ),
                              validator: (v) {
                                if (_isCheckButton) return null; // skip validation on Check
                                final s = (v ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
                                final wc = s.isEmpty ? 0 : s.split(' ').length;
                                if (wc < 12 || wc > 24) return 'Enter a valid 12–24 word mnemonic';
                                return null;
                              },
                            );
                          },
                        ),
                      ],

                      const SizedBox(height: 14),

                      // Actions
                      Row(
                        children: [
                          if (_showMnemonic)
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: (_signBusy || _checkBusy || _broadcastBusy) ? null : _sign,
                                icon: _signBusy
                                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.draw_rounded),
                                label: Text(_signBusy ? 'Signing…' : 'Sign'),
                              ),
                            ),
                          if (_showMnemonic) const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: canBroadcast ? _broadcast : null,
                              icon: _broadcastBusy
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Icon(Icons.outbox_rounded),
                              label: Text(_broadcastBusy ? 'Broadcasting…' : 'Broadcast'),
                            ),
                          ),
                        ],
                      ),

                      if (_txid != null && _txid!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              const Icon(Icons.numbers_rounded, size: 18),
                              const SizedBox(width: 6),
                              Flexible(
                                child: SelectableText(
                                  'Txid: $_txid',
                                  style: Theme.of(context).textTheme.labelMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SignatureStatus extends StatelessWidget {
  final int signs;            // collected so far
  final int neededRemaining;  // how many more signatures required
  const _SignatureStatus({required this.signs, required this.neededRemaining});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final collected = signs.clamp(0, 1 << 30);
    final remaining = neededRemaining.clamp(0, 1 << 30);
    final totalRequired = (collected + remaining).clamp(0, 1 << 30);
    final pct = totalRequired == 0 ? 0.0 : collected / totalRequired;

    late final Color pillBg;
    late final Color pillFg;
    late final String text;

    if (totalRequired == 0) {
      pillBg = scheme.surfaceContainerHighest;
      pillFg = scheme.onSurfaceVariant;
      text = 'No signature threshold set';
    } else if (remaining <= 0) {
      pillBg = Colors.green.withOpacity(0.12);
      pillFg = Colors.green.shade700;
      text = 'Fully signed — $collected of $totalRequired collected';
    } else if (collected > 0) {
      pillBg = Colors.orange.withOpacity(0.14);
      pillFg = Colors.orange.shade800;
      text = 'Partially signed — $collected of $totalRequired (need $remaining more)';
    } else {
      pillBg = scheme.surfaceContainerHighest;
      pillFg = scheme.onSurfaceVariant;
      text = 'Waiting for signatures — 0 of $totalRequired collected';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: pillBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                remaining <= 0
                    ? Icons.verified_rounded
                    : (collected > 0 ? Icons.pending_actions_rounded : Icons.hourglass_empty_rounded),
                size: 18,
                color: pillFg,
              ),
              const SizedBox(width: 8),
              Text(
                text,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: pillFg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 8,
            backgroundColor: scheme.surfaceContainerHighest,
            color: remaining <= 0
                ? Colors.green
                : (collected > 0 ? Colors.orange : scheme.primary.withOpacity(0.35)),
          ),
        ),
      ],
    );
  }
}