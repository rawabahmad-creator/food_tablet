import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

class ApiService {
  late final Dio _dio;

  static const String _apiKey = 'IsphESTrtKNuQcGZfj4eL8O7wgUXFkYxAlHz6qCW';
  static const String _prefKey = 'server_url';

  ApiService(String baseUrl) {
    _dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {
        'X-Api-Key': _apiKey,
        'Content-Type': 'application/json',
      },
    ));
  }

  /// Load saved URL or detect from browser. Returns null if not set (first launch on mobile).
  static Future<String?> loadSavedUrl() async {
    if (kIsWeb) {
      final uri = Uri.base;
      final port = uri.hasPort ? ':${uri.port}' : '';
      return '${uri.scheme}://${uri.host}$port';
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefKey);
  }

  /// Save the server URL persistently.
  static Future<void> saveUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, url);
  }

  String get baseUrl => _dio.options.baseUrl;

  void updateBaseUrl(String url) {
    _dio.options.baseUrl = url;
  }

  // ─── Auth ───
  Future<User?> login(String username, String password) async {
    try {
      final response = await _dio.post('/api/auth/login', data: {
        'username': username,
        'password': password,
      });
      return User.fromJson(response.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) return null;
      rethrow;
    }
  }

  Future<List<String>> getUsernames() async {
    final response = await _dio.get('/api/auth/usernames');
    return (response.data as List).map((e) => e.toString()).toList();
  }

  Future<List<Map<String, dynamic>>> getAllSecurityQuestions() async {
    final response = await _dio.get('/api/auth/security-questions');
    return (response.data as List).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<List<Map<String, dynamic>>> getSecurityQuestions(String username) async {
    final response = await _dio.get('/api/auth/security-questions/$username');
    return (response.data as List).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> verifySecurity(String username, int questionId, String answer) async {
    final response = await _dio.post('/api/auth/verify-security', data: {
      'username': username,
      'questionId': questionId,
      'answer': answer,
    });
    return Map<String, dynamic>.from(response.data);
  }

  // ─── Tables ───
  Future<List<RestaurantTable>> getTables() async {
    final response = await _dio.get('/api/tables');
    return (response.data as List)
        .map((e) => RestaurantTable.fromJson(e))
        .toList();
  }

  Future<List<TableLocation>> getLocations() async {
    final response = await _dio.get('/api/tables/locations');
    return (response.data as List)
        .map((e) => TableLocation.fromJson(e))
        .toList();
  }

  // ─── Menu ───
  Future<List<Category>> getCategories() async {
    final response = await _dio.get('/api/menu/categories');
    return (response.data as List)
        .map((e) => Category.fromJson(e))
        .toList();
  }

  Future<List<MenuItem>> getMenuItems({int? categoryId}) async {
    final response = await _dio.get('/api/menu/items',
        queryParameters: categoryId != null ? {'categoryId': categoryId} : null);
    return (response.data as List)
        .map((e) => MenuItem.fromJson(e))
        .toList();
  }

  Future<Map<String, dynamic>> watchMenu(String? hash) async {
    final response = await _dio.get('/api/menu/watch',
        queryParameters: hash != null ? {'hash': hash} : null,
        options: Options(receiveTimeout: const Duration(seconds: 40)));
    return Map<String, dynamic>.from(response.data);
  }

  Future<List<Side>> getSides({int? categoryId}) async {
    final response = await _dio.get('/api/menu/sides',
        queryParameters: categoryId != null ? {'categoryId': categoryId} : null);
    return (response.data as List).map((e) => Side.fromJson(e)).toList();
  }

  Future<List<Note>> getNotes({int? categoryId}) async {
    final response = await _dio.get('/api/menu/notes',
        queryParameters: categoryId != null ? {'categoryId': categoryId} : null);
    return (response.data as List).map((e) => Note.fromJson(e)).toList();
  }

  // ─── Orders ───
  Future<Map<String, dynamic>> watchOrder(int tableId, String? lastModified) async {
    final response = await _dio.get('/api/orders/table/$tableId/watch',
        queryParameters: lastModified != null ? {'lastModified': lastModified} : null,
        options: Options(receiveTimeout: const Duration(seconds: 40)));
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> watchTables(String? hash) async {
    final response = await _dio.get('/api/tables/watch',
        queryParameters: hash != null ? {'hash': hash} : null,
        options: Options(receiveTimeout: const Duration(seconds: 40)));
    return Map<String, dynamic>.from(response.data);
  }

  Future<TemporaryOrder?> getOrderForTable(int tableId) async {
    final response = await _dio.get('/api/orders/table/$tableId');
    if (response.data['exists'] == false) return null;
    return TemporaryOrder.fromJson(response.data['order']);
  }

  Future<int> createOrder(int tableId, int userId) async {
    final response = await _dio.post('/api/orders/table/$tableId',
        queryParameters: {'userId': userId});
    return response.data['tempOrderId'];
  }

  Future<OrderItem> addItemToOrder(int orderId, int itemId,
      {double quantity = 1, int groupNumber = 1, String? notes, List<Map<String, dynamic>>? sides}) async {
    final response = await _dio.post('/api/orders/$orderId/items', data: {
      'itemID': itemId,
      'quantity': quantity,
      'groupNumber': groupNumber,
      'notes': notes,
      'sides': sides,
    });
    return OrderItem.fromJson(response.data);
  }

  Future<void> updateItemQuantity(int detailId, double quantity) async {
    await _dio.put('/api/orders/items/$detailId/quantity',
        data: {'quantity': quantity});
  }

  Future<void> removeItem(int detailId) async {
    await _dio.delete('/api/orders/items/$detailId');
  }

  Future<void> cancelSentItem(int detailId, int tableId, int userId) async {
    await _dio.delete('/api/orders/items/$detailId/cancel',
        queryParameters: {'tableId': tableId, 'userId': userId});
  }

  Future<void> updateItemStatus(int detailId, bool sent) async {
    await _dio.put('/api/orders/items/$detailId/status', data: sent);
  }

  Future<Map<String, dynamic>> sendToKitchen(int orderId, String staffName, {bool isTakeAway = false}) async {
    final response = await _dio.post('/api/orders/$orderId/send-to-kitchen',
        data: {'staffName': staffName, 'isTakeAway': isTakeAway},
        options: Options(receiveTimeout: const Duration(seconds: 60)));
    return Map<String, dynamic>.from(response.data);
  }

  Future<void> replaceSides(int detailId, List<Map<String, dynamic>> sides) async {
    await _dio.put('/api/orders/items/$detailId/sides', data: sides);
  }

  Future<void> updateItemGroup(int detailId, int groupNumber) async {
    await _dio.put('/api/orders/items/$detailId/group',
        data: {'groupNumber': groupNumber});
  }

  Future<void> updateItemNotes(int detailId, String? notes) async {
    await _dio.put('/api/orders/items/$detailId/notes', data: {'notes': notes});
  }

  Future<void> deleteOrder(int orderId) async {
    await _dio.delete('/api/orders/$orderId');
  }

  // ─── Table Status ───
  Future<void> updateTableStatus(int tableId, String status) async {
    await _dio.put('/api/tables/$tableId/status', data: '"$status"',
        options: Options(contentType: 'application/json'));
  }

  // ─── Table Transfer ───
  Future<void> transferTable(int sourceTableId, int destinationTableId) async {
    await _dio.post('/api/tables/transfer', data: {
      'sourceTableId': sourceTableId,
      'destinationTableId': destinationTableId,
    });
  }

  // ─── Move Item to Table ───
  Future<void> moveItemToTable(int detailId, int targetTableId, double quantity, int userId) async {
    await _dio.post('/api/orders/items/$detailId/move-to-table', data: {
      'targetTableId': targetTableId,
      'quantity': quantity,
      'userId': userId,
    });
  }

  // ─── Settings ───
  Future<Map<String, dynamic>> getSettings() async {
    final response = await _dio.get('/api/settings');
    return {
      'showAllItems': response.data['showAllItems'] == true,
      'enableGroupOrdering': response.data['enableGroupOrdering'] == true,
      'businessDayEndHour': response.data['businessDayEndHour'] ?? 0,
      'enableTabletInvoice': response.data['enableTabletInvoice'] == true,
    };
  }

  // ─── Print Invoice ───
  Future<Map<String, dynamic>> printInvoice(int tableId) async {
    final response = await _dio.post('/api/orders/print-invoice/$tableId');
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> getTableRates(int tableId) async {
    final response = await _dio.get('/api/tables/$tableId/rates');
    return Map<String, dynamic>.from(response.data);
  }

  // ─── Payment ───
  Future<Map<String, dynamic>> processSale({
    required int tableId,
    required int tempOrderId,
    required int userId,
    required double totalAmount,
    String paymentMethod = 'CASH',
    int? accountId,
  }) async {
    final response = await _dio.post('/api/payments/process', data: {
      'tableID': tableId,
      'tempOrderID': tempOrderId,
      'userID': userId,
      'totalAmount': totalAmount,
      'paymentMethod': paymentMethod,
      'accountID': accountId,
    });
    return response.data;
  }

}
