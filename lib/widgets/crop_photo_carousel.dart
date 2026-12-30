import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/crop_photo.dart';
import '../providers/language_provider.dart';

class CropPhotoCarousel extends StatefulWidget {
  const CropPhotoCarousel({super.key, required this.photos, this.height = 280});
  final List<CropPhoto> photos;
  final double height;

  @override
  State<CropPhotoCarousel> createState() => _CropPhotoCarouselState();
}

class _CropPhotoCarouselState extends State<CropPhotoCarousel> {
  int _page = 0;

  @override
  void didUpdateWidget(covariant CropPhotoCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photos.map((photo) => photo.url).join('|') !=
        widget.photos.map((photo) => photo.url).join('|')) {
      _page = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();
    final identity = widget.photos.map((photo) => photo.url).join('|');
    final page = _page.clamp(
      0,
      widget.photos.isEmpty ? 0 : widget.photos.length - 1,
    );
    Widget placeholder() => Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(
        child: Icon(Icons.image_not_supported_outlined, size: 60),
      ),
    );
    return SizedBox(
      height: widget.height,
      child: widget.photos.isEmpty
          ? placeholder()
          : Stack(
              children: [
                PageView.builder(
                  key: ValueKey(identity),
                  itemCount: widget.photos.length,
                  onPageChanged: (index) => setState(() => _page = index),
                  itemBuilder: (_, index) => Semantics(
                    label: lang
                        .t('cropPhotosPage')
                        .replaceAll('{current}', '${index + 1}')
                        .replaceAll('{total}', '${widget.photos.length}'),
                    child: Image.network(
                      widget.photos[index].url,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      errorBuilder: (_, _, _) => placeholder(),
                    ),
                  ),
                ),
                if (widget.photos.length > 1)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 12,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (
                          var index = 0;
                          index < widget.photos.length;
                          index++
                        )
                          Container(
                            key: ValueKey('photo-dot-$index'),
                            width: page == index ? 12 : 8,
                            height: 8,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: page == index
                                  ? const Color(0xff075739)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.black26),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
