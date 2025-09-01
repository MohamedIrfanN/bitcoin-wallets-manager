import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/providers.dart';
import 'package:go_router/go_router.dart';

class WalletsListPage extends ConsumerWidget {
  const WalletsListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallets = ref.watch(walletsProvider);
    final scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primaryContainer.withOpacity(0.35),
            scheme.surfaceVariant.withOpacity(0.25),
            scheme.surface,
          ],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          titleSpacing: 0,
          leadingWidth: 48,
          leading: Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Icon(
              Icons.account_balance_wallet_rounded,
              size: 26,
            ),
          ),
          title: Row(
            children: [
              Text(
                'Wallets',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  fontSize: 18
                ),
              ),
            ],
          ),
          scrolledUnderElevation: 3,
          flexibleSpace: Container(
            // a subtle gradient that harmonizes with the seed scheme
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Theme.of(context).colorScheme.primary.withOpacity(0.08),
                  Theme.of(context).colorScheme.surface.withOpacity(0.0),
                ],
              ),
            ),
          ),
        ),
        // inside WalletsListPage.build → Scaffold.body
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: LayoutBuilder(
                builder: (context, c) {
                  final isNarrow = c.maxWidth < 900;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // TOP: two action cards (Create, Restore)
                      if (!isNarrow)
                        Row(
                          children: [
                            Expanded(child: _ActionCard(
                              icon: Icons.add_circle_outline,
                              title: 'Create Wallet',
                              subtitle: 'Single-sig or Multisig',
                              onTap: () => context.go('/wallet/create'),
                            )),
                            const SizedBox(width: 16),
                            Expanded(child: _ActionCard(
                              icon: Icons.restore_page_outlined,
                              title: 'Restore Wallet',
                              subtitle: 'From mnemonic',
                              onTap: () => context.go('/wallet/restore'),
                            )),
                            const SizedBox(width: 16),
                            Expanded(child: _ActionCard(
                              icon: Icons.edit_document, // or Icons.task_alt_outlined
                              title: 'Sign Transaction',
                              subtitle: 'Import PSBT and sign',
                              onTap: () => context.go('/tx/sign'),
                            )),
                          ],
                        )
                      else
                        Column(
                          children: [
                            _ActionCard(
                              icon: Icons.add_circle_outline,
                              title: 'Create Wallet',
                              subtitle: 'Single-sig or Multisig',
                              onTap: () => context.go('/wallet/create'),
                            ),
                            const SizedBox(height: 16),
                            _ActionCard(
                              icon: Icons.restore_page_outlined,
                              title: 'Restore Wallet',
                              subtitle: 'From mnemonic',
                              onTap: () => context.go('/wallet/restore'),
                            ),
                          ],
                        ),

                      const SizedBox(height: 24),

                      // BOTTOM: wallets list card
                      Expanded(
                        child: Card(
                          elevation: 1,
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                _SectionHeader(
                                  icon: Icons.account_balance_wallet_outlined,
                                  title: 'Your Wallets',
                                  subtitle: 'Tap to open',
                                ),
                                const SizedBox(height: 12),
                                Expanded(child: _WalletsList(wallets: wallets, ref: ref)),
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
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(16),
      color: scheme.surface,
      shadowColor: Colors.black26,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          height: 160, // ← taller card
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                scheme.primaryContainer.withOpacity(0.28),
                scheme.surface,
              ],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Icon puck
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.blueAccent.withValues(alpha: 0.2),
                ),
                child: Icon(icon, size: 30, color: Colors.blueAccent),
              ),
              const SizedBox(height: 12),
              // Title
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}



class _WalletsList extends StatelessWidget {
  final AsyncValue<List<Map<String, dynamic>>> wallets;
  final WidgetRef ref;
  const _WalletsList({required this.wallets, required this.ref});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return wallets.when(
      data: (items) {
        if (items.isEmpty) {
          return _EmptyState(
            title: 'No wallets yet',
            body: 'Create a new wallet or restore using a mnemonic.',
            icon: Icons.sentiment_satisfied_alt_outlined,
          );
        }
        return ListView.separated(
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (ctx, i) {
            final w = items[i];
            final name = (w['id'] ?? w['wallet'] ?? 'unknown').toString();
            final network = (w['network'] ?? 'testnet').toString();

            // accept both shapes just in case
            final isMs = (w['multiSig'] == true);

            return Material(
              borderRadius: BorderRadius.circular(14),
              color: scheme.primaryContainer.withOpacity(0.30),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  final route = isMs ? '/ms/$name' : '/wallet/$name';
                  GoRouter.of(ctx).go(route);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: scheme.primary.withOpacity(0.15),
                        child: Icon(
                          isMs ? Icons.security_rounded : Icons.wallet_rounded,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  'Network: $network',
                                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: scheme.primary.withOpacity(0.10),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: scheme.primary.withOpacity(0.25)),
                                  ),
                                  child: Text(
                                    isMs ? 'Multisig' : 'Single',
                                    style: Theme.of(ctx).textTheme.labelSmall?.copyWith(color: scheme.primary),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final ok = await _confirm(ctx, "Delete wallet '$name'?");
                          if (!ok) return;
                          final api = ref.read(apiProvider);
                          final success = await api.deleteWallet(name);
                          if (success) {
                            ref.invalidate(walletsProvider);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text("Deleted $name")));
                            }
                          } else {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text("Delete failed")));
                            }
                          }
                        },
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }
}

