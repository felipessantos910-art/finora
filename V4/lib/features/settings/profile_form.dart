import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter/services.dart';

import '../../core/formatters/money.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../core/widgets/artwork.dart';
import '../../domain/finance.dart';

class ProfileForm extends StatefulWidget {
  final Preferences initial;
  final Future<void> Function(Preferences) onSave;
  final String buttonLabel;
  const ProfileForm({
    super.key,
    required this.initial,
    required this.onSave,
    required this.buttonLabel,
  });
  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  late final TextEditingController name = TextEditingController(
    text: widget.initial.displayName,
  );
  late final TextEditingController balance = TextEditingController(
    text: widget.initial.initialBalance == 0
        ? ''
        : MoneyFormat.input(widget.initial.initialBalance),
  );
  late String currency = widget.initial.currency;
  late String? image = widget.initial.profileImage;
  String? error;
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    balance.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final value = balance.text.trim().isEmpty
        ? 0
        : MoneyFormat.parse(balance.text, allowNegative: true);
    if (value == null) {
      setState(() => error = 'Informe um saldo válido.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.onSave(
        widget.initial.copyWith(
          displayName: name.text.trim(),
          profileImage: image,
          clearProfileImage: image == null,
          currency: currency,
          initialBalance: value,
          onboardingComplete: true,
        ),
      );
    } catch (_) {
      if (mounted) showMessage(context, 'Não foi possível salvar o perfil.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    children: [
      ArtworkPicker(
        value: image,
        label: 'Foto de perfil',
        fallback: const Icon(Icons.person_outline_rounded),
        onChanged: (v) => setState(() => image = v),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: name,
        maxLength: 60,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: 'Nome de exibição (opcional)',
        ),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: currency,
        decoration: const InputDecoration(labelText: 'Moeda'),
        items: [
          for (final code in MoneyFormat.currencies)
            DropdownMenuItem(
              value: code,
              child: Text('$code · ${MoneyFormat.symbols[code]}'),
            ),
        ],
        onChanged: (value) {
          if (value != null) setState(() => currency = value);
        },
      ),
      const SizedBox(height: 16),
      TextField(
        controller: balance,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9,.-]')),
          LengthLimitingTextInputFormatter(20),
        ],
        decoration: InputDecoration(
          labelText: 'Saldo inicial (opcional)',
          hintText: '0,00',
          prefixText: '${MoneyFormat.symbols[currency]} ',
          errorText: error,
        ),
      ),
      const SizedBox(height: 10),
      Text(
        'O saldo inicial compõe o saldo acumulado. Alterar a moeda muda a exibição dos valores, sem conversão.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 26),
      PrimaryButton(label: widget.buttonLabel, onPressed: save, busy: busy),
    ],
  );
}
