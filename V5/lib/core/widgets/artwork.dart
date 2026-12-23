import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart' hide LoadingIndicator;

import '../theme/finora_theme.dart';

class ArtworkService {
  static const maxBytes = 8 * 1024 * 1024;

  static Future<String> prepare(Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('Escolha uma imagem de até 8 MB.');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? image;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final ratio =
          256 /
          (descriptor.width > descriptor.height
              ? descriptor.width
              : descriptor.height);
      codec = await descriptor.instantiateCodec(
        targetWidth: ratio < 1
            ? (descriptor.width * ratio).round().clamp(1, 256)
            : null,
        targetHeight: ratio < 1
            ? (descriptor.height * ratio).round().clamp(1, 256)
            : null,
      );
      image = (await codec.getNextFrame()).image;
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw const FormatException('Imagem indisponível.');
      return base64Encode(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } catch (_) {
      throw const FormatException('Não foi possível abrir esta imagem.');
    } finally {
      image?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer.dispose();
    }
  }

  static Future<Uint8List> fromUrl(String input) async {
    final uri = Uri.tryParse(input.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      throw const FormatException(
        'Informe um link HTTPS direto para a imagem.',
      );
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 20));
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode != 200 || response.contentLength > maxBytes) {
        throw const FormatException('Não foi possível baixar a imagem.');
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 20))) {
        if (bytes.length + chunk.length > maxBytes) {
          throw const FormatException('A imagem excede 8 MB.');
        }
        bytes.add(chunk);
      }
      return bytes.takeBytes();
    } finally {
      client.close(force: true);
    }
  }
}

class Artwork extends StatefulWidget {
  final String? data;
  final Widget fallback;
  final double size;
  final bool circle;
  const Artwork({
    super.key,
    required this.data,
    required this.fallback,
    this.size = 40,
    this.circle = true,
  });
  @override
  State<Artwork> createState() => _ArtworkState();
}

class _ArtworkState extends State<Artwork> {
  String? last;
  Uint8List? bytes;
  @override
  Widget build(BuildContext context) {
    if (last != widget.data) {
      last = widget.data;
      try {
        bytes = last == null ? null : base64Decode(last!);
      } catch (_) {
        bytes = null;
      }
    }
    if (bytes == null) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: Center(child: widget.fallback),
      );
    }
    final image = Image.memory(
      bytes!,
      width: widget.size,
      height: widget.size,
      fit: BoxFit.cover,
      cacheWidth: 256,
      errorBuilder: (_, _, _) => widget.fallback,
    );
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          widget.circle ? widget.size / 2 : 10,
        ),
        child: image,
      ),
    );
  }
}

class ArtworkPicker extends StatefulWidget {
  final String? value;
  final ValueChanged<String?> onChanged;
  final Widget fallback;
  final String label;
  final bool compact;
  const ArtworkPicker({
    super.key,
    required this.value,
    required this.onChanged,
    required this.fallback,
    this.label = 'Imagem',
    this.compact = false,
  });
  @override
  State<ArtworkPicker> createState() => _ArtworkPickerState();
}

class _ArtworkPickerState extends State<ArtworkPicker> {
  bool busy = false;

  Future<void> choose(String source) async {
    String? url;
    if (source == 'url') {
      final controller = TextEditingController();
      url = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Link da imagem'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              hintText: 'https://…',
              helperText: 'Use o link direto do arquivo da imagem.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Abrir'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (url == null || !mounted) return;
    }
    setState(() => busy = true);
    try {
      Uint8List? bytes;
      if (source == 'gallery') {
        final image = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 1024,
          maxHeight: 1024,
        );
        if (image != null) bytes = await image.readAsBytes();
      } else if (source == 'file') {
        final file = await FilePicker.pickFile(type: FileType.image);
        if (file != null) bytes = await file.readAsBytes();
      } else if (url != null) {
        bytes = await ArtworkService.fromUrl(url);
      }
      if (bytes != null) {
        final image = await ArtworkService.prepare(bytes);
        if (mounted) widget.onChanged(image);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is FormatException
                  ? e.message
                  : 'Não foi possível carregar a imagem.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> menu() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Galeria'),
            onTap: () => Navigator.pop(context, 'gallery'),
          ),
          ListTile(
            leading: const Icon(Icons.folder_open_outlined),
            title: const Text('Escolher arquivo'),
            onTap: () => Navigator.pop(context, 'file'),
          ),
          ListTile(
            leading: const Icon(Icons.link),
            title: const Text('Link de imagem'),
            subtitle: const Text('Imagem direta de um site'),
            onTap: () => Navigator.pop(context, 'url'),
          ),
          if (widget.value != null)
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Remover imagem'),
              onTap: () => Navigator.pop(context, 'remove'),
            ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'remove') {
      widget.onChanged(null);
      return;
    }
    await choose(action);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.compact) {
      return Semantics(
        button: true,
        label: widget.label,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: busy ? null : menu,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Artwork(
                data: widget.value,
                size: 76,
                fallback: CircleAvatar(
                  radius: 38,
                  backgroundColor: context.cardColor,
                  child: IconTheme(
                    data: const IconThemeData(size: 38),
                    child: widget.fallback,
                  ),
                ),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: CircleAvatar(
                  radius: 13,
                  backgroundColor: context.greenColor,
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    size: 15,
                    color: Colors.black,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Artwork(data: widget.value, size: 48, fallback: widget.fallback),
      title: Text(widget.label),
      subtitle: const Text('Galeria, arquivo ou link'),
      trailing: busy
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(Icons.edit_outlined, color: context.greenColor),
      onTap: busy ? null : menu,
    );
  }
}
