import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/crop_model.dart';
import '../providers/language_provider.dart';
import '../services/crop_share_service.dart';
import '../utils/crop_share_text.dart';

class CropShareButton extends StatefulWidget {
  const CropShareButton({super.key, required this.crop, this.service});
  final CropModel crop;
  final CropShareService? service;

  @override
  State<CropShareButton> createState() => _CropShareButtonState();
}

class _CropShareButtonState extends State<CropShareButton> {
  bool _sharing = false;

  Future<void> _share() async {
    if (_sharing || !canShareCrop(widget.crop)) return;
    final crop = widget.crop;
    final lang = context.read<LanguageProvider>();
    final text = buildCropShareText(crop, lang);
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    setState(() => _sharing = true);
    try {
      final opened = await (widget.service ?? CropShareService()).share(
        crop: crop,
        text: text,
        origin: origin,
        isCurrent: () =>
            mounted && widget.crop.id == crop.id && canShareCrop(widget.crop),
      );
      if (!opened && mounted && canShareCrop(widget.crop)) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(lang.t('cropShareFailed'))));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(lang.t('cropShareFailed'))));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!canShareCrop(widget.crop)) return const SizedBox.shrink();
    final lang = context.watch<LanguageProvider>();
    return IconButton(
      tooltip: lang.t(_sharing ? 'cropSharePreparing' : 'cropShare'),
      onPressed: _sharing ? null : _share,
      icon: _sharing
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: IconTheme.of(context).color,
              ),
            )
          : const Icon(Icons.share_outlined),
    );
  }
}
