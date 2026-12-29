import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/review_model.dart';
import '../../providers/language_provider.dart';
import '../../services/api_service.dart';
import '../../services/review_service.dart';
import 'review_widgets.dart';

Future<ReviewModel?> showReviewEditor(
  BuildContext context, {
  required String orderId,
  ReviewModel? review,
  bool reply = false,
}) {
  final language = context.read<LanguageProvider>();
  return showModalBottomSheet<ReviewModel>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: false,
    enableDrag: false,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => ReviewLanguageScope(
      language: language,
      child: ReviewEditorSheet(orderId: orderId, review: review, reply: reply),
    ),
  );
}

class ReviewEditorSheet extends StatefulWidget {
  const ReviewEditorSheet({
    super.key,
    required this.orderId,
    this.review,
    this.reply = false,
  });
  final String orderId;
  final ReviewModel? review;
  final bool reply;
  @override
  State<ReviewEditorSheet> createState() => _ReviewEditorSheetState();
}

class _ReviewEditorSheetState extends State<ReviewEditorSheet> {
  final _service = ReviewService();
  late final TextEditingController _comment;
  late int _rating;
  bool _saving = false, _duplicate = false;
  String? _validation;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _rating = widget.review?.rating ?? 0;
    _comment = TextEditingController(
      text: widget.reply
          ? widget.review?.farmerReply ?? ''
          : widget.review?.comment ?? '',
    );
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _duplicate) return;
    if (!widget.reply && (_rating < 1 || _rating > 5)) {
      setState(() => _validation = 'reviewSelectRating');
      return;
    }
    if (!widget.reply && _comment.text.runes.length > 500) {
      setState(() => _validation = 'reviewCommentLimit');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
      _validation = null;
    });
    try {
      final original = widget.review;
      final result = widget.reply
          ? await _service.reply(original!.id, _comment.text)
          : original == null
          ? await _service.create(widget.orderId, _rating, _comment.text)
          : await _service.edit(original, _rating, _comment.text);
      if (mounted) Navigator.pop(context, result);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _saving = false;
        _duplicate =
            error is ApiException &&
            error.statusCode == 400 &&
            error.message == 'This order already has a review.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();
    return PopScope(
      canPop: !_saving,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lang.t(
                      widget.reply
                          ? 'replyReview'
                          : widget.review == null
                          ? 'rateFarmer'
                          : 'editReview',
                    ),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if (!widget.reply)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        5,
                        (index) => IconButton(
                          key: ValueKey('review-star-${index + 1}'),
                          tooltip: lang
                              .t('reviewStars')
                              .replaceAll('{rating}', '${index + 1}'),
                          onPressed: _saving
                              ? null
                              : () => setState(() {
                                  _rating = index + 1;
                                  _validation = null;
                                }),
                          icon: Icon(
                            index < _rating
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            color: Colors.amber,
                          ),
                        ),
                      ),
                    ),
                  TextField(
                    controller: _comment,
                    enabled: !_saving,
                    minLines: 2,
                    maxLines: 5,
                    maxLength: widget.reply ? null : 500,
                    decoration: InputDecoration(
                      labelText: lang.t(
                        widget.reply ? 'farmerReply' : 'reviewComment',
                      ),
                      helperText: widget.reply
                          ? lang.t('reviewReplyHint')
                          : null,
                    ),
                  ),
                  if (_validation != null)
                    Text(
                      lang.t(_validation!),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (_error != null)
                    Text(
                      reviewError(_error!, lang),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (_duplicate) Text(lang.t('reviewDuplicateHint')),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.pop(context),
                        child: Text(lang.t('cancel')),
                      ),
                      ElevatedButton(
                        onPressed: _saving || _duplicate ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(lang.t('saveReview')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
