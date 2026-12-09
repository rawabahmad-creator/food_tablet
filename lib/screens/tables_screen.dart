import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/models.dart';
import 'order_screen.dart';
import 'login_screen.dart';
import '../services/notification_service.dart';

class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key});

  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  int? _selectedLocationId; // null = all
  bool _isChangeTableMode = false;
  int? _sourceTableId;
  int? _destinationTableId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<AppProvider>();
      // Auto-select user's default location if set
      final defaultLocId = provider.currentUser?.defaultLocationId;
      if (defaultLocId != null) {
        _selectedLocationId = defaultLocId;
      }
      provider.loadTables();
      // Start long-poll watch — instant push when table status changes
      provider.startWatchingTables();
      // Ask once for permission to show table notifications
      NotificationService.requestPermission();
    });
  }

  @override
  void dispose() {
    context.read<AppProvider>().stopWatchingTables();
    super.dispose();
  }

  void _logout() {
    context.read<AppProvider>().stopWatchingTables();
    context.read<AppProvider>().logout();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  void _openTable(int tableId) async {
    final provider = context.read<AppProvider>();
    provider.selectTable(tableId);
    await provider.createOrLoadOrder(tableId);
    await provider.loadMenu();

    if (mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const OrderScreen()),
      );
      if (mounted) {
        final p = context.read<AppProvider>();
        // If closed with no items, delete the empty order so table goes back to available
        if (p.currentOrder != null && p.currentOrder!.items.isEmpty) {
          await p.deleteOrder();
        } else {
          p.loadTables();
        }
      }
    }
  }

  void _toggleChangeTableMode() {
    setState(() {
      _isChangeTableMode = !_isChangeTableMode;
      if (!_isChangeTableMode) {
        _sourceTableId = null;
        _destinationTableId = null;
      }
    });
  }

  Future<void> _executeTableChange() async {
    if (_sourceTableId == null || _destinationTableId == null) return;

    final provider = context.read<AppProvider>();
    final success =
        await provider.transferTable(_sourceTableId!, _destinationTableId!);

    if (mounted && success) {
      setState(() {
        _isChangeTableMode = false;
        _sourceTableId = null;
        _destinationTableId = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final scheme = Theme.of(context).colorScheme;
    final ts = GoogleFonts.notoKufiArabic();
    final isMobile = MediaQuery.of(context).size.width < 500;
    final allTables = provider.tables;
    final filteredTables = _selectedLocationId == null
        ? allTables
        : allTables
            .where((t) => t.locationId == _selectedLocationId)
            .toList();

    // Occupied tables (for source dropdown) — include InvoicePrinted (still has active order)
    final occupiedTables = allTables
        .where((t) => t.hasActiveOrder || t.tableStatus == 'Occupied' || t.tableStatus == 'InvoicePrinted' || t.tableStatus == 'InvoiceChanged')
        .toList();

    // Available tables (for destination dropdown)
    final availableTables = allTables
        .where((t) => !t.hasActiveOrder && t.tableStatus != 'Occupied' && t.tableStatus != 'InvoicePrinted' && t.tableStatus != 'InvoiceChanged')
        .toList();

    final userName = provider.currentUser?.fullName ?? 'admin';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        // ─── TOP: user, refresh, change table, logout + location chips ───
        appBar: AppBar(
          titleSpacing: 12,
          title: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: scheme.primaryContainer,
                child: Text(
                  userName.isNotEmpty ? userName.characters.first : '?',
                  style: ts.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: scheme.onPrimaryContainer),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  userName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'نوێکردنەوە',
              onPressed: () => provider.loadTables(),
              icon: const Icon(Icons.refresh_rounded),
            ),
            if (isMobile)
              // Phones: icon only, so the user's name stays readable
              IconButton(
                tooltip: _isChangeTableMode ? 'پاشگەزبوونەوە' : 'گۆڕینی مێز',
                isSelected: _isChangeTableMode,
                onPressed: _toggleChangeTableMode,
                icon: const Icon(Icons.swap_horiz_rounded),
                selectedIcon: const Icon(Icons.close_rounded),
              )
            else if (_isChangeTableMode)
              TextButton.icon(
                    onPressed: _toggleChangeTableMode,
                    icon: const Icon(Icons.close_rounded),
                    label: Text('پاشگەزبوونەوە', style: ts),
                  )
            else
              TextButton.icon(
                    onPressed: _toggleChangeTableMode,
                    icon: const Icon(Icons.swap_horiz_rounded),
                    label: Text('گۆڕینی مێز', style: ts),
                  ),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: scheme.error),
              onPressed: _logout,
              icon: const Icon(Icons.logout_rounded),
              label: Text('دەرچوون', style: ts),
            ),
            const SizedBox(width: 4),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                children: [
                  _locationChip('ھەموو مێزەکان', null, ts),
                  ...provider.locations.map(
                      (loc) => _locationChip(loc.locationName, loc.locationId, ts)),
                ],
              ),
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              // ─── RECONNECTING BANNER ───
              if (!provider.isConnected)
                Material(
                  color: scheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              color: scheme.onErrorContainer, strokeWidth: 2),
                        ),
                        const SizedBox(width: 10),
                        Text('پەیوەندی نەبوو — چاوەڕوانبە...',
                            style: ts.copyWith(
                                color: scheme.onErrorContainer,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),

              // ─── Change Table Panel ───
              if (_isChangeTableMode)
                _changeTablePanel(occupiedTables, availableTables, ts, isMobile),

              // ─── Tables carousel (swipe sideways) ───
              Expanded(
                child: filteredTables.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : _TablesCarousel(
                        // New key per location → starts again at page one
                        key: ValueKey(_selectedLocationId),
                        itemCount: filteredTables.length,
                        itemBuilder: (context, index) {
                          final table = filteredTables[index];
                          final isOccupied = table.hasActiveOrder ||
                              table.tableStatus == 'Occupied';
                          final isReserved = !table.hasActiveOrder &&
                              table.tableStatus == 'Reserved';
                          final isInvoicePrinted =
                              table.tableStatus == 'InvoicePrinted';
                          final isInvoiceChanged =
                              table.tableStatus == 'InvoiceChanged';
                          return _tableCard(table, isOccupied, isReserved,
                              isInvoicePrinted, isInvoiceChanged, ts);
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _changeTablePanel(List<RestaurantTable> occupiedTables,
      List<RestaurantTable> availableTables, TextStyle ts, bool isMobile) {
    final itemStyle = ts.copyWith(fontSize: 13, color: const Color(0xFF1A202C));

    final source = DropdownButtonFormField<int>(
      initialValue: _sourceTableId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'مێزی کۆن',
        labelStyle: ts,
        isDense: true,
        border: const OutlineInputBorder(),
        prefixIcon: const Icon(Icons.table_restaurant_outlined, color: Color(0xFFEF4444)),
      ),
      items: occupiedTables
          .map((t) => DropdownMenuItem<int>(
                value: t.tableId,
                child: Text('${t.tableName} - ${t.locationName}', style: itemStyle),
              ))
          .toList(),
      onChanged: (val) => setState(() {
        _sourceTableId = val;
        _destinationTableId = null;
      }),
    );

    final destination = DropdownButtonFormField<int>(
      // Rebuilt when the source changes so the old choice is cleared
      key: ValueKey('dest-$_sourceTableId'),
      initialValue: _destinationTableId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'مێزی نوێ',
        labelStyle: ts,
        isDense: true,
        border: const OutlineInputBorder(),
        prefixIcon: const Icon(Icons.table_restaurant_outlined, color: Color(0xFF2EAE6D)),
      ),
      items: availableTables
          .map((t) => DropdownMenuItem<int>(
                value: t.tableId,
                child: Text('${t.tableName} - ${t.locationName}', style: itemStyle),
              ))
          .toList(),
      onChanged: _sourceTableId == null
          ? null
          : (val) => setState(() => _destinationTableId = val),
    );

    final confirm = FilledButton.icon(
      onPressed: _sourceTableId != null && _destinationTableId != null
          ? _executeTableChange
          : null,
      icon: const Icon(Icons.check_rounded),
      label: Text('گۆڕین', style: ts.copyWith(fontWeight: FontWeight.w700)),
    );
    final cancel = OutlinedButton(
      onPressed: _toggleChangeTableMode,
      child: Text('پاشگەزبوونەوە', style: ts),
    );

    return Card(
      margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  source,
                  const SizedBox(height: 10),
                  destination,
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: confirm),
                    const SizedBox(width: 8),
                    Expanded(child: cancel),
                  ]),
                ],
              )
            : Row(
                children: [
                  Expanded(child: source),
                  const SizedBox(width: 12),
                  Expanded(child: destination),
                  const SizedBox(width: 12),
                  confirm,
                  const SizedBox(width: 8),
                  cancel,
                ],
              ),
      ),
    );
  }

  Widget _locationChip(String label, int? locationId, TextStyle ts) {
    final selected = _selectedLocationId == locationId;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        label: Text(label,
            style: ts.copyWith(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
        selected: selected,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => setState(() => _selectedLocationId = locationId),
      ),
    );
  }

  Widget _tableCard(table, bool isOccupied, bool isReserved, bool isInvoicePrinted, bool isInvoiceChanged, TextStyle ts) {
    final Color statusColor = isInvoiceChanged
        ? const Color(0xFFDC2626)
        : isOccupied
            ? const Color(0xFFEF4444)
            : isInvoicePrinted
                ? const Color(0xFF8B5CF6)
                : isReserved
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFF2EAE6D);

    final IconData statusIcon = isInvoiceChanged
        ? Icons.edit_note_rounded
        : isOccupied
            ? Icons.restaurant_rounded
            : isInvoicePrinted
                ? Icons.receipt_long_rounded
                : isReserved
                    ? Icons.event_seat_rounded
                    : Icons.check_circle_rounded;

    final String statusText = isInvoiceChanged
        ? 'پسووڵە گۆڕدراوە'
        : isOccupied
            ? 'گیراوە'
            : isInvoicePrinted
                ? 'پسووڵە چاپکراوە'
                : isReserved
                    ? 'تەرخانکراوە'
                    : 'بەردەست';

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: statusColor.withValues(alpha: 0.45)),
      ),
      child: InkWell(
        onTap: () {
          if (isReserved) {
            _showReservedDialog(table, ts);
          } else {
            _openTable(table.tableId);
          }
        },
        onLongPress: () {
          if (!isOccupied && !isReserved && !isInvoicePrinted && !isInvoiceChanged) {
            _showConfirmReserveDialog(table, ts);
          }
        },
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 2),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          table.tableName,
                          style: ts.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1A202C),
                          ),
                          maxLines: 1,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.people_alt_outlined,
                                size: 16, color: statusColor),
                            const SizedBox(width: 4),
                            Text('${table.seat}',
                                style: ts.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: statusColor)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              color: statusColor,
              padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, size: 14, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      statusText,
                      style: ts.copyWith(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Reserve Confirmation Dialog ───
  void _showConfirmReserveDialog(RestaurantTable table, TextStyle ts) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('تەرخانکردنی مێز', style: ts.copyWith(fontSize: 18, fontWeight: FontWeight.bold)),
        content: Text('مێزی ${table.tableName} تەرخان بکرێت؟', style: ts.copyWith(fontSize: 15)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('نەخێر', style: ts.copyWith(fontSize: 14, color: Colors.grey)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final provider = context.read<AppProvider>();
              final ok = await provider.reserveTable(table.tableId);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(ok ? 'مێز تەرخانکرا' : 'هەڵە لە تەرخانکردن', style: ts),
                  backgroundColor: ok ? Colors.green : Colors.red,
                  duration: const Duration(seconds: 2),
                ));
              }
            },
            child: Text('تەرخانکردن', style: ts.copyWith(fontSize: 14, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // ─── Reserved Table Dialog (3 options: close, cancel reservation, open order) ───
  void _showReservedDialog(RestaurantTable table, TextStyle ts) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('مێزی تەرخانکراو', style: ts.copyWith(fontSize: 18, fontWeight: FontWeight.bold)),
        content: Text(
          'مێزی ${table.tableName} تەرخانکراوەتەوە.\nچی دەتەوێت بکەیت؟',
          style: ts.copyWith(fontSize: 15),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          // Close
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('داخستن', style: ts.copyWith(fontSize: 14, color: Colors.grey)),
          ),
          // Cancel Reservation
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final provider = context.read<AppProvider>();
              final ok = await provider.unreserveTable(table.tableId);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(ok ? 'تەرخانکردن هەڵوەشێنرایەوە' : 'هەڵە', style: ts),
                  backgroundColor: ok ? Colors.green : Colors.red,
                  duration: const Duration(seconds: 2),
                ));
              }
            },
            child: Text('هەڵوەشاندنەوە', style: ts.copyWith(fontSize: 14, color: Colors.white)),
          ),
          // Open Order
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _openTable(table.tableId);
            },
            child: Text('کردنەوەی ئۆردەر', style: ts.copyWith(fontSize: 14, color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

/// Tables laid out as full-screen pages that swipe sideways, with page dots.
class _TablesCarousel extends StatefulWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  const _TablesCarousel({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });

  @override
  State<_TablesCarousel> createState() => _TablesCarouselState();
}

class _TablesCarouselState extends State<_TablesCarousel> {
  static const double _gap = 8;
  static const double _dotsHeight = 26;
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth;
      final cols = w < 600 ? 3 : w < 800 ? 4 : 6;
      final minRowHeight = w < 600 ? 92.0 : 110.0;
      final gridHeight = constraints.maxHeight - _dotsHeight - _gap;
      final fit = ((gridHeight + _gap) / (minRowHeight + _gap)).floor();
      final rows = fit < 1 ? 1 : fit;
      final fillHeight = (gridHeight - _gap * (rows - 1)) / rows;
      final rowHeight = fillHeight < minRowHeight ? minRowHeight : fillHeight;
      final perPage = cols * rows;
      final pages = (widget.itemCount / perPage).ceil();
      final current = _page.clamp(0, pages - 1);

      return Column(
        children: [
          Expanded(
            child: ScrollConfiguration(
              // Let the Windows build swipe with a mouse too
              behavior: ScrollConfiguration.of(context)
                  .copyWith(dragDevices: PointerDeviceKind.values.toSet()),
              child: PageView.builder(
                controller: _controller,
                itemCount: pages,
                onPageChanged: (p) => setState(() => _page = p),
                itemBuilder: (context, page) {
                  final start = page * perPage;
                  final left = widget.itemCount - start;
                  return GridView.builder(
                    primary: false,
                    padding: const EdgeInsets.fromLTRB(8, _gap, 8, 0),
                    physics: const ClampingScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      mainAxisExtent: rowHeight,
                      crossAxisSpacing: _gap,
                      mainAxisSpacing: _gap,
                    ),
                    itemCount: left < perPage ? left : perPage,
                    itemBuilder: (context, i) =>
                        widget.itemBuilder(context, start + i),
                  );
                },
              ),
            ),
          ),
          SizedBox(
            height: _dotsHeight,
            child: pages < 2
                ? null
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: List.generate(pages, (i) {
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _controller.animateToPage(i,
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Container(
                              width: i == current ? 20 : 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: i == current
                                    ? Theme.of(context).colorScheme.primary
                                    : const Color(0xFFB6BFCC),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
          ),
        ],
      );
    });
  }
}
