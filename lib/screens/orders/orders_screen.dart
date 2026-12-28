import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/language_provider.dart';
import '../../providers/order_provider.dart';
import '../../utils/delivery_date.dart';
import '../../widgets/buyer/buyer_bottom_navbar.dart';
import '../../widgets/farmer_bottom_navbar.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOrders());
  }

  Future<void> _loadOrders() async {
    if (!mounted) return;
    final provider = context.read<OrderProvider>();
    await provider.fetchOrders();
  }

  List<OrderModel> _ordersForTab(List<OrderModel> orders) {
    const active = {'confirmed', 'ready', 'delivered'};
    if (_tabIndex == 0) {
      return orders
          .where((order) => active.contains(order.status.toLowerCase()))
          .toList();
    }
    if (_tabIndex == 1) {
      return orders
          .where((order) => order.status.toLowerCase() == 'completed')
          .toList();
    }
    return orders
        .where((order) => order.status.toLowerCase() == 'cancelled')
        .toList();
  }

  void _onBuyerNavTap(BuildContext context, int index) {
    const routes = <int, String>{
      0: '/buyerDashboard',
      1: '/buyerBrowse',
      2: '/buyerChats',
      3: '/buyer-inquiries',
      4: '/buyerProfile',
    };
    final route = routes[index];
    if (route != null) {
      Navigator.pushReplacementNamed(context, route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isFarmer =
        context.watch<AuthProvider>().role.toLowerCase() == 'farmer';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? const Color(0xff9ff2c1) : const Color(0xff0f5c3a);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.orders)),
      bottomNavigationBar: isFarmer
          ? const FarmerBottomNavbar(currentIndex: 5)
          : BuyerBottomNavBar(
              currentIndex: 0,
              onTap: (index) => _onBuyerNavTap(context, index),
            ),
      body: Consumer<OrderProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && provider.orders.isEmpty) {
            return Center(child: CircularProgressIndicator(color: accent));
          }
          if (provider.errorMessage != null && !provider.isActionLoading) {
            return _messageState(
              context,
              icon: Icons.error_outline,
              message: provider.errorMessage!,
              actionLabel: l10n.retry,
              onAction: provider.fetchOrders,
            );
          }

          final orders = _ordersForTab(provider.orders);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: SegmentedButton<int>(
                  segments: [
                    ButtonSegment(value: 0, label: Text(l10n.active)),
                    ButtonSegment(value: 1, label: Text(l10n.completed)),
                    ButtonSegment(value: 2, label: Text(l10n.cancelled)),
                  ],
                  selected: {_tabIndex},
                  onSelectionChanged: (selected) =>
                      setState(() => _tabIndex = selected.first),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: provider.fetchOrders,
                  child: orders.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 160),
                            _messageState(
                              context,
                              icon: Icons.receipt_long_outlined,
                              message: l10n.noOrders,
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: orders.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) =>
                              _orderCard(context, orders[index], l10n),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _orderCard(
    BuildContext context,
    OrderModel order,
    AppLocalizations l10n,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? const Color(0xff9ff2c1) : const Color(0xff0f5c3a);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => OrderDetailScreen(orderId: order.id),
            ),
          );
          await _loadOrders();
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(
                height: 64,
                width: 64,
                child: order.cropImage.isEmpty
                    ? Icon(Icons.agriculture_outlined, color: accent)
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          order.cropImage,
                          fit: BoxFit.cover,
                        ),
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
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text('${l10n.quantity}: ${order.quantity}'),
                    const SizedBox(height: 4),
                    Text('${l10n.totalPrice}: ${order.totalPrice}'),
                    const SizedBox(height: 4),
                    Text(
                      '${context.watch<LanguageProvider>().t("deliveryDate")}: '
                      '${formatDeliveryDate(order.deliveryDate)}',
                    ),
                  ],
                ),
              ),
              _statusChip(context, order.status),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusChip(BuildContext context, String status) {
    final cancelled = status.toLowerCase() == 'cancelled';
    final completed = status.toLowerCase() == 'completed';
    final color = cancelled
        ? Colors.red
        : completed
        ? Colors.blue
        : const Color(0xff0f5c3a);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _messageState(
    BuildContext context, {
    required IconData icon,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (actionLabel != null) ...[
              const SizedBox(height: 12),
              ElevatedButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ],
        ),
      ),
    );
  }
}
