import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/admin_support_ticket.dart';
import '../../providers/auth_provider.dart';
import '../../services/admin_support_service.dart';
import '../../services/api_service.dart';

class AdminSupportScreen extends StatefulWidget {
  const AdminSupportScreen({super.key});

  @override
  State<AdminSupportScreen> createState() => _AdminSupportScreenState();
}

class _AdminSupportScreenState extends State<AdminSupportScreen> {
  static const Color darkGreen = Color(0xFF0E5A3C);
  static const Color lightGreen = Color(0xFF9FF2C1);
  static const Color lightBackground = Color(0xFFF4F8F5);
  static const Color darkBackground = Color(0xFF0B1410);
  static const Color darkCard = Color(0xFF15251E);

  String _selectedFilter = 'All';

  List<AdminSupportTicket> _requests = [];

  bool _isLoading = false;
  String? _errorMessage;

  bool _isUpdatingStatus = false;

  bool get isDark {
    return Theme.of(context).brightness == Brightness.dark;
  }

  Color get primaryText {
    return isDark ? Colors.white : const Color(0xFF123524);
  }

  Color get secondaryText {
    return isDark ? Colors.white70 : Colors.grey.shade700;
  }

  @override
  void initState() {
    super.initState();
    _fetchSupportRequests();
  }

  // =========================================================
  // FETCH SUPPORT REQUESTS
  // =========================================================

  Future<void> _fetchSupportRequests() async {
    if (_isLoading || _isUpdatingStatus) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final requests = await AdminSupportService.fetchTickets();
      if (mounted) setState(() => _requests = requests);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _cleanError(error));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  IconData _roleIcon(String role) => switch (role) {
    'Farmer' => Icons.agriculture_rounded,
    'Buyer' => Icons.shopping_bag_rounded,
    _ => Icons.person_rounded,
  };

  String _formatDate(String? value) {
    if (value == null || value.isEmpty) {
      return '-';
    }

    final date = DateTime.tryParse(value);

    if (date == null) {
      return value;
    }

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();

    return '$day/$month/$year';
  }

  String _cleanError(Object error) {
    if (error is FormatException) {
      return 'Invalid support response. Refresh and try again.';
    }
    if (error is ApiException &&
        error.message.trim().isNotEmpty &&
        !error.message.trimLeft().startsWith('<')) {
      return error.message;
    }
    return 'Unable to reach support. Please try again.';
  }

  // =========================================================
  // FILTER
  // =========================================================

