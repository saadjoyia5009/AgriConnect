import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/review_model.dart';
import '../../providers/language_provider.dart';
import '../../services/api_service.dart';

/// Keep the caller's language, including the buyer-only override, across routes.
class ReviewLanguageScope extends StatelessWidget {
  const ReviewLanguageScope({
    super.key,
    required this.language,
    required this.child,
  });
  final LanguageProvider language;
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider<LanguageProvider>.value(
        value: language,
        child: Builder(
          builder: (context) {
            final language = context.watch<LanguageProvider>();
            return Localizations.override(
              context: context,
              locale: language.locale,
              child: Directionality(
                textDirection: language.isUrdu
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: child,
              ),
            );
          },
        ),
      );
}

String reviewError(Object error, LanguageProvider lang) {
  if (error is ApiException) {
    const known = {
      'Only completed orders can be reviewed.': 'reviewCompletedOnly',
      'This order already has a review.': 'reviewDuplicate',
      'An active, verified buyer account is required.': 'reviewBuyerRequired',
      'An active, verified farmer account is required.': 'reviewFarmerRequired',
    };
    final key = known[error.message];
    if (key != null) return lang.t(key);
    if (error.statusCode == 403) return lang.t('reviewForbidden');
    if (error.statusCode == 401) return lang.t('reviewSignIn');
    if (error.statusCode == 404) return lang.t('reviewNotFound');
    // ApiService flattens DRF field/list errors; retain the actual validation
    // detail, with localized context, instead of replacing it with a generic error.
    if (error.statusCode == 400) {
      return '${lang.t('reviewValidation')}\n${error.message}';
    }
    if (error.statusCode == 429) return lang.t('reviewTryLater');
  }
  return lang.t('reviewLoadFailed');
}

class RatingSummaryTile extends StatelessWidget {
  const RatingSummaryTile({super.key, required this.summary, this.onTap});
  final RatingSummary summary;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();
    return Card(
      child: ListTile(
        leading: const Icon(Icons.star_rounded, color: Colors.amber),
        title: Text(lang.t('farmerRatings')),
        subtitle: Text(
          summary.average == null || summary.count == 0
              ? lang.t('noReviewsYet')
              : lang
                    .t('ratingSummary')
                    .replaceAll('{rating}', summary.average!.toStringAsFixed(1))
                    .replaceAll('{count}', summary.count.toString()),
        ),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class ReviewCard extends StatelessWidget {
  const ReviewCard({
    super.key,
    required this.review,
    this.onEdit,
    this.onReply,
  });
  final ReviewModel review;
  final VoidCallback? onEdit, onReply;
  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              lang
                  .t('reviewOrder')
                  .replaceAll('{id}', review.orderId.toString()),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Semantics(
              label: lang
                  .t('reviewStars')
                  .replaceAll('{rating}', review.rating.toString()),
              child: ExcludeSemantics(
                child: Row(
                  children: List.generate(
                    5,
                    (index) => Icon(
                      index < review.rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: Colors.amber,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
            Text(
              MaterialLocalizations.of(
                context,
              ).formatMediumDate(review.createdAt.toLocal()),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (review.comment.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(review.comment),
            ],
            if (review.isHidden) ...[
              const SizedBox(height: 8),
              Text(lang.t('reviewHidden')),
            ],
            if (review.farmerReply.isNotEmpty) ...[
              const Divider(),
              Text(
                lang.t('farmerReply'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(review.farmerReply),
            ],
            if (onEdit != null)
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
                label: Text(lang.t('editReview')),
              ),
            if (onReply != null)
              TextButton.icon(
                onPressed: onReply,
                icon: const Icon(Icons.reply),
                label: Text(lang.t('replyReview')),
              ),
          ],
        ),
      ),
    );
  }
}
