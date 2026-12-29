import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/review_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/language_provider.dart';
import '../../providers/review_provider.dart';
import 'review_editor_sheet.dart';
import 'review_widgets.dart';

class OrderReviewSection extends StatefulWidget {
  const OrderReviewSection({super.key, required this.orderId});
  final String orderId;
  @override
  State<OrderReviewSection> createState() => _OrderReviewSectionState();
}

class _OrderReviewSectionState extends State<OrderReviewSection> {
  late final OrderReviewProvider _provider;
  bool _editorOpen = false;
  @override
  void initState() {
    super.initState();
    _provider = OrderReviewProvider(widget.orderId)..load();
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  Future<void> _edit({ReviewModel? review, bool reply = false}) async {
    if (_editorOpen) return;
    setState(() => _editorOpen = true);
    final value = await showReviewEditor(
      context,
      orderId: widget.orderId,
      review: review,
      reply: reply,
    );
    if (!mounted) return;
    setState(() => _editorOpen = false);
    if (value != null) {
      _provider.accept(value);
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
    // Reconcile duplicates/uncertain saves and moderation even after dismissal.
    await _provider.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _provider,
    builder: (context, _) {
      final lang = context.watch<LanguageProvider>();
      final auth = context.watch<AuthProvider>();
      final review = _provider.review;
      final busy = _editorOpen || _provider.isLoading;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            lang.t('orderReview'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (_provider.isLoading)
            const Center(child: CircularProgressIndicator()),
          if (_provider.error != null) ...[
            Text(reviewError(_provider.error!, lang)),
            TextButton(
              onPressed: busy ? null : _provider.load,
              child: Text(lang.t('retry')),
            ),
          ],
          if (review != null)
            ReviewCard(
              review: review,
              onEdit:
                  !busy && auth.role == 'buyer' && auth.userId == review.buyerId
                  ? () => _edit(review: review)
                  : null,
              onReply:
                  !busy &&
                      auth.role == 'farmer' &&
                      auth.userId == review.farmerId
                  ? () => _edit(review: review, reply: true)
                  : null,
            )
          else if (_provider.hasLoaded && _provider.error == null && !busy)
            if (auth.role == 'buyer')
              ElevatedButton.icon(
                onPressed: () => _edit(),
                icon: const Icon(Icons.star_outline),
                label: Text(lang.t('rateFarmer')),
              )
            else
              Text(lang.t('noOrderReview')),
        ],
      );
    },
  );
}
