import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/buyer_inquiry_model.dart';
import '../../widgets/buyer/buyer_bottom_navbar.dart';
import '../../widgets/buyer/buyer_app_bar.dart';
import '../../providers/buyer_inquiry_provider.dart';
import '../../providers/language_provider.dart';
import '../../widgets/inquiry/buyer_inquiry_card.dart';
import 'buyer_inquiry_detail_screen.dart';
import '../chat/chat_detail_screen.dart';

class BuyerInquiriesScreen extends StatefulWidget {
  const BuyerInquiriesScreen({super.key});

  @override
  State<BuyerInquiriesScreen> createState() => _BuyerInquiriesScreenState();
}

class _BuyerInquiriesScreenState extends State<BuyerInquiriesScreen> {
  bool _opening = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _reload();
      if (mounted) setState(() => _opening = false);
    });
  }

  Future<void> _reload() async {
    if (!mounted) return;
    await context.read<BuyerInquiryProvider>().fetchBuyerInquiries();
  }

  static const Color darkGreen = Color(0xFF0E5D3B);
  static const Color lightBackground = Color(0xFFF7FAF7);
  static const Color darkBackground = Color(0xFF0B1410);
  static const Color lightGreen = Color(0xff9ff2c1);

  bool _isDark(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  Color _accent(BuildContext context) {
    return _isDark(context) ? lightGreen : darkGreen;
  }

  Color _primaryText(BuildContext context) {
    return _isDark(context) ? Colors.white : const Color(0xFF1F2D25);
  }

  Color _secondaryText(BuildContext context) {
    return _isDark(context) ? Colors.white70 : const Color(0xFF4A5D52);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark(context);
    final lang = context.watch<LanguageProvider>();

    return Directionality(
      textDirection: lang.isUrdu ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: isDark ? darkBackground : lightBackground,
        appBar: BuyerAppBar(
          title: lang.t("myInquiries"),
          actions: [
            IconButton(
              tooltip: lang.isUrdu ? "آرڈرز" : "Orders",
              icon: const Icon(Icons.receipt_long_outlined),
              onPressed: () async {
                await Navigator.pushNamed(context, '/orders');
                await _reload();
              },
            ),
          ],
        ),
        bottomNavigationBar: BuyerBottomNavBar(
          currentIndex: 3,
          onTap: (index) => _onNavTap(context, index),
        ),
        body: SafeArea(
          child: Column(
            children: [
              _tabs(),
              Expanded(
                child: Consumer<BuyerInquiryProvider>(
                  builder: (context, provider, _) {
                    final inquiries = provider.filteredInquiries;

                    if (_opening || provider.isLoading) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (provider.errorMessage != null) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              lang.isUrdu
                                  ? 'انکوائریز لوڈ نہیں ہو سکیں۔'
                                  : 'Could not load your inquiries.',
                              textAlign: TextAlign.center,
                            ),
                            TextButton(
                              onPressed: _reload,
                              child: Text(lang.t("retry")),
                            ),
                          ],
                        ),
                      );
                    }

                    return RefreshIndicator(
                      onRefresh: () =>
                          provider.fetchBuyerInquiries(showLoading: false),
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          if (inquiries.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: Center(
                                child: Text(
                                  lang.t("noInquiriesFound"),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: _secondaryText(context),
                                  ),
                                ),
                              ),
                            )
                          else
                            SliverPadding(
                              padding: const EdgeInsets.all(16),
                              sliver: SliverList.builder(
                                itemCount: inquiries.length,
                                itemBuilder: (_, index) =>
                                    _inquiryCard(inquiries[index]),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _inquiryCard(BuyerInquiryModel inquiry) {
    return BuyerInquiryCard(
      inquiry: inquiry,
      onViewDetails: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BuyerInquiryDetailScreen(inquiry: inquiry),
          ),
        );
        await _reload();
      },
      onMessageFarmer: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatDetailScreen(
              conversationId: inquiry.conversationId ?? '',
              inquiryId: inquiry.id,
              currentUserId: inquiry.buyerId,
              otherUserId: inquiry.farmerId,
              otherUserName: inquiry.farmerName,
              cropName: inquiry.cropName,
              cropImageUrl: inquiry.imageUrl,
              quantity: inquiry.quantity,
              offeredPrice: inquiry.offerPrice,
              cropUnit: inquiry.cropUnit,
              status: inquiry.status,
            ),
          ),
        );
        await _reload();
      },
    );
  }

  void _onNavTap(BuildContext context, int index) {
    if (index == 3) return;

    final routes = <int, String>{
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

  Widget _tabs() {
    return Consumer<BuyerInquiryProvider>(
      builder: (context, provider, _) {
        final isDark = _isDark(context);

        return Container(
          padding: const EdgeInsets.only(left: 20, right: 20, top: 14),
          decoration: BoxDecoration(
            color: isDark ? darkBackground : lightBackground,
            border: Border(
              bottom: BorderSide(
                color: isDark ? Colors.white10 : const Color(0xFFDDE5DF),
              ),
            ),
          ),
          child: Row(
            children: [
              _tabItem(context, "Active", provider.selectedTab),
              const SizedBox(width: 30),
              _tabItem(context, "Completed", provider.selectedTab),
            ],
          ),
        );
      },
    );
  }

  Widget _tabItem(BuildContext context, String title, String selectedTab) {
    final isSelected = title == selectedTab;

    return GestureDetector(
      onTap: () {
        context.read<BuyerInquiryProvider>().changeTab(title);
      },
      child: Column(
        children: [
          Text(
            context.watch<LanguageProvider>().tDynamic(title),
            style: TextStyle(
              color: isSelected ? _accent(context) : _primaryText(context),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            height: 2,
            width: 70,
            color: isSelected ? _accent(context) : Colors.transparent,
          ),
        ],
      ),
    );
  }
}
