import 'package:material_ui/material_ui.dart' hide LoadingIndicator;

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
  late final name = TextEditingController(text: widget.initial.displayName);
  late String? image = widget.initial.profileImage;
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() => busy = true);
    try {
      await widget.onSave(
        widget.initial.copyWith(
          displayName: name.text.trim(),
          profileImage: image,
          clearProfileImage: image == null,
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
      const SizedBox(height: 20),
      PrimaryButton(label: widget.buttonLabel, onPressed: save, busy: busy),
    ],
  );
}
