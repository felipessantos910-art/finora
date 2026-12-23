import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/money.dart';
import '../../domain/wallet.dart';
import '../../data/wallet_repository.dart';
import '../../shared/providers.dart';

class WalletDraft {
  final String name, currency, icon;
  final int color;
  final String? image;
  final Money initial;
  final int? id;
  WalletDraft({
    this.id,
    this.name = 'Carteira principal',
    this.currency = 'BRL',
    this.icon = 'wallet',
    this.color = 0,
    this.image,
    Object initial = 0,
  }) : initial = Money(initial);
  factory WalletDraft.from(WalletInfo w) => WalletDraft(
    id: w.id,
    name: w.name,
    currency: w.currency,
    icon: w.icon,
    color: w.color,
    image: w.imageData,
    initial: w.initial,
  );
}

IconData walletIconData(String icon) => switch (icon) {
  'bank' => Icons.account_balance_outlined,
  'card' => Icons.credit_card_outlined,
  'cash' => Icons.payments_outlined,
  'briefcase' => Icons.work_outline_rounded,
  'home' => Icons.home_outlined,
  'bitcoin' => Icons.currency_bitcoin_rounded,
  _ => Icons.account_balance_wallet_outlined,
};

class WalletIcon extends StatelessWidget {
  final String icon;
  final int color;
  final String? image;
  final double size;
  const WalletIcon({
    super.key,
    required this.icon,
    this.color = 0,
    this.image,
    this.size = 42,
  });
  @override
  Widget build(BuildContext context) {
    final tint = CategoryIcon.colorFor(color);
    return Artwork(
      data: image,
      size: size,
      circle: false,
      fallback: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: tint.withValues(alpha: .15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(walletIconData(icon), color: tint, size: size * .53),
      ),
    );
  }
}

Future<WalletDraft?> editWallet(BuildContext context, {WalletDraft? initial}) =>
    showModalBottomSheet<WalletDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _WalletEditor(initial: initial ?? WalletDraft(name: '')),
    );

class _WalletEditor extends StatefulWidget {
  final WalletDraft initial;
  const _WalletEditor({required this.initial});
  @override
  State<_WalletEditor> createState() => _WalletEditorState();
}

class _WalletEditorState extends State<_WalletEditor> {
  late final name = TextEditingController(text: widget.initial.name);
  late final balance = TextEditingController(
    text: widget.initial.initial.isZero
        ? ''
        : MoneyFormat.input(
            widget.initial.initial,
            currency: widget.initial.currency,
          ),
  );
  late String currency = widget.initial.currency, icon = widget.initial.icon;
  late int color = widget.initial.color;
  late String? image = widget.initial.image;
  String? error;
  @override
  void dispose() {
    name.dispose();
    balance.dispose();
    super.dispose();
  }

  void save() {
    final amount = balance.text.trim().isEmpty
        ? Money.zero
        : MoneyFormat.parse(
            balance.text,
            currency: currency,
            allowNegative: true,
          );
    if (name.text.trim().isEmpty || amount == null) {
      setState(() => error = 'Informe o nome e um saldo válido.');
      return;
    }
    Navigator.pop(
      context,
      WalletDraft(
        id: widget.initial.id,
        name: name.text.trim(),
        currency: currency,
        icon: icon,
        color: color,
        image: image,
        initial: amount,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          widget.initial.id == null ? 'Nova carteira' : 'Editar carteira',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: name,
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'Nome da carteira'),
        ),
        const SizedBox(height: 12),
        Text('Moeda', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final asset in Currencies.all)
              ChoiceChip(
                label: Text('${asset.symbol} · ${asset.code}'),
                tooltip: asset.name,
                selected: currency == asset.code,
                onSelected: (_) => setState(() {
                  currency = asset.code;
                  balance.clear();
                }),
              ),
          ],
        ),
        Text(
          Currencies.get(currency).name,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        Text('Ícone', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final key in walletIcons)
              IconButton.filledTonal(
                onPressed: () => setState(() {
                  icon = key;
                  image = null;
                }),
                tooltip: key,
                isSelected: key == icon && image == null,
                icon: Icon(walletIconData(key)),
              ),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            for (var i = 0; i < 6; i++)
              IconButton(
                onPressed: () => setState(() => color = i),
                icon: Icon(
                  i == color ? Icons.check_circle : Icons.circle,
                  color: CategoryIcon.colorFor(i),
                ),
              ),
          ],
        ),
        ArtworkPicker(
          value: image,
          label: 'Imagem personalizada',
          fallback: Icon(walletIconData(icon)),
          onChanged: (v) => setState(() => image = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: balance,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9,.-]')),
          ],
          decoration: InputDecoration(
            labelText: 'Saldo inicial (opcional)',
            prefixText: '${Currencies.get(currency).symbol} ',
            errorText: error,
          ),
        ),
        const SizedBox(height: 16),
        PrimaryButton(label: 'Salvar carteira', onPressed: save),
      ],
    ),
  );
}

