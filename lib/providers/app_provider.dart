import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';

class AppProvider extends ChangeNotifier {
  late final ApiService _api;

  AppProvider(String serverUrl) {
    _api = ApiService(serverUrl.isNotEmpty ? serverUrl : 'http://localhost:5000');
  }

  User? _currentUser;
  List<RestaurantTable> _tables = [];
  List<TableLocation> _locations = [];
  List<Category> _categories = [];
  List<MenuItem> _menuItems = [];
  TemporaryOrder? _currentOrder;
  int? _selectedTableId;
  int? _selectedCategoryId;
  bool _showAllItems = true;
  bool _enableGroupOrdering = false;
  bool _enableTabletInvoice = false;
  int _businessDayEndHour = 0;
  double _taxRate = 0.0;
  double _serviceChargeRate = 0.0;
  bool _isLoading = false;
  String? _error;
  String _searchQuery = '';
  String? _lastModified; // For efficient order change detection
  String? _tablesHash; // For efficient table status change detection
  String? _menuHash; // For efficient menu change detection
  bool _isWatchingOrder = false;
  bool _isWatchingTables = false;
  bool _isWatchingMenu = false;
  bool _isConnected = true;

  User? get currentUser => _currentUser;
  // Exclude virtual tables (Direct Sell & Delivery) — same as WPF
  static const _virtualTableNames = {'__DELIVERY__', 'فرۆشتنی ڕاستەوخۆ'};
  List<RestaurantTable> get tables =>
      _tables.where((t) => !_virtualTableNames.contains(t.tableName)).toList();
  List<TableLocation> get locations => _locations;
  List<Category> get categories => _categories;
  List<MenuItem> get menuItems => _menuItems;
  String get searchQuery => _searchQuery;

