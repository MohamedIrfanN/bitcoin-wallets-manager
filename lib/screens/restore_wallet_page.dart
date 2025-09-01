// restore_wallet_page.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // (optional, for any future clipboard actions)
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/providers.dart';
import '../data/api.dart';

enum WalletType { single, multisig }

class RestoreWalletPage extends ConsumerStatefulWidget {
  const RestoreWalletPage({super.key});

  @override
  ConsumerState<RestoreWalletPage> createState() => _RestoreWalletPageState();
}

class _RestoreWalletPageState extends ConsumerState<RestoreWalletPage> {
  final _formKey = GlobalKey<FormState>();

  // common
  final _nameCtrl = TextEditingController();
  final _mnemonicCtrl = TextEditingController();
  bool _busy = false;
  WalletType _type = WalletType.single;
  bool _obscureMnemonic = false;

  // multisig
  final List<TextEditingController> _cosignerCtrls = [TextEditingController()];
  final List<FocusNode> _cosignerFocus = [FocusNode()];

  int _mRequired = 2; // default m-of-n (will be clamped against total signers)

  int get _totalSigners => 1 /* you (mnemonic) */ + _cosignerCtrls.length;

  void _clampMRequired() {
    if (_mRequired < 1) _mRequired = 1;
    if (_mRequired > _totalSigners) _mRequired = _totalSigners;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _mnemonicCtrl.dispose();
    for (final c in _cosignerCtrls) c.dispose();
    for (final f in _cosignerFocus) f.dispose();
    super.dispose();
  }

  void _addCosignerField() {
    setState(() {
      _cosignerCtrls.add(TextEditingController());
      final node = FocusNode();
      _cosignerFocus.add(node);
      _clampMRequired();
      scheduleMicrotask(() => node.requestFocus());
    });
  }

  void _removeCosignerField(int index) {
    if (_cosignerCtrls.length == 1) return; // keep at least one
    setState(() {
      _cosignerCtrls.removeAt(index).dispose();
      _cosignerFocus.removeAt(index).dispose();
      _clampMRequired();
    });
  }