class WalletSelector extends ConsumerWidget {
  final bool compact;
  const WalletSelector({super.key, this.compact = false});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(selectedWalletProvider).value;
    final wallets = ref.watch(walletsProvider).value;
    if (wallet == null) return const SizedBox.shrink();
    final row = InkWell(
      onTap: wallets == null
          ? null
          : () => showWalletPicker(context, ref, wallets),
      child: Row(
        children: [
          WalletIcon(
            icon: wallet.icon,
            color: wallet.color,
            image: wallet.imageData,
            size: compact ? 36 : 42,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!compact)
                  Text(
                    'Carteira selecionada',
                    style: TextStyle(fontSize: 11, color: context.mutedColor),
                  ),
                Text(
                  '${wallet.name} · ${wallet.currency}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const Icon(Icons.expand_more_rounded),
        ],
      ),
    );
    return compact
        ? row
        : FinancialCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: row,
          );
  }
}

Future<void> showWalletPicker(
  BuildContext context,
  WidgetRef ref,
  List<WalletInfo> wallets,
) async {
  final selected = ref.read(activeWalletIdProvider);
  final choice = await showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    builder: (sheet) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Selecionar carteira',
          style: Theme.of(sheet).textTheme.titleLarge,
        ),
        for (final w in wallets)
          ListTile(
            leading: WalletIcon(
              icon: w.icon,
              color: w.color,
              image: w.imageData,
            ),
            title: Text(w.name),
            subtitle: Text(w.currency),
            trailing: selected == w.id
                ? Icon(Icons.check, color: context.greenColor)
                : null,
            onTap: () => Navigator.pop(sheet, w.id),
          ),
        TextButton.icon(
          onPressed: () => Navigator.pop(sheet, -1),
          icon: const Icon(Icons.settings_outlined),
          label: const Text('Gerenciar carteiras'),
        ),
      ],
    ),
  );
  if (!context.mounted || choice == null) return;
  if (choice == -1) {
    context.push('/wallets');
    return;
  }
  await ref.read(walletRepositoryProvider).select(choice);
}

class WalletsScreen extends ConsumerWidget {
  const WalletsScreen({super.key});
  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, [
    WalletInfo? wallet,
  ]) async {
    final draft = await editWallet(
      context,
      initial: wallet == null ? null : WalletDraft.from(wallet),
    );
    if (draft == null || !context.mounted) return;
    try {
      await ref
          .read(walletRepositoryProvider)
          .save(
            id: draft.id,
            name: draft.name,
            currency: draft.currency,
            icon: draft.icon,
            color: draft.color,
            imageData: draft.image,
            initial: draft.initial,
          );
      if (context.mounted) showMessage(context, 'Carteira salva.');
    } catch (e) {
      if (context.mounted) {
        showMessage(
          context,
          e is StateError
              ? e.message.toString()
              : 'Não foi possível salvar a carteira.',
        );
      }
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    WalletInfo w,
  ) async {
    if (!await confirmationDialog(
          context,
          title: 'Excluir carteira?',
          message:
              'A carteira ${w.name} só pode ser excluída se não tiver saldo ou registros.',
          confirmLabel: 'Excluir',
          destructive: true,
        ) ||
        !context.mounted) {
      return;
    }
    try {
      await ref.read(walletRepositoryProvider).delete(w.id);
      if (context.mounted) showMessage(context, 'Carteira excluída.');
    } catch (e) {
      if (context.mounted) {
        showMessage(
          context,
          e is StateError ? e.message.toString() : 'Não foi possível excluir.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallets = ref.watch(walletsProvider);
    final balances = ref.watch(walletBalancesProvider).value ?? [];
    final selected = ref.watch(activeWalletIdProvider);
    final hidden = ref.watch(preferencesProvider).value?.hideAmounts ?? false;
    final totals = WalletRepository.consolidate(balances);
    return Scaffold(
      appBar: AppBar(title: const Text('Carteiras')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Nova carteira'),
      ),
      body: wallets.when(
        loading: () => const LoadingIndicator(),
        error: (_, _) => const Center(
          child: Text('Não foi possível carregar as carteiras.'),
        ),
        data: (items) => ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 96),
          children: [
            FinancialCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Patrimônio por moeda',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  for (final t in totals)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        '${t.currency}  ·  ${MoneyFormat.format(t.balance, t.currency, hidden: hidden)}',
                      ),
                    ),
                  Text(
                    'Moedas diferentes são apresentadas separadamente.',
                    style: TextStyle(color: context.mutedColor, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            for (final w in items) ...[
              FinancialCard(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    ListTile(
                      leading: WalletIcon(
                        icon: w.icon,
                        color: w.color,
                        image: w.imageData,
                      ),
                      title: Text(w.name),
                      subtitle: Text(
                        '${w.currency} · ${MoneyFormat.format(balances.where((b) => b.wallet.id == w.id).firstOrNull?.balance ?? Money.zero, w.currency, hidden: hidden)}',
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) async {
                          if (action == 'select') {
                            await ref
                                .read(walletRepositoryProvider)
                                .select(w.id);
                          }
                          if (action == 'default') {
                            await ref
                                .read(walletRepositoryProvider)
                                .setDefault(w.id);
                          }
                          if (action == 'edit' && context.mounted) {
                            await _edit(context, ref, w);
                          }
                          if (action == 'delete' && context.mounted) {
                            await _delete(context, ref, w);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'select',
                            child: Text('Selecionar'),
                          ),
                          PopupMenuItem(
                            value: 'default',
                            child: Text('Definir como padrão'),
                          ),
                          PopupMenuItem(value: 'edit', child: Text('Editar')),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Excluir'),
                          ),
                        ],
                      ),
                    ),
                    if (selected == w.id)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Selecionada',
                          style: TextStyle(
                            color: context.greenColor,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
