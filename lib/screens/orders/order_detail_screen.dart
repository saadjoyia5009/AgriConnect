import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/crop_provider.dart';
import '../../providers/language_provider.dart';
import '../../providers/order_provider.dart';
import '../../utils/delivery_date.dart';
import '../../widgets/reviews/order_review_section.dart';

class OrderDetailScreen extends StatefulWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  OrderModel? _order;
  bool _loading = true;
  int _reviewVersion = 0;

  @override
  void initState() {
    super.initState();
    _loadOrder();
  }

  Future<void> _loadOrder() async {
    if (!_loading && context.read<OrderProvider>().isActionLoading) return;
    setState(() => _loading = true);
    final order = await context.read<OrderProvider>().fetchOrder(
      widget.orderId,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _order = order;
      _reviewVersion++;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.orderDetails)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_order == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.orderDetails)),
        body: Center(
          child: Text(
            context.watch<OrderProvider>().errorMessage ?? l10n.orderNotFound,
          ),
        ),
      );
    }
    final order = _order!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.orderDetails)),
      bottomNavigationBar: _actions(context, order, l10n),
      body: RefreshIndicator(
        onRefresh: _loadOrder,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            _cropCard(context, order, l10n),
            const SizedBox(height: 16),
            _summaryCard(context, order, l10n),
            const SizedBox(height: 16),
            Text(
              l10n.orderTimeline,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            _timeline(context, order, l10n),
            if (order.status == 'completed' &&
                const ['buyer', 'farmer'].contains(context.watch<AuthProvider>().role)) ...[
              const SizedBox(height: 16),
              OrderReviewSection(key: ValueKey('${order.id}-$_reviewVersion'), orderId: order.id),
            ],
          ],
        ),
      ),
    );
  }

  Widget _cropCard(
    BuildContext context,
    OrderModel order,
    AppLocalizations l10n,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(
              height: 76,
              width: 76,
              child: order.cropImage.isEmpty
                  ? const Icon(Icons.agriculture_outlined, size: 42)
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(order.cropImage, fit: BoxFit.cover),
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.cropName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('${l10n.status}: ${order.status}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard(
    BuildContext context,
    OrderModel order,
    AppLocalizations l10n,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _row(l10n.quantity, order.quantity),
            const Divider(),
            _row(l10n.totalPrice, order.totalPrice),
            const Divider(),
            _row(
              context.watch<LanguageProvider>().t('deliveryDate'),
              formatDeliveryDate(order.deliveryDate),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Row(
    children: [
      Text(label),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );

  Widget _timeline(
    BuildContext context,
    OrderModel order,
    AppLocalizations l10n,
  ) {
    final history = order.history.isEmpty
        ? [OrderHistoryItem(status: order.status, note: '', createdAt: '')]
        : order.history;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: List.generate(history.length, (index) {
            final item = history[index];
            final isLast = index == history.length - 1;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    const Icon(Icons.check_circle, color: Color(0xff0f5c3a)),
                    if (!isLast)
                      Container(
                        height: 44,
                        width: 2,
                        color: Theme.of(context).dividerColor,
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.status,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        if (item.note.isNotEmpty) Text(item.note),
                        if (item.createdAt.isNotEmpty)
                          Text(
                            item.createdAt,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget? _actions(
    BuildContext context,
    OrderModel order,
    AppLocalizations l10n,
  ) {
    final role = context.watch<AuthProvider>().role.toLowerCase();
    final busy = context.watch<OrderProvider>().isActionLoading;
    final status = order.status.toLowerCase();
    String? action;
    String? nextStatus;
    if (role == 'farmer' && status == 'confirmed') {
      action = l10n.markReady;
      nextStatus = 'ready';
    } else if (role == 'farmer' && status == 'ready') {
      action = l10n.markDelivered;
      nextStatus = 'delivered';
    } else if (role == 'buyer' && status == 'delivered') {
      action = l10n.confirmReceived;
      nextStatus = 'completed';
    }
    final canCancel = status == 'confirmed' || status == 'ready';
    if (action == null && !canCancel) return null;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            if (action != null)
              Expanded(
                child: ElevatedButton(
                  onPressed: busy
                      ? null
                      : () => _confirmStatus(order, nextStatus!, action!, l10n),
                  child: Text(action),
                ),
              ),
            if (action != null && canCancel) const SizedBox(width: 10),
            if (canCancel)
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : () => _cancel(order, l10n),
                  child: Text(l10n.cancelOrder),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmStatus(
    OrderModel order,
    String status,
    String action,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(action),
        content: Text(l10n.confirmOrderAction),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.no),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.yes),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final updated = await context.read<OrderProvider>().updateStatus(
      order.id,
      status,
    );
    if (mounted) await _showResult(updated, l10n);
  }

  Future<void> _cancel(OrderModel order, AppLocalizations l10n) async {
    var input = '';
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.cancelOrder),
        content: TextField(
          onChanged: (value) => input = value,
          maxLines: 3,
          decoration: InputDecoration(labelText: l10n.cancelReason),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.no),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, input.trim()),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (reason == null || reason.isEmpty || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.cancelOrder),
        content: Text(l10n.confirmOrderAction),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.no),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.yes),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final updated = await context.read<OrderProvider>().cancelOrder(
      order.id,
      reason,
    );
    if (mounted) await _showResult(updated, l10n);
  }

  Future<void> _showResult(OrderModel? updated, AppLocalizations l10n) async {
    final provider = context.read<OrderProvider>();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          updated != null
              ? l10n.orderUpdated
              : (provider.errorMessage ?? l10n.orderActionFailed),
        ),
      ),
    );
    if (updated == null) return;
    setState(() { _order = updated; _reviewVersion++; });
    if (context.read<AuthProvider>().role == 'farmer') {
      await context.read<CropProvider>().fetchFarmerDashboard();
    }
  }
}
