import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/review_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/language_provider.dart';
import '../../providers/review_provider.dart';
import '../../widgets/reviews/review_editor_sheet.dart';
import '../../widgets/reviews/review_widgets.dart';

Future<RatingSummary?> openFarmerReviews(
  BuildContext context,
  int farmerId,
) async {
  final language = context.read<LanguageProvider>();
  final provider = FarmerReviewsProvider(farmerId);
  try {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ReviewLanguageScope(
          language: language,
          child: ChangeNotifierProvider.value(
            value: provider,
            child: const FarmerReviewsScreen(),
          ),
        ),
      ),
    );
    return provider.summary;
  } finally {
    provider.dispose();
  }
}

class FarmerReviewsScreen extends StatefulWidget {
  const FarmerReviewsScreen({super.key});
  @override
  State<FarmerReviewsScreen> createState() => _FarmerReviewsScreenState();
}

class _FarmerReviewsScreenState extends State<FarmerReviewsScreen> {
  bool _editorOpen = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FarmerReviewsProvider>().load();
    });
  }

  Future<void> _edit(ReviewModel review, {required bool reply}) async {
    if (_editorOpen) return;
    setState(() => _editorOpen = true);
    final provider = context.read<FarmerReviewsProvider>();
    final result = await showReviewEditor(
      context,
      orderId: review.orderId.toString(),
      review: review,
      reply: reply,
    );
    if (!mounted) return;
    setState(() => _editorOpen = false);
    if (result != null) {
      provider.accept(result);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.read<LanguageProvider>().t(
              reply ? 'reviewReplySaved' : 'reviewSaved',
            ),
          ),
        ),
      );
    }
    await provider.load();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FarmerReviewsProvider>();
    final lang = context.watch<LanguageProvider>();
    final auth = context.watch<AuthProvider>();
    final own = auth.role == 'farmer' && auth.userId == provider.farmerId;
    final busy = _editorOpen || provider.isLoading;
    return Scaffold(
      appBar: AppBar(title: Text(lang.t(own ? 'myReviews' : 'farmerReviews'))),
      body: RefreshIndicator(
        onRefresh: () async {
          if (!_editorOpen) await provider.load();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (provider.summary != null)
              RatingSummaryTile(summary: provider.summary!),
            if (provider.error != null) ...[
              Text(reviewError(provider.error!, lang)),
              TextButton(
                onPressed: busy ? null : () => provider.load(),
                child: Text(lang.t('retry')),
              ),
            ],
            if (provider.hasLoaded && provider.reviews.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  lang.t('noReviewsYet'),
                  textAlign: TextAlign.center,
                ),
              ),
            for (final review in provider.reviews)
              ReviewCard(
                review: review,
                onReply: !busy && own && review.farmerId == auth.userId
                    ? () => _edit(review, reply: true)
                    : null,
                onEdit:
                    !busy &&
                        auth.role == 'buyer' &&
                        review.buyerId == auth.userId
                    ? () => _edit(review, reply: false)
                    : null,
              ),
            if (provider.isLoading)
              const Center(child: CircularProgressIndicator()),
            if (provider.hasMore)
              TextButton(
                onPressed: busy ? null : () => provider.load(more: true),
                child: Text(lang.t('reviewsLoadMore')),
              ),
          ],
        ),
      ),
    );
  }
}
