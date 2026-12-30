import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/crop_model.dart';
import '../../providers/language_provider.dart';
import '../../providers/buyer_favorite_provider.dart';
import '../../widgets/buyer/buyer_app_bar.dart';
import '../../widgets/crop_share_button.dart';
import '../../widgets/crop_photo_carousel.dart';
import '../../widgets/buyer/buyer_favorite_feedback.dart';
import 'send_inquiry_screen.dart';
import '../../models/review_model.dart';
import '../reviews/farmer_reviews_screen.dart';
import '../farmers/farmer_public_profile_screen.dart';
import '../../widgets/reviews/review_widgets.dart';

Future<void> openBuyerCropDetail(BuildContext context, CropModel crop) async {
  final language = context.read<LanguageProvider>();
  await Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ReviewLanguageScope(
        language: language,
        child: BuyerCropDetailScreen(crop: crop),
      ),
    ),
  );
}

class BuyerCropDetailScreen extends StatefulWidget {
  final CropModel crop;

  const BuyerCropDetailScreen({super.key, required this.crop});

  @override
  State<BuyerCropDetailScreen> createState() => _BuyerCropDetailScreenState();
}

class _BuyerCropDetailScreenState extends State<BuyerCropDetailScreen> {
  CropModel get crop => widget.crop;
  RatingSummary? _reviewSummary;
  bool _profileOpen = false;

