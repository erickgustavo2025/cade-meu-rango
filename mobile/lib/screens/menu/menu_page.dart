import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../config/app_config.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand.dart';

class MenuPage extends StatefulWidget {
  const MenuPage({super.key, required this.api, required this.canEdit});
  final ApiClient api;
  final bool canEdit;

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  final _note = TextEditingController();
  Map<String, dynamic>? _menu;
  XFile? _selectedImage;
  Uint8List? _selectedBytes;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final response = await widget.api.get('/menus/current');
      if (!mounted) return;
      setState(() {
        _menu = response is Map ? Map<String, dynamic>.from(response) : null;
        _note.text = _menu?['note']?.toString() ?? '';
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _pickImage() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
      maxWidth: 2200,
    );
    if (image == null || !mounted) return;
    final mimeType = _imageMimeType(image);
    if (!const {'image/jpeg', 'image/png', 'image/webp'}.contains(mimeType)) {
      _message('Use uma imagem JPG, PNG ou WEBP.');
      return;
    }
    if (await image.length() > 5 * 1024 * 1024) {
      _message('A imagem precisa ter no máximo 5 MB.');
      return;
    }
    final bytes = await image.readAsBytes();
    if (!mounted) return;
    setState(() {
      _selectedImage = image;
      _selectedBytes = bytes;
    });
  }

  Future<void> _save() async {
    if (_selectedImage == null && _menu?['imageUrl'] == null) {
      _message('Escolha uma imagem para o cardápio.');
      return;
    }
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
      final response = await widget.api.multipartPost(
        '/menus',
        fields: {
          'weekStart': DateFormat('yyyy-MM-dd').format(monday),
          'note': _note.text.trim(),
          'status': 'PUBLICADO',
        },
        fileBytes: _selectedBytes,
        fileName: _selectedImage?.name ?? 'cardapio',
        fileMimeType:
            _selectedImage == null ? null : _imageMimeType(_selectedImage!),
      );
      if (!mounted) return;
      setState(() {
        _menu = Map<String, dynamic>.from(response as Map);
        _selectedImage = null;
        _selectedBytes = null;
      });
      _message('Cardápio publicado para toda a escola.');
    } catch (error) {
      if (mounted) _message(error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (_error != null)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: const Icon(Icons.error_outline),
                title: Text(_error!),
                trailing: IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
              ),
            ),
          const SectionHeading(
            eyebrow: 'Refeitório',
            title: 'Cardápio da semana',
          ),
          const SizedBox(height: 14),
          Card(
            clipBehavior: Clip.antiAlias,
            child: _menu?['imageUrl'] == null
                ? const SizedBox(
                    height: 280,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.restaurant_menu_rounded, size: 58),
                          SizedBox(height: 10),
                          Text('Nenhuma imagem publicada nesta semana.'),
                        ],
                      ),
                    ),
                  )
                : InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: Image.network(
                      AppConfig.absoluteUrl(_menu!['imageUrl'] as String),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox(
                        height: 280,
                        child: Center(child: Icon(Icons.broken_image_outlined, size: 58)),
                      ),
                    ),
                  ),
          ),
          if (_menu?['note'] != null && _menu!['note'].toString().isNotEmpty) ...[
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_menu!['note'].toString()),
              ),
            ),
          ],
          if (widget.canEdit) ...[
            const SizedBox(height: 26),
            const SectionHeading(
              eyebrow: 'Apenas gestão',
              title: 'Publicar ou editar',
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saving ? null : _pickImage,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: Text(
                        _selectedImage == null
                            ? 'Escolher imagem da galeria'
                            : 'Imagem escolhida: ${_selectedImage!.name}',
                      ),
                    ),
                    if (_selectedImage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: RangoColors.raised,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            Image.memory(
                              _selectedBytes!,
                              height: 160,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 5, 4, 5),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: RangoColors.success,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _selectedImage!.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Remover seleção',
                                    onPressed: _saving
                                        ? null
                                        : () => setState(
                                              () => _selectedImage = null,
                                            ),
                                    icon: const Icon(Icons.close_rounded),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: _note,
                      maxLength: 500,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Observação (opcional)',
                        hintText: 'Ex.: cardápio sujeito a alterações',
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.publish_rounded),
                      label: Text(_saving ? 'Publicando...' : 'Publicar para esta semana'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Formatos aceitos: JPG, PNG ou WEBP, até 5 MB.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: RangoColors.muted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _imageMimeType(XFile image) {
  if (image.mimeType != null && image.mimeType!.startsWith('image/')) {
    if (image.mimeType == 'image/jpg' || image.mimeType == 'image/pjpeg') {
      return 'image/jpeg';
    }
    return image.mimeType!;
  }
  final lower = image.name.toLowerCase();
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  return 'application/octet-stream';
}