  Future<void> _submit() async {
    final form = _formKey.currentState;
    if (form == null) return;
    if (!form.validate()) return;

    setState(() => _busy = true);
    try {
      final api = ref.read(apiProvider);
      final name = _nameCtrl.text.trim();
      final mnemonic = _mnemonicCtrl.text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

      if (_type == WalletType.single) {
        await api.createWallet(name: name, mnemonic: mnemonic);
      } else {
        final cos = _cosignerCtrls
            .map((c) => c.text.trim())
            .where((s) => s.isNotEmpty)
            .toList(growable: false);

        final n = 1 + cos.length;
        if (_mRequired < 1 || _mRequired > n) {
          _toast(context, 'Signatures required must be between 1 and $n');
          return;
        }

        await api.createMultisigWallet(
          name: name,
          myMnemonic: mnemonic,
          cosignerXpubs: cos,
          mRequired: _mRequired,
        );
      }

      // refresh wallet list and go to the restored wallet
      ref.invalidate(walletsProvider);

      if (!mounted) return;
      await _showSuccessDialog(
        context,
        title: 'Wallet restored successfully',
        message: '‘$name’ is now available.',
        primaryActionText: 'Open wallet',
        onPrimaryAction: () {
          if(_type == WalletType.single){
            return GoRouter.of(context).go('/wallet/$name');
          }else{
            return GoRouter.of(context).go('/ms/$name');
          }
        },
      );

      // clear fields
      _nameCtrl.clear();
      _mnemonicCtrl.clear();
      for (final c in _cosignerCtrls) c.clear();
    } catch (e) {
      if (!mounted) return;
      _toast(context, 'Restore failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Restore Wallet')),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                            child: Icon(Icons.restore_page_outlined, color: scheme.primary),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Restore Wallet',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Recreate a wallet from a valid BIP39 mnemonic.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),

                      // Type selector
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            selected: _type == WalletType.single,
                            label: const Text('Single'),
                            onSelected: (v) => setState(() {
                              _type = WalletType.single;
                            }),
                          ),
                          ChoiceChip(
                            selected: _type == WalletType.multisig,
                            label: const Text('Multisig'),
                            onSelected: (v) => setState(() {
                              _type = WalletType.multisig;
                              _clampMRequired();
                              if (_mRequired < 2 && _totalSigners >= 2) {
                                _mRequired = 2; // sensible default
                              }
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Name + Mnemonic (always)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Name
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Wallet name',
                                hintText: 'e.g. restored001',
                                prefixIcon: Icon(Icons.badge_outlined),
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) {
                                final s = (v ?? '').trim();
                                if (s.isEmpty) return 'Enter a wallet name';
                                if (s.length < 3) return 'Too short';
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Mnemonic
                          Expanded(
                            flex: 7,
                            child: TextFormField(
                              controller: _mnemonicCtrl,
                              minLines: _obscureMnemonic ? 1 : 3,
                              maxLines: _obscureMnemonic ? 1 : 6,
                              obscureText: _obscureMnemonic,
                              obscuringCharacter: '•',
                              decoration: InputDecoration(
                                labelText: 'Mnemonic (12–24 words)',
                                hintText: 'word1 word2 word3 …',
                                prefixIcon: const Icon(Icons.key_outlined),
                                border: const OutlineInputBorder(),
                                helperText: 'Paste words separated by single spaces. Lowercase is fine.',
                                suffixIcon: IconButton(
                                  tooltip: _obscureMnemonic ? 'Show' : 'Hide',
                                  onPressed: () => setState(() => _obscureMnemonic = !_obscureMnemonic),
                                  icon: Icon(_obscureMnemonic ? Icons.visibility : Icons.visibility_off),
                                ),
                              ),
                              validator: (v) {
                                final s = (v ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
                                return _looksLikeMnemonic(s) ? null : 'Enter a valid mnemonic (12–24 words)';
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Multisig extras
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeIn,
                        child: _type == WalletType.multisig
                            ? _MultisigSection(
                          key: const ValueKey('multisig'),
                          cosignerCtrls: _cosignerCtrls,
                          cosignerFocus: _cosignerFocus,
                          onAdd: _addCosignerField,
                          onRemove: _removeCosignerField,
                          mRequired: _mRequired,
                          maxSigners: _totalSigners,
                          onChangeMRequired: (v) => setState(() => _mRequired = v),
                        )
                            : const SizedBox.shrink(),
                      ),
                      const SizedBox(height: 12),

                      // Actions
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              icon: _busy
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                  : const Icon(Icons.restore_outlined),
                              label: Text(_busy ? 'Restoring…' : 'Restore'),
                              onPressed: _busy ? null : _submit,
                            ),
                          ),
                          const SizedBox(width: 12),
                          TextButton.icon(
                            icon: const Icon(Icons.help_outline),
                            label: const Text('What’s valid?'),
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (_) => AlertDialog(
                                  title: const Text('Valid BIP39 mnemonic'),
                                  content: const Text(
                                    '• 12, 15, 18, 21, or 24 words from the BIP39 list\n'
                                        '• Lowercase words separated by single spaces\n'
                                        '• Optional passphrase is not supported here (yet)',
                                  ),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Security tip: Avoid restoring on shared devices. Prefer an isolated environment.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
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

/* ---------------------------- Multisig section ---------------------------- */

class _MultisigSection extends StatelessWidget {
  final List<TextEditingController> cosignerCtrls;
  final List<FocusNode> cosignerFocus;
  final void Function() onAdd;
  final void Function(int index) onRemove;

  final int mRequired;
  final int maxSigners; // you + cosigners
  final ValueChanged<int> onChangeMRequired;

  const _MultisigSection({
    super.key,
    required this.cosignerCtrls,
    required this.cosignerFocus,
    required this.onAdd,
    required this.onRemove,
    required this.mRequired,
    required this.maxSigners,
    required this.onChangeMRequired,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final safeM = (mRequired <= 0 || mRequired > maxSigners)
        ? maxSigners.clamp(1, maxSigners)
        : mRequired;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface.withOpacity(0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header + Add
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: scheme.secondary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.group_rounded, color: scheme.secondary),
              ),
              const SizedBox(width: 8),
              Text(
                'Cosigner public keys',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add pubkey'),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // m-of-n picker
          Row(
            children: [
              Expanded(
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Signatures required (m of n)',
                    border: OutlineInputBorder(),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      value: safeM,
                      items: List.generate(maxSigners - 1, (i) => i + 2).map((v) {
                        return DropdownMenuItem(value: v, child: Text('$v of $maxSigners'));
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) onChangeMRequired(v);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'How many signatures are required to spend.\n'
                    'n = you + cosigners ($maxSigners total).',
                child: const Icon(Icons.info_outline),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Dynamic fields for cosigners
          ...List.generate(cosignerCtrls.length, (i) {
            final ctrl = cosignerCtrls[i];
            final node = cosignerFocus[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      focusNode: node,
                      controller: ctrl,
                      style: const TextStyle(fontFamily: 'monospace'),
                      decoration: InputDecoration(
                        labelText: 'Cosigner ${i + 1} pubkey',
                        hintText: 'Enter Cosigner ${i + 1} pubkey',
                        prefixIcon: const Icon(Icons.vpn_key_outlined),
                        border: const OutlineInputBorder(),
                      ),
                      validator: (v) {
                        final s = (v ?? '').trim();
                        if (s.isEmpty) return 'Enter a pubkey or remove this field';
                        return _validExtendedPubkey(s) ? null : 'Invalid pubkey format';
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Remove',
                    onPressed: cosignerCtrls.length == 1 ? null : () => onRemove(i),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

/* ------------------------------ Helpers/UI ------------------------------- */

bool _looksLikeMnemonic(String s) {
  if (s.isEmpty) return false;
  final parts = s.split(' ');
  final n = parts.length;
  if (![12, 15, 18, 21, 24].contains(n)) return false;
  for (final w in parts) {
    if (!RegExp(r'^[a-z]+$').hasMatch(w)) return false;
  }
  return true;
}

bool _validExtendedPubkey(String s) {
  final cleaned = s.trim();

  // Must start with a known SLIP-132 prefix
  const prefixes = ['xpub', 'ypub', 'zpub', 'tpub', 'upub', 'vpub'];
  if (!prefixes.any((p) => cleaned.startsWith(p))) return false;

  // Must be base58-ish characters only
  final base58ish = RegExp(r'^[123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz]+$');
  if (!base58ish.hasMatch(cleaned)) return false;

  // Rough length guard (xpub/tpub ~111 chars; others similar)
  if (cleaned.length < 100 || cleaned.length > 120) return false;

  return true;
}

void _toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

Future<void> _showSuccessDialog(
    BuildContext context, {
      required String title,
      required String message,
      required String primaryActionText,
      required VoidCallback onPrimaryAction,
    }) async {
  final scheme = Theme.of(context).colorScheme;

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
              color: scheme.primary.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.check_rounded, size: 48, color: scheme.primary),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
      actions: [
        TextButton(
          onPressed: onPrimaryAction,
          child: Text(primaryActionText),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}