  List<MenuItem> get filteredMenuItems {
    // When searching — ignore category filter, search ALL items
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      return _menuItems.where((m) => m.name.toLowerCase().contains(q)).toList();
    }
    // No search — filter by selected category as normal
    return _selectedCategoryId == null
        ? _menuItems
        : _menuItems.where((m) => m.categoryId == _selectedCategoryId).toList();
  }

  void setSearchQuery(String query) {
    _searchQuery = query.trim();
    // When user starts typing, deselect category so search clearly spans ALL items
    if (_searchQuery.isNotEmpty) {
      _selectedCategoryId = null;
    }
    notifyListeners();
  }

  void clearSearch() {
    _searchQuery = '';
    notifyListeners();
  }
  TemporaryOrder? get currentOrder => _currentOrder;
  int? get selectedTableId => _selectedTableId;
  int? get selectedCategoryId => _selectedCategoryId;
  bool get showAllItems => _showAllItems;
  bool get enableGroupOrdering => _enableGroupOrdering;
  bool get enableTabletInvoice => _enableTabletInvoice;
  int get businessDayEndHour => _businessDayEndHour;
  double get taxRate => _taxRate;
  double get serviceChargeRate => _serviceChargeRate;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isConnected => _isConnected;
  ApiService get api => _api;

  /// Returns the "business date" — same logic as WPF BusinessDayHelper.
  /// If current hour < businessDayEndHour, still counts as yesterday's business day.
  DateTime getBusinessDate([DateTime? dateTime]) {
    final dt = dateTime ?? DateTime.now();
    if (_businessDayEndHour > 0 && dt.hour < _businessDayEndHour) {
      return DateTime(dt.year, dt.month, dt.day).subtract(const Duration(days: 1));
    }
    return DateTime(dt.year, dt.month, dt.day);
  }

  void updateServerUrl(String url) {
    _api.updateBaseUrl(url);
  }

  // Returns true only for real network failures (not normal long-poll timeouts)
  bool _isRealConnectionError(Object e) {
    if (e is DioException) {
      return e.type == DioExceptionType.connectionError ||
             e.type == DioExceptionType.connectionTimeout;
    }
    return false;
  }

  // ─── Auto-login credentials ───
  static const String _prefUsername = 'saved_username';
  static const String _prefPassword = 'saved_password';

  static Future<Map<String, String>?> loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final username = prefs.getString(_prefUsername);
    final password = prefs.getString(_prefPassword);
    if (username != null && password != null && username.isNotEmpty) {
      return {'username': username, 'password': password};
    }
    return null;
  }

  Future<void> _saveCredentials(String username, String password) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUsername, username);
    await prefs.setString(_prefPassword, password);
  }

  Future<void> clearSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUsername);
    await prefs.remove(_prefPassword);
  }

  // ─── Auth ───
  Future<bool> login(String username, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _currentUser = await _api.login(username, password);
      if (_currentUser != null) {
        await _saveCredentials(username, password);
      }
      _isLoading = false;
      notifyListeners();
      return _currentUser != null;
    } catch (e) {
      _error = 'Connection error: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  void logout() {
    clearSavedCredentials();
    _currentUser = null;
    _currentOrder = null;
    _selectedTableId = null;
    _tables = [];
    _tablesHash = null;
    NotificationService.cancel(NotificationService.connectionId);
    notifyListeners();
  }

  // ─── System notifications ───
  // Tables this device changed recently → don't notify about our own change.
  final Map<int, DateTime> _ownChanges = {};

  void _markOwn(int? tableId) {
    if (tableId == null) return;
    _ownChanges[tableId] = DateTime.now().add(const Duration(seconds: 10));
  }

  bool _isOwn(int tableId) {
    final until = _ownChanges[tableId];
    return until != null && DateTime.now().isBefore(until);
  }

  void _setConnected(bool value) {
    if (_isConnected == value) return;
    _isConnected = value;
    if (_currentUser == null) return;
    if (value) {
      NotificationService.cancel(NotificationService.connectionId);
    } else {
      NotificationService.show(NotificationService.connectionId,
          'پەیوەندی نەما', 'پەیوەندی بە سێرڤەرەوە نەما — چاوەڕوانبە...');
    }
  }

  static String _statusKey(RestaurantTable t) {
    if (t.tableStatus == 'InvoicePrinted') return 'printed';
    if (t.tableStatus == 'InvoiceChanged') return 'changed';
    if (!t.hasActiveOrder && t.tableStatus == 'Reserved') return 'reserved';
    if (t.hasActiveOrder || t.tableStatus == 'Occupied') return 'occupied';
    return 'free';
  }

  void _notifyTableChanges(List<RestaurantTable> before, List<RestaurantTable> after) {
    if (before.isEmpty || _currentUser == null) return;
    final old = {for (final t in before) t.tableId: _statusKey(t)};
    for (final t in after) {
      final was = old[t.tableId];
      final now = _statusKey(t);
      if (was == null || was == now || _isOwn(t.tableId)) continue;
      if (_virtualTableNames.contains(t.tableName)) continue;
      final name = t.tableName.contains('مێز') ? t.tableName : 'مێزی ${t.tableName}';
      String? body;
      if (now == 'printed') {
        body = 'پسووڵەی $name چاپکرا';
      } else if (now == 'changed') {
        body = 'پسووڵەی $name گۆڕدرا';
      } else if (now == 'reserved') {
        body = '$name تەرخانکرا';
      } else if (now == 'free' && was != 'reserved') {
        body = '$name ئێستا بەردەستە';
      }
      if (body != null) {
        NotificationService.show(NotificationService.tableId(t.tableId),
            'سیستەمی چێشتخانە', body);
      }
    }
  }

  // ─── Tables ───
  Future<void> loadTables() async {
    try {
      final previous = _tables;
      _tables = await _api.getTables();
      _locations = await _api.getLocations();
      _notifyTableChanges(previous, _tables);
      if (!_isConnected) {
        _setConnected(true);
      }
      notifyListeners();
    } catch (e) {
      _error = 'Failed to load tables: $e';
      notifyListeners();
    }
  }

  void selectTable(int tableId) {
    _selectedTableId = tableId;
    _selectedCategoryId = null; // Reset so loadMenu sets default based on show_all_items
    notifyListeners();
  }

  // ─── Reserve / Unreserve Table ───
  Future<bool> reserveTable(int tableId) async {
    try {
      _markOwn(tableId);
      await _api.updateTableStatus(tableId, 'Reserved');
      await loadTables();
      return true;
    } catch (e) {
      _error = 'Failed to reserve table: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> unreserveTable(int tableId) async {
    try {
      _markOwn(tableId);
      await _api.updateTableStatus(tableId, 'Available');
      await loadTables();
      return true;
    } catch (e) {
      _error = 'Failed to cancel reservation: $e';
      notifyListeners();
      return false;
    }
  }

  // ─── Table Transfer ───
  Future<bool> transferTable(int sourceTableId, int destinationTableId) async {
    try {
      _markOwn(sourceTableId); _markOwn(destinationTableId);
      await _api.transferTable(sourceTableId, destinationTableId);
      await loadTables();
      return true;
    } catch (e) {
      _error = 'Failed to transfer table: $e';
      notifyListeners();
      return false;
    }
  }

  // ─── Menu ───
  Future<void> loadMenu() async {
    try {
      _categories = await _api.getCategories();
      _menuItems = await _api.getMenuItems();
      final settings = await _api.getSettings();
      _showAllItems = (settings['showAllItems'] as bool?) ?? true;
      _enableGroupOrdering = (settings['enableGroupOrdering'] as bool?) ?? false;
      _enableTabletInvoice = (settings['enableTabletInvoice'] as bool?) ?? false;
      _businessDayEndHour = (settings['businessDayEndHour'] as int?) ?? 0;
      // Set default category based on show_all_items setting (same as WPF)
      if (_selectedCategoryId == null) {
        if (_showAllItems) {
          _selectedCategoryId = null; // "All"
        } else if (_categories.isNotEmpty) {
          _selectedCategoryId = _categories.first.id;
        }
      }
      notifyListeners();
    } catch (e) {
      _error = 'Failed to load menu: $e';
      notifyListeners();
    }
  }

  void selectCategory(int? categoryId) {
    _selectedCategoryId = categoryId;
    notifyListeners();
  }

  // ─── Orders ───
  Future<void> loadOrderForTable(int tableId) async {
    _isLoading = true;
    notifyListeners();

    try {
      _currentOrder = await _api.getOrderForTable(tableId);
      // Capture lastModified for long-poll watch
      try {
        final watch = await _api.watchOrder(tableId, null);
        _lastModified = watch['lastModified'];
      } catch (_) {}
      // Load tax/service rates for this table (API returns % e.g. 10.0 = 10%)
      try {
        final rates = await _api.getTableRates(tableId);
        _taxRate = ((rates['taxRate'] as num?)?.toDouble() ?? 0.0) / 100.0;
        _serviceChargeRate = ((rates['serviceChargeRate'] as num?)?.toDouble() ?? 0.0) / 100.0;
      } catch (_) {}
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _error = 'Failed to load order: $e';
      notifyListeners();
    }
  }

  // Long-poll order watch — holds connection until data changes, then reloads
  // Call once; it loops automatically until stopWatchingOrder() is called.
  void startWatchingOrder(int tableId) {
    if (_isWatchingOrder) return;
    _isWatchingOrder = true;
    _watchOrderLoop(tableId);
  }

  void stopWatchingOrder() {
    _isWatchingOrder = false;
  }

  Future<void> _watchOrderLoop(int tableId) async {
    while (_isWatchingOrder && _selectedTableId == tableId) {
      try {
        final sentModified = _lastModified;
        final result = await _api.watchOrder(tableId, sentModified);

        if (!_isWatchingOrder || _selectedTableId != tableId) break;

        // Came back online
        if (!_isConnected) {
          _setConnected(true);
          _currentOrder = await _api.getOrderForTable(tableId);
          notifyListeners();
        }

        if (result['changed'] == true) {
          if (_lastModified != sentModified) continue;

          if (result['exists'] == false) {
            _currentOrder = null;
            _lastModified = null;
            notifyListeners();
          } else {
            _lastModified = result['lastModified'];
            _currentOrder = await _api.getOrderForTable(tableId);
            notifyListeners();
          }
        }
      } catch (e) {
        if (_isWatchingOrder) {
          if (_isRealConnectionError(e) && _isConnected) {
            _setConnected(false);
            notifyListeners();
          }
          await Future.delayed(const Duration(seconds: 3));
        }
      }
    }
  }

  // Long-poll table status watch
  void startWatchingTables() {
    if (_isWatchingTables) return;
    _isWatchingTables = true;
    _watchTablesLoop();
  }

  void stopWatchingTables() {
    _isWatchingTables = false;
  }

  Future<void> _watchTablesLoop() async {
    while (_isWatchingTables) {
      try {
        final result = await _api.watchTables(_tablesHash);

        if (!_isWatchingTables) break;

        // Came back online — reload tables immediately
        if (!_isConnected) {
          _setConnected(true);
          await loadTables();
          notifyListeners();
        }

        if (result['changed'] == true) {
          _tablesHash = result['hash'];
          await loadTables();
        }
      } catch (e) {
        if (_isWatchingTables) {
          if (_isRealConnectionError(e) && _isConnected) {
            _setConnected(false);
            notifyListeners();
          }
          await Future.delayed(const Duration(seconds: 3));
        }
      }
    }
  }

  // Long-poll menu watch — detects changes in categories, items, sides, notes
  void startWatchingMenu() {
    if (_isWatchingMenu) return;
    _isWatchingMenu = true;
    _watchMenuLoop();
  }

  void stopWatchingMenu() {
    _isWatchingMenu = false;
  }

  Future<void> _watchMenuLoop() async {
    while (_isWatchingMenu) {
      try {
        final result = await _api.watchMenu(_menuHash);

        if (!_isWatchingMenu) break;

        // Came back online
        if (!_isConnected) {
          _setConnected(true);
          notifyListeners();
        }

        if (result['changed'] == true) {
          _menuHash = result['hash'];
          final prevCategoryId = _selectedCategoryId;
          _categories = await _api.getCategories();
          _menuItems = await _api.getMenuItems();
          if (prevCategoryId != null &&
              _categories.any((c) => c.id == prevCategoryId)) {
            _selectedCategoryId = prevCategoryId;
          }
          notifyListeners();
        }
      } catch (e) {
        if (_isWatchingMenu) {
          if (_isRealConnectionError(e) && _isConnected) {
            _setConnected(false);
            notifyListeners();
          }
          await Future.delayed(const Duration(seconds: 3));
        }
      }
    }
  }

  Future<void> createOrLoadOrder(int tableId) async {
    _isLoading = true;
    notifyListeners();

    try {
      // Create order if not exists
      _markOwn(tableId);
      await _api.createOrder(tableId, _currentUser!.userId);
      // Load the full order
      _currentOrder = await _api.getOrderForTable(tableId);
      try {
        final watch = await _api.watchOrder(tableId, null);
        _lastModified = watch['lastModified'];
      } catch (_) {}
      // Load tax/service rates for this table (API returns % e.g. 10.0 = 10%)
      try {
        final rates = await _api.getTableRates(tableId);
        _taxRate = ((rates['taxRate'] as num?)?.toDouble() ?? 0.0) / 100.0;
        _serviceChargeRate = ((rates['serviceChargeRate'] as num?)?.toDouble() ?? 0.0) / 100.0;
      } catch (_) {}
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _error = 'Failed to create order: $e';
      notifyListeners();
    }
  }

  /// Refresh _lastModified after a local mutation so the watch loop
  /// doesn't re-detect our own change as an external update.
  Future<void> _refreshLastModified() async {
    if (_selectedTableId == null) return;
    try {
      final watch = await _api.watchOrder(_selectedTableId!, null);
      _lastModified = watch['lastModified'];
    } catch (_) {}
  }

  Future<bool> addItemToOrder(MenuItem item, {double quantity = 1, int groupNumber = 1}) async {
    if (_selectedTableId == null || _currentUser == null) return false;

    try {
      // Auto-create order if none exists (same as WPF behavior)
      if (_currentOrder == null) {
        await createOrLoadOrder(_selectedTableId!);
      }
      if (_currentOrder == null) return false;

      _markOwn(_selectedTableId);
      await _api.addItemToOrder(_currentOrder!.tempOrderId, item.id,
          quantity: quantity, groupNumber: groupNumber);
      // Reload order to get fresh data
      _currentOrder = await _api.getOrderForTable(_selectedTableId!);
      await _refreshLastModified();
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to add item: $e';
      notifyListeners();
      return false;
    }
  }

  Future<void> updateItemQuantity(int detailId, double quantity) async {
    if (quantity <= 0) {
      await removeItem(detailId);
      return;
    }
    try {
      _markOwn(_selectedTableId);
      await _api.updateItemQuantity(detailId, quantity);
      _currentOrder = await _api.getOrderForTable(_selectedTableId!);
      await _refreshLastModified();
      notifyListeners();
    } catch (e) {
      _error = 'Failed to update quantity: $e';
      notifyListeners();
    }
  }

  Future<void> removeItem(int detailId) async {
    try {
      _markOwn(_selectedTableId);
      await _api.removeItem(detailId);
      _currentOrder = await _api.getOrderForTable(_selectedTableId!);
      await _refreshLastModified();
      notifyListeners();
    } catch (e) {
      _error = 'Failed to remove item: $e';
      notifyListeners();
    }
  }

  Future<void> moveItemToGroup(int detailId, int groupNumber) async {
    try {
      _markOwn(_selectedTableId);
      await _api.updateItemGroup(detailId, groupNumber);
      _currentOrder = await _api.getOrderForTable(_selectedTableId!);
      await _refreshLastModified();
      notifyListeners();
    } catch (e) {
      _error = 'Failed to move item: $e';
      notifyListeners();
    }
  }

  Future<bool> moveItemToTable(int detailId, int targetTableId, double quantity) async {
    try {
      _markOwn(targetTableId); _markOwn(_selectedTableId);
      await _api.moveItemToTable(
          detailId, targetTableId, quantity, _currentUser!.userId);
      _currentOrder = await _api.getOrderForTable(_selectedTableId!);
      await _refreshLastModified();
      // Reload tables to update statuses
      await loadTables();
      notifyListeners();
      return true;
    } catch (e) {
      String msg = '';
      if (e is DioException) {
        msg = 'HTTP ${e.response?.statusCode ?? "?"}: ${e.response?.data ?? e.message}';
      } else {
        msg = e.toString();
      }
      _error = msg;
      notifyListeners();
      return false;
    }
  }

  Future<bool> printInvoice() async {
    if (_selectedTableId == null) return false;
    try {
      _markOwn(_selectedTableId);
      await _api.printInvoice(_selectedTableId!);
      await loadTables();
      notifyListeners();
      return true;
    } catch (e) {
      String msg = '';
      if (e is DioException) {
        final data = e.response?.data;
        if (data is Map && data.containsKey('error')) {
          msg = data['error'];
        } else {
          msg = 'HTTP ${e.response?.statusCode ?? "?"}: ${e.message}';
        }
      } else {
        msg = e.toString();
      }
      _error = msg;
      notifyListeners();
      return false;
    }
  }

  Future<void> cancelSentItem(int detailId) async {
    try {
      _markOwn(_selectedTableId);
      await _api.cancelSentItem(detailId, _selectedTableId!, _currentUser!.userId);
      _currentOrder = await _api.getOrderForTable(_selectedTableId!);
      await _refreshLastModified();
      notifyListeners();
    } catch (e) {
      _error = 'Failed to cancel item: $e';
      notifyListeners();
    }
  }

  bool get canDeleteSentItems {
    final role = _currentUser?.roleName.toLowerCase() ?? '';
    return role == 'admin' || role == 'manager';
  }

  Future<void> deleteOrder() async {
    if (_currentOrder == null) return;
    try {
      _markOwn(_selectedTableId);
      await _api.deleteOrder(_currentOrder!.tempOrderId);
      _currentOrder = null;
      await loadTables();
      notifyListeners();
    } catch (e) {
      _error = 'Failed to delete order: $e';
      notifyListeners();
    }
  }

  // ─── Payment ───
  Future<Map<String, dynamic>?> processSale(
      {String paymentMethod = 'CASH', int? accountId}) async {
    if (_currentOrder == null || _currentUser == null) return null;
    _isLoading = true;
    notifyListeners();

    try {
      _markOwn(_selectedTableId);
      final result = await _api.processSale(
        tableId: _selectedTableId!,
        tempOrderId: _currentOrder!.tempOrderId,
        userId: _currentUser!.userId,
        totalAmount: _currentOrder!.totalAmount,
        paymentMethod: paymentMethod,
        accountId: accountId,
      );
      _currentOrder = null;
      _isLoading = false;
      await loadTables();
      notifyListeners();
      return result;
    } catch (e) {
      _isLoading = false;
      _error = 'Failed to process sale: $e';
      notifyListeners();
      return null;
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