  List<AdminSupportTicket> get _filteredRequests {
    if (_selectedFilter == 'All') {
      return _requests;
    }

    return _requests.where((request) {
      return request.status.label == _selectedFilter;
    }).toList();
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: isDark ? darkBackground : lightBackground,

      appBar: AppBar(
        backgroundColor: isDark ? darkCard : darkGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Customer Support',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),

      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildFilters(),

            Expanded(child: _buildRequestsList()),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _buildHeader() {
    final pendingCount = _requests
        .where((request) => request.status == TicketStatus.pending)
        .length;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(18, 18, 18, 12),
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: isDark ? darkCard : Colors.white,

        borderRadius: BorderRadius.circular(22),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),

      child: Row(
        children: [
          Container(
            height: 54,
            width: 54,

            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF263B31) : const Color(0xFFE8F5EE),

              borderRadius: BorderRadius.circular(16),
            ),

            child: Icon(
              Icons.support_agent_rounded,
              color: isDark ? lightGreen : darkGreen,
              size: 30,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Support Requests',

                  style: TextStyle(
                    color: primaryText,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  _isLoading
                      ? 'Loading requests…'
                      : _errorMessage != null
                      ? 'Pending count unavailable'
                      : '$pendingCount pending request'
                            '${pendingCount == 1 ? '' : 's'}',

                  style: TextStyle(
                    color: secondaryText,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // FILTERS
  // =========================================================

  Widget _buildFilters() {
    final filters = [
      'All',
      ...TicketStatus.values.map((status) => status.label),
    ];

    return SizedBox(
      height: 52,

      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 18),

        scrollDirection: Axis.horizontal,

        itemCount: filters.length,

        separatorBuilder: (_, __) => const SizedBox(width: 8),

        itemBuilder: (context, index) {
          final filter = filters[index];

          final selected = _selectedFilter == filter;

          return ChoiceChip(
            label: Text(filter),

            selected: selected,

            onSelected: (_) {
              setState(() {
                _selectedFilter = filter;
              });
            },

            selectedColor: isDark ? lightGreen : darkGreen,

            backgroundColor: isDark ? darkCard : Colors.white,

            labelStyle: TextStyle(
              color: selected
                  ? (isDark ? darkGreen : Colors.white)
                  : primaryText,

              fontWeight: FontWeight.w700,
            ),

            side: BorderSide(
              color: isDark ? Colors.white12 : Colors.grey.shade300,
            ),
          );
        },
      ),
    );
  }

  // =========================================================
  // REQUEST LIST
  // =========================================================

  Widget _buildRequestsList() {
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: darkGreen));
    }

    final requests = _filteredRequests;
    final failed = _errorMessage != null;
    if (failed || requests.isEmpty) {
      return RefreshIndicator(
        onRefresh: _fetchSupportRequests,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      failed
                          ? Icons.error_outline_rounded
                          : Icons.inbox_outlined,
                      size: failed ? 64 : 70,
                      color: failed
                          ? Colors.red.shade400
                          : isDark
                          ? Colors.white38
                          : Colors.grey.shade400,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      failed
                          ? 'Failed to load support requests'
                          : 'No support requests',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: primaryText,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _errorMessage ??
                          'There are no requests in this category.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: secondaryText),
                    ),
                    if (failed) ...[
                      const SizedBox(height: 18),
                      OutlinedButton(
                        onPressed: _fetchSupportRequests,
                        child: const Text('Retry'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchSupportRequests,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),

        itemCount: requests.length,

        itemBuilder: (context, index) {
          final request = requests[index];

          return _buildRequestCard(request);
        },
      ),
    );
  }

  // =========================================================
  // REQUEST CARD
  // =========================================================

  Widget _buildRequestCard(AdminSupportTicket request) {
    final role = request.role;
    final status = request.status.label;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),

      decoration: BoxDecoration(
        color: isDark ? darkCard : Colors.white,

        borderRadius: BorderRadius.circular(20),

        border: Border.all(
          color: isDark ? Colors.white10 : const Color(0xFFE3EBE6),
        ),

        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),

      child: InkWell(
        borderRadius: BorderRadius.circular(20),

        onTap: () {
          _showRequestDetails(request);
        },

        child: Padding(
          padding: const EdgeInsets.all(17),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Row(
                children: [
                  Container(
                    height: 46,
                    width: 46,

                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF263B31)
                          : const Color(0xFFE8F5EE),

                      borderRadius: BorderRadius.circular(14),
                    ),

                    child: Icon(
                      _roleIcon(role),

                      color: isDark ? lightGreen : darkGreen,
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        Text(
                          request.name,

                          style: TextStyle(
                            color: primaryText,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),

                        const SizedBox(height: 3),

                        Text(
                          role,

                          style: TextStyle(
                            color: secondaryText,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  _buildStatusChip(status),
                ],
              ),

              const SizedBox(height: 15),

              Text(
                request.message,

                maxLines: 3,

                overflow: TextOverflow.ellipsis,

                style: TextStyle(
                  color: primaryText,
                  fontSize: 14.5,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                ),
              ),

              const SizedBox(height: 14),

              Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: secondaryText,
                  ),

                  const SizedBox(width: 6),

                  Text(
                    _formatDate(request.createdAt),

                    style: TextStyle(
                      color: secondaryText,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const Spacer(),

                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: secondaryText,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // STATUS CHIP
  // =========================================================

  Widget _buildStatusChip(String status) {
    Color background;
    Color foreground;

    switch (status) {
      case 'Resolved':
        background = Colors.green.withValues(alpha: 0.12);

        foreground = Colors.green.shade700;
        break;

      case 'In Progress':
        background = Colors.orange.withValues(alpha: 0.12);

        foreground = Colors.orange.shade800;
        break;

      default:
        background = Colors.red.withValues(alpha: 0.10);

        foreground = Colors.red.shade700;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),

      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),

      child: Text(
        status,

        style: TextStyle(
          color: foreground,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  // =========================================================
  // REQUEST DETAILS
  // =========================================================

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void _showRequestDetails(AdminSupportTicket request) {
    if (_isUpdatingStatus || _isLoading) return;
    var selectedStatus = request.status;
    String? updateError;

    showModalBottomSheet<void>(
      context: context,

      isScrollControlled: true,

      backgroundColor: Colors.transparent,

      builder: (sheetContext) {
        // A modal route outlives its page if M-12 revokes admin access.
        if (sheetContext.watch<AuthProvider?>()?.canAccessAdmin == false) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (sheetContext.mounted &&
                ModalRoute.of(sheetContext)!.isCurrent) {
              Navigator.pop(sheetContext);
            }
          });
          return const SizedBox.shrink();
        }
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> submitStatus() async {
              if (_isUpdatingStatus) return;
              setSheetState(() {
                _isUpdatingStatus = true;
                updateError = null;
              });
              try {
                final updated = await AdminSupportService.updateStatus(
                  request.id,
                  selectedStatus,
                );
                if (!mounted) return;
                setState(() {
                  final index = _requests.indexOf(request);
                  _requests[index] = updated;
                });
              } catch (error) {
                if (!mounted) return;
                final message =
                    'Failed to update status: ${_cleanError(error)}';
                if (context.mounted) {
                  setSheetState(() => updateError = message);
                } else {
                  _showMessage(message);
                }
                return;
              } finally {
                _isUpdatingStatus = false;
              }
              if (sheetContext.mounted &&
                  ModalRoute.of(sheetContext)!.isCurrent) {
                Navigator.pop(sheetContext);
              }
              _showMessage('Support request status updated.');
            }

            return Container(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                24 + MediaQuery.viewInsetsOf(context).bottom,
              ),

              decoration: BoxDecoration(
                color: isDark ? darkCard : Colors.white,

                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),

              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Center(
                      child: Container(
                        height: 5,
                        width: 45,

                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,

                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    // USER
                    Row(
                      children: [
                        Container(
                          height: 48,
                          width: 48,

                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF263B31)
                                : const Color(0xFFE8F5EE),

                            borderRadius: BorderRadius.circular(14),
                          ),

                          child: Icon(
                            _roleIcon(request.role),

                            color: isDark ? lightGreen : darkGreen,
                          ),
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,

                            children: [
                              Text(
                                request.name,

                                style: TextStyle(
                                  color: primaryText,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),

                              const SizedBox(height: 3),

                              Text(
                                request.role,

                                style: TextStyle(
                                  color: secondaryText,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // REQUEST
                    Text(
                      'Request',

                      style: TextStyle(
                        color: primaryText,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Container(
                      width: double.infinity,

                      padding: const EdgeInsets.all(16),

                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1D3027)
                            : const Color(0xFFF4F8F5),

                        borderRadius: BorderRadius.circular(16),
                      ),

                      child: Text(
                        request.message,

                        style: TextStyle(
                          color: primaryText,
                          height: 1.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),

                    // STATUS
                    Text(
                      'Status',

                      style: TextStyle(
                        color: primaryText,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    const SizedBox(height: 10),

                    DropdownButtonFormField<TicketStatus>(
                      initialValue: selectedStatus,
                      decoration: InputDecoration(
                        filled: true,

                        fillColor: isDark
                            ? const Color(0xFF1D3027)
                            : const Color(0xFFF4F8F5),

                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),

                      items: [
                        for (final status in TicketStatus.values)
                          DropdownMenuItem(
                            value: status,
                            child: Text(status.label),
                          ),
                      ],
                      onChanged: _isUpdatingStatus
                          ? null
                          : (value) {
                              if (value == null) return;
                              setSheetState(() {
                                selectedStatus = value;
                                updateError = null;
                              });
                            },
                    ),
                    if (updateError != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        updateError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),

                    // UPDATE BUTTON
                    SizedBox(
                      width: double.infinity,

                      height: 52,

                      child: ElevatedButton(
                        onPressed: _isUpdatingStatus ? null : submitStatus,

                        style: ElevatedButton.styleFrom(
                          backgroundColor: darkGreen,

                          foregroundColor: Colors.white,

                          disabledBackgroundColor: darkGreen.withValues(
                            alpha: 0.5,
                          ),

                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),

                        child: _isUpdatingStatus
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Update Status',

                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
