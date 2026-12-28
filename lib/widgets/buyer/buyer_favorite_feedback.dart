import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/crop_model.dart';
import '../../providers/buyer_favorite_provider.dart';
import '../../providers/language_provider.dart';

Future<void> updateBuyerFavorite(
  BuildContext context,
  CropModel crop, {
  bool remove = false,
}) async {
  final provider = context.read<BuyerFavoriteProvider>();
  final success = remove
      ? await provider.removeFavorite(crop.id)
      : await provider.toggleFavorite(crop);
  if (!success && context.mounted && provider.errorMessage != null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(provider.errorMessage!)));
  }
}

class BuyerFavoriteFeedback extends StatelessWidget {
  const BuyerFavoriteFeedback({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BuyerFavoriteProvider>();
    if (provider.isLoading || provider.isSubmitting) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (provider.loadError == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Text(provider.loadError!, textAlign: TextAlign.center),
          TextButton(
            onPressed: provider.fetchFavorites,
            child: Text(context.watch<LanguageProvider>().t('retry')),
          ),
        ],
      ),
    );
  }
}
