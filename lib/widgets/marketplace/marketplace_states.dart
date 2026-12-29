import 'package:flutter/material.dart';
import '../../providers/language_provider.dart';
import '../../providers/marketplace_provider.dart';
import 'marketplace_labels.dart';

class MarketplaceSkeleton extends StatelessWidget {
  const MarketplaceSkeleton({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(18),
    child: Wrap(
      spacing: 12,
      runSpacing: 14,
      children: List.generate(
        4,
        (_) => Container(
          width: (MediaQuery.sizeOf(context).width - 48) / 2,
          height: 180,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.all(16),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              LinearProgressIndicator(minHeight: 8),
              SizedBox(height: 16),
              LinearProgressIndicator(minHeight: 8),
            ],
          ),
        ),
      ),
    ),
  );
}

class MarketplaceLoadMore extends StatelessWidget {
  const MarketplaceLoadMore({
    super.key,
    required this.provider,
    required this.lang,
  });
  final MarketplaceProvider provider;
  final LanguageProvider lang;
  @override
  Widget build(BuildContext context) {
    if (!provider.hasNext) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          if (provider.moreError != null)
            Text(
              marketplaceError(lang, provider.moreError!),
              textAlign: TextAlign.center,
            ),
          if (provider.isLoadingMore)
            const CircularProgressIndicator()
          else
            OutlinedButton(
              onPressed: provider.loadMore,
              child: Text(
                marketText(lang, provider.moreError == null ? 'more' : 'retry'),
              ),
            ),
        ],
      ),
    );
  }
}