class _CreateCard extends ConsumerWidget {
  final WidgetRef ref;
  const _CreateCard({required this.ref, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final nameCtrl = TextEditingController();

    return Card(
      elevation: 3,

      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionHeader(
              icon: Icons.add_circle_outline,
              title: 'Create Wallet',
              subtitle: 'Generates a new mnemonic (Testnet by default).',
              compact: true,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Wallet name',
                hintText: 'e.g. test001',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.create_new_folder_outlined),
                label: const Text('Create'),
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) {
                    _toast(context, 'Enter a wallet name');
                    return;
                  }
                  final api = ref.read(apiProvider);

                  try {
                    final response = await api.createWallet(name: name);
                    ref.invalidate(walletsProvider);
                    final route = '/wallet/$name';
                    nameCtrl.clear();
                    if (response['exists']){
                      await _showSuccessDialog(
                        context,
                        title: 'Wallet Already Exists',
                        message: "‘$name’",
                        primaryActionText: 'Open wallet',
                        onPrimaryAction: () => GoRouter.of(context).go(route),
                      );
                    }
                    else{
                      await _showSuccessDialog(
                        context,
                        title: 'Wallet created successfully',
                        message: "‘$name’ is ready to use.",
                        highlightLabel: 'Mnemonic',
                        highlightValue: response["mnemonic"]?.toString(),
                        primaryActionText: 'Open wallet',
                        onPrimaryAction: () => GoRouter.of(context).go(route),
                      );
                    }
                  } catch (e) {
                    _toast(context, 'Create failed: $e');
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RestoreCard extends ConsumerWidget {
  final WidgetRef ref;
  const _RestoreCard({required this.ref, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final nameCtrl = TextEditingController();
    final mnemonicCtrl = TextEditingController();

    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionHeader(
              icon: Icons.restore_page_outlined,
              title: 'Restore Wallet',
              subtitle: 'Recreate a wallet from a valid BIP39 mnemonic.',
              compact: true,
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Name
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Wallet name',
                      hintText: 'e.g. restored001',
                      prefixIcon: const Icon(Icons.badge_outlined),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Mnemonic
                Expanded(
                  flex: 7,
                  child: TextField(
                    controller: mnemonicCtrl,
                    minLines: 3,
                    maxLines: 6,
                    decoration: InputDecoration(
                      labelText: 'Mnemonic (12–24 words)',
                      hintText: 'word1 word2 word3 …',
                      prefixIcon: const Icon(Icons.key_outlined),
                      border: const OutlineInputBorder(),
                      helperText: 'Paste words separated by single spaces. Lowercase is fine.',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.restore_outlined),
                    label: const Text('Restore'),
                    onPressed: () async {
                      final name = nameCtrl.text.trim();
                      final m = mnemonicCtrl.text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
                      if (name.isEmpty) { _toast(context, 'Enter a wallet name'); return; }
                      if (!_looksLikeMnemonic(m)) { _toast(context, 'Enter a valid mnemonic (12–24 words)'); return; }
                      final api = ref.read(apiProvider);
                      try {
                        await api.createWallet(name: name, mnemonic: m);
                        ref.invalidate(walletsProvider);
                        nameCtrl.clear();
                        mnemonicCtrl.clear();

                        final route = '/wallet/$name';
                        await _showSuccessDialog(
                          context,
                          title: 'Wallet restored successfully',
                          message: "‘$name’ is now available.",
                          primaryActionText: 'Open wallet',
                          onPrimaryAction: () => GoRouter.of(context).go(route),
                        );
                      } catch (e) {
                        _toast(context, 'Restore failed: $e');
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                TextButton.icon(
                  icon: const Icon(Icons.help_outline),
                  label: const Text('What counts as valid?'),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Valid BIP39 mnemonic'),
                        content: const Text(
                          '• 12, 15, 18, 21, or 24 words from the BIP39 list\n'
                              '• Lowercase words separated by single spaces\n'
                              '• Optional passphrase (“BIP39 passphrase”) is not supported here yet',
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
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool compact;
  const _SectionHeader({
    required this.icon,
    required this.title,
    this.subtitle,
    this.compact = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: scheme.primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: scheme.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  )),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String title;
  final String body;
  final IconData icon;
  const _EmptyState({required this.title, required this.body, required this.icon, super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceVariant.withOpacity(0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: scheme.primary),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(body, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

Future<bool> _confirm(BuildContext ctx, String msg) async {
  final ans = await showDialog<bool>(
    context: ctx,
    builder: (_) => AlertDialog(
      title: const Text('Confirm'),
      content: Text(msg),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes')),
      ],
    ),
  );
  return ans ?? false;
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

void _toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

bool _looksLikeMnemonic(String s) {
  final wc = s.split(' ').where((w) => w.isNotEmpty).length;
  return wc >= 12 && wc <= 24;
}