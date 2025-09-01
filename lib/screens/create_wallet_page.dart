import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/providers.dart';

enum WalletType { single, multisig }

class CreateWalletPage extends ConsumerStatefulWidget {
  const CreateWalletPage({super.key});

  @override
  ConsumerState<CreateWalletPage> createState() => _CreateWalletPageState();
}

class _CreateWalletPageState extends ConsumerState<CreateWalletPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  WalletType _type = WalletType.single;

  // Multisig state
  final List<TextEditingController> _cosignerCtrls = [TextEditingController()];
  final _mCtrl = TextEditingController(text: '2'); // default 2-of-N
  bool _busy = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    for (final c in _cosignerCtrls) c.dispose();
    _mCtrl.dispose();
    super.dispose();
  }

  void _addCosigner() {
    setState(() => _cosignerCtrls.add(TextEditingController()));
  }

  void _removeCosigner(int i) {
    if (_cosignerCtrls.length == 1) return;
    setState(() {
      _cosignerCtrls.removeAt(i).dispose();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final api = ref.read(apiProvider);
    final name = _nameCtrl.text.trim();

    setState(() => _busy = true);
    try {
      if (_type == WalletType.single) {
        final res = await api.createWallet(name: name);
        if (!mounted) return;

        if (res['exists'] == true) {
          await _showSuccessDialog(
            context,
            title: 'Wallet Already Exists',
            message: '“$name” is already in your list.',
            primaryActionText: 'Open Wallet',
            onPrimaryAction: () => context.go('/wallet/$name'),
          );
        } else {
          await _showSuccessDialog(
            context,
            title: 'Wallet Created Successfully',
            message: '“$name” is ready to use.',
            highlightLabel: 'Mnemonic',
            highlightValue: res['mnemonic']?.toString(),
            primaryActionText: 'Open Wallet',
            onPrimaryAction: () => context.go('/wallet/$name'),
          );
        }
        return;
      }

      // Multisig path
      final cosigners = _cosignerCtrls
          .map((c) => c.text.trim())
          .where((s) => s.isNotEmpty)
          .toList(growable: false);

      final m = int.tryParse(_mCtrl.text.trim()) ?? 0;

// Validate: N >= m and m >= 1
      if (m < 2) {
        throw 'Required signatures must be at least 2';
      }
      print(cosigners.length < m);
      if (!(cosigners.length >= m)) {
        throw 'Signers (${cosigners.length}) must be ≥ required signatures ($m)';
      }

// Call backend
      final res = await api.createMultisigWallet(
        name: name,
        mRequired: m,
        cosignerXpubs: cosigners,
      );

      if (!mounted) return;

      await _showSuccessDialog(
        context,
        title: 'Wallet Created Successfully',
        message: '“$name” is ready to use.',
        highlightLabel: 'Mnemonic',
        highlightValue: res['mnemonic']?.toString(),
        primaryActionText: 'Open Wallet',
        onPrimaryAction: () => context.go('/ms/$name'),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Create failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Row(
        children: [
          const Icon(Icons.account_balance_wallet_outlined, size: 22, color: Colors.white),
          const SizedBox(width: 8),
          const Text('Create Wallet'),
        ],
      )),
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Card(
                elevation: 3,
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Theme(
                  // local compact theme for this form only
                  data: Theme.of(context).copyWith(
                    inputDecorationTheme: const InputDecorationTheme(
                      isDense: true,
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      labelStyle: TextStyle(fontSize: 13),
                      helperStyle: TextStyle(fontSize: 11),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Header (compact)
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: scheme.primary.withOpacity(0.10),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(Icons.create_new_folder_outlined, color: scheme.primary, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Text('Create Wallet',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Divider(height: 16),

                          // constrain the form width so controls don't look oversized
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 560),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Name
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    child: TextFormField(
                                      controller: _nameCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Wallet name',
                                        hintText: 'e.g. team-safe-01',
                                        prefixIcon: Icon(Icons.badge_outlined, size: 18),
                                      ),
                                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
                                    ),
                                  ),

                                  // Single / Multisig
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    child: SegmentedButton<WalletType>(
                                      segments: const [
                                        ButtonSegment(
                                          value: WalletType.single,
                                          label: Text('Single-sig'),
                                          icon: Icon(Icons.person, size: 16),
                                        ),
                                        ButtonSegment(
                                          value: WalletType.multisig,
                                          label: Text('Multi-sig'),
                                          icon: Icon(Icons.group, size: 16),
                                        ),
                                      ],
                                      selected: <WalletType>{_type},
                                      onSelectionChanged: (s) => setState(() => _type = s.first),
                                      style: ButtonStyle(
                                        padding: const MaterialStatePropertyAll(EdgeInsets.symmetric(horizontal: 8)),
                                        visualDensity: VisualDensity.compact,
                                        textStyle: MaterialStatePropertyAll(
                                          Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 13),
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Multisig section (compact)
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 180),
                                    child: _type == WalletType.multisig
                                        ? Column(
                                      key: const ValueKey('ms'),
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        const SizedBox(height: 8),
                                        Text('Cosigner PUBs',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelLarge
                                                ?.copyWith(fontWeight: FontWeight.w700)),
                                        const SizedBox(height: 6),

                                        // cosigner rows
                                        ...List.generate(_cosignerCtrls.length, (i) {
                                          return Padding(
                                            padding: const EdgeInsets.only(bottom: 8),
                                            child: Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  child: TextFormField(
                                                    controller: _cosignerCtrls[i],
                                                    decoration: InputDecoration(
                                                      labelText: 'Cosigner ${i + 1} PUB',
                                                      prefixIcon: const Icon(Icons.vpn_key_outlined, size: 18),
                                                    ),
                                                    validator: (v) {
                                                      if (_type == WalletType.multisig &&
                                                          (v == null || v.trim().isEmpty)) {
                                                        return 'Required';
                                                      }
                                                      return null;
                                                    },
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                IconButton.filledTonal(
                                                  visualDensity: VisualDensity.compact,
                                                  onPressed: _cosignerCtrls.length > 1
                                                      ? () => _removeCosigner(i)
                                                      : null,
                                                  icon: const Icon(Icons.remove_rounded, size: 18),
                                                  tooltip: 'Remove',
                                                ),
                                              ],
                                            ),
                                          );
                                        }),

                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: TextButton.icon(
                                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                            onPressed: _addCosigner,
                                            icon: const Icon(Icons.add_rounded, size: 18),
                                            label: const Text('Add cosigner'),
                                          ),
                                        ),

                                        // required signatures
                                        Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 6),
                                          child: TextFormField(
                                            controller: _mCtrl,
                                            keyboardType: const TextInputType.numberWithOptions(),
                                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                            decoration: const InputDecoration(
                                              labelText: 'Required signatures (m)',
                                              hintText: 'e.g. 2',
                                              prefixIcon: Icon(Icons.lock_outline, size: 18),
                                            ),
                                            validator: (v) {
                                              final m = int.tryParse((v ?? '').trim());
                                              if (m == null || m < 2) return 'Enter a number ≥ 2';
                                              final n = _cosignerCtrls.length+1;
                                              if (m > n) return 'Signers ($n) must be ≥ m ($m)';
                                              return null;
                                            },
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Add all cosigner PUBs and set m ≤ number of signers.',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(color: scheme.onSurfaceVariant),
                                        ),
                                      ],
                                    )
                                        : const SizedBox.shrink(),
                                  ),

                                  const SizedBox(height: 14),

                                  // Submit (compact height)
                                  SizedBox(
                                    height: 44,
                                    child: FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
                                        foregroundColor: Theme.of(context).colorScheme.onPrimary,
                                      ),
                                      icon: _busy
                                          ? const SizedBox(
                                          width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                          : const Icon(Icons.check_rounded, size: 18),
                                      label: Text(
                                        _busy
                                            ? 'Creating…'
                                            : (_type == WalletType.single
                                            ? 'Create single-sig'
                                            : 'Create multi-sig'),
                                      ),
                                      onPressed: _busy ? null : _submit,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
  Future<void> _showSuccessDialog(
      BuildContext context, {
        required String title,
        String? message,
        String? primaryActionText,
        VoidCallback? onPrimaryAction,

        // NEW: optional highlighted block (e.g., mnemonic) + copy action
        String? highlightLabel,   // e.g., "Mnemonic"
        String? highlightValue,   // the actual text to show & copy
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
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],

            // NEW: nicely styled, selectable, bold+italic highlight block
            if (highlightValue != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceVariant.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: SelectableText.rich(
                  TextSpan(
                    children: [
                      if (highlightLabel != null)
                        TextSpan(
                          text: '$highlightLabel\n',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      TextSpan(
                        text: highlightValue,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,   // bold
                          fontStyle: FontStyle.italic,   // italic
                          fontFamily: 'monospace',       // easier to read/verify
                        ),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ],
        ),
        actionsAlignment: MainAxisAlignment.end,
        actions: [
          // NEW: Copy button appears only when we have highlightValue
          if (highlightValue != null)
            TextButton.icon(
              icon: const Icon(Icons.copy_all_rounded),
              label: const Text('Copy'),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: highlightValue));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Mnemonic copied')),
                );
              },
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          if (onPrimaryAction != null && primaryActionText != null)
            FilledButton.icon(
              icon: const Icon(Icons.open_in_new_rounded),
              label: Text(primaryActionText),
              onPressed: () {
                Navigator.of(context).pop();
                onPrimaryAction();
              },
            ),
        ],
      ),
    );
  }
}