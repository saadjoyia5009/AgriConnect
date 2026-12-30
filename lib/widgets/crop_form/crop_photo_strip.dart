import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/crop_photo.dart';
import '../../providers/language_provider.dart';

class CropPhotoStrip extends StatelessWidget {
  const CropPhotoStrip({
    super.key,
    this.photos = const [],
    this.selected = const [],
    this.firstSelectedIsCover = false,
    this.onRemovePhoto,
    this.onRemoveSelected,
  });

  final List<CropPhoto> photos;
  final List<Uint8List> selected;
  final bool firstSelectedIsCover;
  final ValueChanged<CropPhoto>? onRemovePhoto;
  final ValueChanged<int>? onRemoveSelected;

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();
    if (photos.isEmpty && selected.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: photos.length + selected.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final remote = index < photos.length ? photos[index] : null;
          final localIndex = index - photos.length;
          final isCover =
              remote?.isCover ?? (firstSelectedIsCover && localIndex == 0);
          final VoidCallback? remove = remote != null
              ? !remote.isCover && remote.id != null && onRemovePhoto != null
                    ? () => onRemovePhoto!(remote)
                    : null
              : onRemoveSelected == null
              ? null
              : () => onRemoveSelected!(localIndex);
          return SizedBox(
            width: 108,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: remote == null
                      ? Image.memory(selected[localIndex], fit: BoxFit.cover)
                      : Image.network(
                          remote.url,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.broken_image_outlined),
                        ),
                ),
                if (isCover)
                  PositionedDirectional(
                    start: 4,
                    bottom: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      color: const Color(0xff075739),
                      child: Text(
                        lang.t('cropPhotosCover'),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                if (remove != null)
                  PositionedDirectional(
                    end: 0,
                    top: 0,
                    child: IconButton.filled(
                      tooltip: lang.t('cropPhotosRemove'),
                      onPressed: remove,
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
