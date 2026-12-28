import 'package:flutter/material.dart';

import '../models/inquiry_model.dart';
import '../models/order_model.dart';
import '../services/api_service.dart';
import '../services/inquiry_service.dart';

class InquiryProvider extends ChangeNotifier {
  static const acceptanceUnconfirmedMessage =
      'Could not confirm inquiry acceptance. Refresh inquiries before trying again.';

  String _selectedFilter = "Pending";

  bool _isLoading = false;
  int _loadVersion = 0;
  bool _isActionLoading = false;
  String? _errorMessage;

  final List<InquiryModel> _inquiries = [];

  String get selectedFilter => _selectedFilter;
  bool get isLoading => _isLoading;
  bool get isActionLoading => _isActionLoading;
  String? get errorMessage => _errorMessage;

  List<InquiryModel> get allInquiries {
    return List.unmodifiable(_inquiries);
  }

  List<InquiryModel> get filteredInquiries {
    if (_selectedFilter == "Active") {
      return _inquiries.where((item) {
        final status = item.status.trim().toLowerCase();

        return status == "active" || status == "accepted";
      }).toList();
    }

    if (_selectedFilter == "History") {
      return _inquiries.where((item) {
        final status = item.status.trim().toLowerCase();

        return status == "history" ||
            status == "rejected" ||
            status == "completed";
      }).toList();
    }

    return _inquiries.where((item) {
      return item.status.trim().toLowerCase() == "pending";
    }).toList();
  }

  InquiryModel? getInquiryById(String id) {
    try {
      return _inquiries.firstWhere((item) => item.id == id);
    } catch (_) {
      return null;
    }
  }

  void changeFilter(String filter) {
    if (_selectedFilter == filter) return;

    _selectedFilter = filter;
    notifyListeners();
  }

  Future<void> syncOrder(OrderModel order) async {
    final index = _inquiries.indexWhere(
      (item) =>
          item.id == order.inquiryId &&
          (item.orderId == null || item.orderId.toString() == order.id),
    );
    if (index >= 0 && order.inquiryStatus.isNotEmpty) {
      _inquiries[index] = _inquiries[index].copyWith(
        status: order.inquiryStatus,
        orderId: int.tryParse(order.id),
      );
    }
    await fetchFarmerInquiries();
  }

  Future<void> fetchFarmerInquiries() async {
    final version = ++_loadVersion;

    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      final response = await InquiryService.fetchInquiries().timeout(
        const Duration(seconds: 35),
      );
      if (version != _loadVersion) return;

      final loadedInquiries = response
          .whereType<Map>()
          .map((item) => InquiryModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();

      _inquiries
        ..clear()
        ..addAll(loadedInquiries);
    } catch (error) {
      if (version != _loadVersion) return;
      _errorMessage = "Unable to load inquiries: ${_cleanError(error)}";
    } finally {
      if (version == _loadVersion) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<int?> acceptInquiry(String id) async {
    if (_isActionLoading) return null;
    final current = getInquiryById(id);
    if (current != null && current.status.trim().toLowerCase() != 'pending') {
      _errorMessage =
          'Unable to accept inquiry: Only pending inquiries can be accepted.';
      notifyListeners();
      return null;
    }

    try {
      _isActionLoading = true;
      _errorMessage = null;
      notifyListeners();

      final response = await InquiryService.acceptInquiry(id);
      final responseData = response["data"];
      final linkedOrderId = responseData is Map
          ? _parseNullableInt(responseData['order_id'])
          : null;
      final orderId = _parseNullableInt(response['order_id']) ?? linkedOrderId;
      if (orderId == null ||
          orderId <= 0 ||
          (linkedOrderId != null && linkedOrderId != orderId)) {
        throw const FormatException('Invalid acceptance confirmation.');
      }

      _applyInquiryResponse(id, responseData, 'accepted');

      return orderId;
    } on ApiException catch (error) {
      _errorMessage = error.statusCode >= 500
          ? acceptanceUnconfirmedMessage
          : 'Unable to accept inquiry: ${error.message}';
    } catch (_) {
      _errorMessage = acceptanceUnconfirmedMessage;
    } finally {
      _isActionLoading = false;
      notifyListeners();
    }

    return null;
  }

  Future<void> rejectInquiry(String id) async {
    if (_isActionLoading) return;

    try {
      _isActionLoading = true;
      _errorMessage = null;
      notifyListeners();

      final response = await InquiryService.rejectInquiry(id);
      _applyInquiryResponse(id, response["data"], 'rejected');
    } catch (error) {
      _errorMessage = "Unable to reject inquiry: ${_cleanError(error)}";
    } finally {
      _isActionLoading = false;
      notifyListeners();
    }
  }

  void _applyInquiryResponse(String id, dynamic data, String status) {
    if (data is! Map ||
        data['id']?.toString() != id ||
        data['status'] != status) {
      throw Exception('Invalid inquiry response received.');
    }
    final updated = InquiryModel.fromJson(Map<String, dynamic>.from(data));
    final index = _inquiries.indexWhere((item) => item.id == id);
    if (index >= 0) _inquiries[index] = updated;
    // Discard any list response that started while this inquiry was pending.
    _loadVersion++;
    _isLoading = false;
  }

  void clearError() {
    if (_errorMessage == null) return;

    _errorMessage = null;
    notifyListeners();
  }

  String _cleanError(Object error) {
    return error.toString().replaceFirst("Exception: ", "").trim();
  }

  int? _parseNullableInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '');
  }
}
