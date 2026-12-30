import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../models/crop_model.dart';
import '../../models/crop_photo.dart';
import '../../providers/language_provider.dart';
import '../../services/api_service.dart';
import '../../services/crop_service.dart';
import '../../utils/crop_photo_error.dart';
import 'crop_photo_strip.dart';

/// Photos save separately. Unsaved field controllers remain owned by the screen.
class CropPhotoEditor extends StatefulWidget {
  const CropPhotoEditor({
    super.key,
    required this.crop,
    required this.onChanged,
    required this.onBlockedChanged,
    this.disabled = false,
    this.imagePicker,
  });
  final CropModel crop;
  final ValueChanged<CropModel> onChanged;
  final ValueChanged<bool> onBlockedChanged;
  final bool disabled;
  final ImagePicker? imagePicker;

  @override
  State<CropPhotoEditor> createState() => _CropPhotoEditorState();
}

class _CropPhotoEditorState extends State<CropPhotoEditor> {
  bool _busy = false;
  bool _reloadRequired = false;
  Object? _error;
  List<CropPhotoUpload> _pending = [];

  void _changed() {
    if (!mounted) return;
    setState(() {});
    widget.onBlockedChanged(_busy || _reloadRequired || _pending.isNotEmpty);
  }

  Future<void> _pick() async {
    if (_busy || widget.disabled || _reloadRequired) return;
    _busy = true;
    _error = null;
    _changed();
    try {
      final files = await (widget.imagePicker ?? ImagePicker()).pickMultiImage(
        imageQuality: 80,
        maxWidth: 1920,
      );
      if (files.isEmpty || !mounted) return;
      _pending = await CropService.preparePhotos(
        files,
        existingCount: widget.crop.displayImages.length,
      );
    } catch (error) {
      _error = error;
    } finally {
      _busy = false;
      _changed();
    }
    if (mounted && _pending.isNotEmpty) await _upload();
  }

  Future<void> _upload() async {
    if (_busy || widget.disabled || _reloadRequired || _pending.isEmpty) return;
    _busy = true;
    _error = null;
    _changed();
    try {
      final updated = await CropService.addPhotos(widget.crop, _pending);
      if (!mounted) return;
      widget.onChanged(updated);
      _pending = [];
      _success('cropPhotosSaved');
    } catch (error) {
      _error = error;
      // A lost acknowledgement or server failure can follow a committed write.
      // Never automatically replay a batch whose result is unknown.
      _reloadRequired = error is! ApiException || error.statusCode >= 500;
    } finally {
      _busy = false;
      _changed();
    }
  }

  Future<void> _delete(CropPhoto photo) async {
    if (_busy ||
        widget.disabled ||
        _reloadRequired ||
        photo.isCover ||
        photo.id == null) {
      return;
    }
    _busy = true; // Includes the confirmation dialog: prevents duplicate taps.
    _changed();
    final lang = context.read<LanguageProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(lang.t('cropPhotosConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(lang.t('cropPhotosCancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(lang.t('cropPhotosDelete')),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      _busy = false;
      _changed();
      return;
    }
    _error = null;
    try {
      await CropService.deletePhoto(widget.crop.id, photo.id!);
      _reloadRequired = true;
      final updated = await CropService.fetchCrop(widget.crop.id);
      if (!mounted) return;
      widget.onChanged(updated);
      _reloadRequired = false;
      _success('cropPhotosSaved');
    } catch (error) {
      _error = error;
      _reloadRequired =
          _reloadRequired ||
          error is! ApiException ||
          error.statusCode >= 500 ||
          error.statusCode == 404;
    } finally {
      _busy = false;
      _changed();
    }
  }

  Future<void> _reload() async {
    if (_busy || widget.disabled) return;
    _busy = true;
    _changed();
    try {
      final updated = await CropService.fetchCrop(widget.crop.id);
      if (!mounted) return;
      widget.onChanged(updated);
      _pending = [];
      _reloadRequired = false;
      _error = null;
      _success('cropPhotosReloaded');
    } catch (error) {
      _error = error;
    } finally {
      _busy = false;
      _changed();
    }
  }

  void _success(String key) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.read<LanguageProvider>().t(key))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();
    final blocked = _busy || widget.disabled;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            lang.t('cropPhotos'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(lang.t('cropPhotosHelp')),
          const SizedBox(height: 8),
          CropPhotoStrip(
            photos: widget.crop.displayImages,
            selected: _pending.map((photo) => photo.bytes).toList(),
            onRemovePhoto: blocked || _reloadRequired || _pending.isNotEmpty
                ? null
                : _delete,
          ),
          if (_busy) ...[
            const LinearProgressIndicator(),
            Text(lang.t('cropPhotosWorking')),
          ],
          if (_error != null)
            Text(
              _reloadRequired
                  ? lang.t('cropPhotosUncertain')
                  : cropPhotoError(_error!, lang),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (_reloadRequired)
            TextButton(
              onPressed: blocked ? null : _reload,
              child: Text(lang.t('cropPhotosReload')),
            )
          else if (_pending.isNotEmpty) ...[
            Text(lang.t('cropPhotosPending')),
            Wrap(
              children: [
                TextButton(
                  onPressed: blocked ? null : _upload,
                  child: Text(lang.t('retry')),
                ),
                TextButton(
                  onPressed: blocked
                      ? null
                      : () {
                          _pending = [];
                          _error = null;
                          _changed();
                        },
                  child: Text(lang.t('cropPhotosDiscard')),
                ),
              ],
            ),
          ] else
            TextButton.icon(
              onPressed: blocked || widget.crop.displayImages.length >= 5
                  ? null
                  : _pick,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(lang.t('cropPhotosAdd')),
            ),
        ],
      ),
    );
  }
}