  Future<void> _openProfile() async {
    final id = int.tryParse(crop.farmerId);
    if (_profileOpen || id == null || id <= 0) return;
    setState(() => _profileOpen = true);
    try {
      final summary = await openFarmerPublicProfile(context, id);
      if (mounted && summary != null) setState(() => _reviewSummary = summary);
    } finally {
      if (mounted) setState(() => _profileOpen = false);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BuyerFavoriteProvider>().fetchFavorites();
    });
  }

  static const Color darkGreen = Color(0xff0F5C3A);
  static const Color lightBackground = Color(0xffF8FAF7);
  static const Color darkBackground = Color(0xFF0B1410);
  static const Color darkCard = Color(0xFF15251E);
  static const Color lightGreen = Color(0xff9ff2c1);

  bool _isDark(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  Color _accent(BuildContext context) {
    return _isDark(context) ? lightGreen : darkGreen;
  }

  Color _primaryText(BuildContext context) {
    return _isDark(context) ? Colors.white : const Color(0xff10291D);
  }

  Color _secondaryText(BuildContext context) {
    return _isDark(context) ? Colors.white70 : const Color(0xff6A756D);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark(context);
    final favorites = context.watch<BuyerFavoriteProvider>();

    return Scaffold(
      backgroundColor: isDark ? darkBackground : lightBackground,
      appBar: BuyerAppBar(
        title: context.watch<LanguageProvider>().t("cropDetails"),
        showBackButton: true,
        actions: [
          CropShareButton(crop: crop),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: IconButton(
              tooltip: context.watch<LanguageProvider>().t("favorites"),
              icon: Icon(favorites.isFavorite(crop.id)
                  ? Icons.favorite_rounded : Icons.favorite_border_rounded),
              onPressed: favorites.canToggle(crop)
                  ? () => updateBuyerFavorite(context, crop) : null,
            ),
          ),
        ],
      ),
      bottomNavigationBar: _bottomButtons(context),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const BuyerFavoriteFeedback(),
              _imageHeader(context),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _titleSection(context),
                    const SizedBox(height: 18),
                    _farmerCard(context),
                    RatingSummaryTile(
                      summary: _reviewSummary ?? crop.ratingSummary,
                      onTap: int.tryParse(crop.farmerId) == null ? null : () async {
                        final summary = await openFarmerReviews(context, int.parse(crop.farmerId));
                        if (mounted && summary != null) setState(() => _reviewSummary = summary);
                      },
                    ),
                    const SizedBox(height: 18),
                    _detailsGrid(context),
                    const SizedBox(height: 18),
                    _descriptionSection(context),
                    const SizedBox(height: 18),
                    _attributeSection(context),
                    const SizedBox(height: 90),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _imageHeader(BuildContext context) => CropPhotoCarousel(
    photos: crop.displayImages,
  );

  Widget _titleSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          crop.name,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: _primaryText(context),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.watch<LanguageProvider>().tDynamic(crop.category),
          style: TextStyle(
            fontSize: 14,
            color: _secondaryText(context),
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _SmallChip(text: crop.category),
            if (crop.isOrganic) const _SmallChip(text: "Organic"),
            if (crop.isReadyToShip) const _SmallChip(text: "Ready to Ship"),
          ],
        ),
      ],
    );
  }

  Widget _farmerCard(BuildContext context) {
    final id = int.tryParse(crop.farmerId);
    final canOpen = id != null && id > 0 && !_profileOpen;
    return Semantics(
      button: canOpen,
      label: context.watch<LanguageProvider>().t('publicFarmerView'),
      child: InkWell(
        key: const ValueKey('open-public-farmer'),
        onTap: canOpen ? _openProfile : null,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: _cardDecoration(context),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: _isDark(context)
                    ? darkGreen.withOpacity(0.22)
                    : const Color(0xffEAF7EF),
                child: Icon(Icons.person, color: _accent(context)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      crop.farmerName.trim().isNotEmpty
                          ? crop.farmerName
                          : 'Farmer',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: _primaryText(context),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: _secondaryText(context),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            crop.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: _secondaryText(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.watch<LanguageProvider>().t("farmerUploadedCrop"),
                      style: TextStyle(
                        fontSize: 12,
                        color: _secondaryText(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (id != null && id > 0) Icon(Icons.chevron_right, color: _accent(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailsGrid(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _detailBox(
                context: context,
                title: context.watch<LanguageProvider>().t("quantity"),
                value:
                    "${crop.quantity} ${context.watch<LanguageProvider>().tDynamic(crop.unit)}",
                icon: Icons.inventory_2_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _detailBox(
                context: context,
                title: context.watch<LanguageProvider>().t("price"),
                value:
                    "Rs. ${crop.price} / ${context.watch<LanguageProvider>().tDynamic(crop.unit)}",
                icon: Icons.sell_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _detailBox(
                context: context,
                title: context.watch<LanguageProvider>().t("harvestDate"),
                value: crop.harvestDate,
                icon: Icons.calendar_month_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _detailBox(
                context: context,
                title: context.watch<LanguageProvider>().t("status"),
                value: context.watch<LanguageProvider>().tDynamic(crop.status),
                icon: Icons.info_outline,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _detailBox({
    required BuildContext context,
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _accent(context)),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: _secondaryText(context),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              color: _primaryText(context),
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _descriptionSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.watch<LanguageProvider>().t("description"),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: _primaryText(context),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            crop.description,
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: _isDark(context)
                  ? Colors.white70
                  : const Color(0xff4E5A52),
            ),
          ),
        ],
      ),
    );
  }

  Widget _attributeSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.watch<LanguageProvider>().t("cropAttributes"),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: _primaryText(context),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (crop.isOrganic) const _AttributeChip(text: "Organic"),
              if (crop.isReadyToShip)
                const _AttributeChip(text: "Ready to Ship"),
              _AttributeChip(text: crop.category),
              _AttributeChip(text: crop.status),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bottomButtons(BuildContext context) {
    final isDark = _isDark(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
      decoration: BoxDecoration(
        color: isDark ? darkCard : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.white10 : const Color(0xffDCE7DD),
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            height: 52,
            width: 58,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xff1E1E1E) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? Colors.white12 : const Color(0xffDCE7DD),
              ),
            ),
            child: IconButton(
              icon: Icon(context.watch<BuyerFavoriteProvider>().isFavorite(crop.id)
                  ? Icons.favorite : Icons.favorite_border),
              color: _accent(context),
              onPressed: context.watch<BuyerFavoriteProvider>().canToggle(crop)
                  ? () => updateBuyerFavorite(context, crop) : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: crop.status != 'active' ? null : () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SendInquiryScreen(crop: crop),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: darkGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  context.watch<LanguageProvider>().t("sendInquiry"),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration(BuildContext context) {
    final isDark = _isDark(context);

    return BoxDecoration(
      color: isDark ? darkCard : Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: isDark ? Colors.white10 : const Color(0xffDCE7DD),
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(isDark ? 0.20 : 0.035),
          blurRadius: 12,
          offset: const Offset(0, 5),
        ),
      ],
    );
  }
}

class _SmallChip extends StatelessWidget {
  final String text;

  const _SmallChip({required this.text});

  static const Color darkGreen = Color(0xff0F5C3A);
  static const Color lightGreen = Color(0xff9ff2c1);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lang = context.watch<LanguageProvider>();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? darkGreen.withOpacity(0.25) : const Color(0xffEAF7EF),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white10 : Colors.transparent),
      ),
      child: Text(
        lang.tDynamic(text),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: isDark ? lightGreen : darkGreen,
        ),
      ),
    );
  }
}

class _AttributeChip extends StatelessWidget {
  final String text;

  const _AttributeChip({required this.text});

  static const Color lightGreen = Color(0xff9ff2c1);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lang = context.watch<LanguageProvider>();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xff1E1E1E) : const Color(0xffF2F8F4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xffDCE7DD),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_circle,
            size: 16,
            color: isDark ? lightGreen : const Color(0xff0F8A4C),
          ),
          const SizedBox(width: 6),
          Text(
            lang.tDynamic(text),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white70 : const Color(0xff33443B),
            ),
          ),
        ],
      ),
    );
  }
}
