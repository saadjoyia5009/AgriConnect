import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/crop_model.dart';
import '../../models/review_model.dart';
import '../../providers/farmer_public_provider.dart';
import '../../providers/language_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/reviews/review_widgets.dart';
import '../buyer/buyer_crop_detail_screen.dart';
import '../reviews/farmer_reviews_screen.dart';

Future<RatingSummary?> openFarmerPublicProfile(
  BuildContext context,
  int userId,
) async {
  final language = context.read<LanguageProvider>();
  final provider = FarmerPublicProvider(userId);
  try {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ReviewLanguageScope(
          language: language,
          child: ChangeNotifierProvider.value(
            value: provider,
            child: const FarmerPublicProfileScreen(),
          ),
        ),
      ),
    );
    return provider.profile?.ratingSummary;
  } finally {
    provider.dispose();
  }
}

class FarmerPublicProfileScreen extends StatefulWidget {
  const FarmerPublicProfileScreen({super.key});
  @override
  State<FarmerPublicProfileScreen> createState() =>
      _FarmerPublicProfileScreenState();
}

class _FarmerPublicProfileScreenState extends State<FarmerPublicProfileScreen> {
  bool _reviewsSelected = false, _opening = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FarmerPublicProvider>().refresh();
    });
  }

  Future<void> _open(Future<void> Function() navigate) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      await navigate();
    } finally {
      if (mounted) setState(() => _opening = false);
    }
    if (mounted) await context.read<FarmerPublicProvider>().refresh();
  }

  String _error(Object failure, LanguageProvider lang, {bool profile = false}) {
    if (failure is ApiException) {
      if (profile && failure.statusCode == 404) {
        return lang.t('publicFarmerUnavailable');
      }
      if (failure.statusCode == 401) return lang.t('reviewSignIn');
      if (failure.statusCode == 403) return lang.t('publicFarmerForbidden');
      if (failure.statusCode == 400) {
        return '${lang.t('publicFarmerLoadFailed')}\n${failure.message}';
      }
      if (failure.statusCode == 429) return lang.t('reviewTryLater');
    }
    return lang.t('publicFarmerLoadFailed');
  }

  Widget _failure(
    Object error,
    VoidCallback? retry,
    LanguageProvider lang, {
    bool profile = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      children: [
        Text(
          _error(error, lang, profile: profile),
          textAlign: TextAlign.center,
        ),
        TextButton(onPressed: retry, child: Text(lang.t('retry'))),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = context.watch<FarmerPublicProvider>();
    final lang = context.watch<LanguageProvider>();
    final profile = state.profile;
    final reviews = state.reviews;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xff0B1410)
          : const Color(0xffF8FAF7),
      appBar: AppBar(title: Text(lang.t('publicFarmerProfile'))),
      body: RefreshIndicator(
        onRefresh: state.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(18),
          children: [
            if (state.isLoading)
              const Center(child: CircularProgressIndicator()),
            if (state.error != null)
              _failure(state.error!, state.refresh, lang, profile: true),
            if (profile != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      ClipOval(
                        child:
                            profile.photoUrl == null ||
                                profile.photoUrl!.isEmpty
                            ? const Icon(Icons.person_outline, size: 76)
                            : Image.network(
                                profile.photoUrl!,
                                width: 76,
                                height: 76,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const Icon(Icons.person_outline, size: 76),
                              ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        profile.displayName,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        profile.location ??
                            lang.t('publicFarmerLocationMissing'),
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        lang
                            .t('publicFarmerMemberSince')
                            .replaceAll(
                              '{date}',
                              MaterialLocalizations.of(
                                context,
                              ).formatFullDate(profile.memberSince.toLocal()),
                            ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          Text(
                            '${lang.t('activeListings')}: ${profile.activeListingsCount}',
                          ),
                          Text(
                            '${lang.t('publicFarmerCompletedOrders')}: ${profile.completedOrdersCount}',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              RatingSummaryTile(
                summary: profile.ratingSummary,
                onTap: _opening
                    ? null
                    : () => _open(() async {
                        await openFarmerReviews(context, state.userId);
                      }),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                children: [
                  ChoiceChip(
                    key: const ValueKey('public-farmer-crops'),
                    label: Text(lang.t('publicFarmerActiveCrops')),
                    selected: !_reviewsSelected,
                    onSelected: (_) => setState(() => _reviewsSelected = false),
                  ),
                  ChoiceChip(
                    key: const ValueKey('public-farmer-reviews'),
                    label: Text(lang.t('farmerReviews')),
                    selected: _reviewsSelected,
                    onSelected: (_) => setState(() => _reviewsSelected = true),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!_reviewsSelected) ...[
                if (state.cropsError != null)
                  _failure(
                    state.cropsError!,
                    state.cropsLoading
                        ? null
                        : () => state.loadCrops(
                            more: state.cropsLoaded && state.hasMoreCrops,
                          ),
                    lang,
                  ),
                if (state.cropsLoaded &&
                    state.crops.isEmpty &&
                    state.cropsError == null)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      lang.t('publicFarmerNoCrops'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (final crop in state.crops) _cropCard(crop, lang),
                if (state.cropsLoading)
                  const Center(child: CircularProgressIndicator()),
                if (state.hasMoreCrops && state.cropsError == null)
                  TextButton(
                    onPressed: state.cropsLoading
                        ? null
                        : () => state.loadCrops(more: true),
                    child: Text(lang.t('publicFarmerMoreCrops')),
                  ),
              ] else ...[
                if (reviews.error != null)
                  _failure(
                    reviews.error!,
                    reviews.isLoading
                        ? null
                        : () => reviews.load(
                            more: reviews.hasLoaded && reviews.hasMore,
                          ),
                    lang,
                  ),
                if (reviews.hasLoaded &&
                    reviews.reviews.isEmpty &&
                    reviews.error == null)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      lang.t('noReviewsYet'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (final review in reviews.reviews.where(
                  (review) => !review.isHidden,
                ))
                  ReviewCard(review: review),
                if (reviews.isLoading)
                  const Center(child: CircularProgressIndicator()),
                if (reviews.hasMore && reviews.error == null)
                  TextButton(
                    onPressed: reviews.isLoading
                        ? null
                        : () => reviews.load(more: true),
                    child: Text(lang.t('reviewsLoadMore')),
                  ),
              ],
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _cropCard(CropModel crop, LanguageProvider lang) => Card(
    child: ListTile(
      key: ValueKey('farmer-crop-${crop.id}'),
      leading: SizedBox(
        width: 56,
        height: 56,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: crop.imageUrl.isEmpty
              ? const Icon(Icons.eco_outlined)
              : Image.network(
                  crop.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(Icons.eco_outlined),
                ),
        ),
      ),
      title: Text(crop.name),
      subtitle: Text(
        'Rs. ${crop.price} / ${lang.tDynamic(crop.unit)}\n${crop.location}',
      ),
      isThreeLine: true,
      trailing: const Icon(Icons.chevron_right),
      onTap: _opening
          ? null
          : () => _open(() => openBuyerCropDetail(context, crop)),
    ),
  );
}
