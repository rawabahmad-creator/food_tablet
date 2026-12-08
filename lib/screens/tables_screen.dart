import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/models.dart';
import 'order_screen.dart';
import 'login_screen.dart';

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
    final ts = GoogleFonts.notoKufiArabic();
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

    // WPF exact location tab colors
    final locationTabColors = [
      const Color(0xFF667AEC),
      const Color(0xFF9B3FA0),
      const Color(0xFF14B8A6),
      const Color(0xFF7C3FAD),
      const Color(0xFF9B59B6),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFEDF2F7),
        // Keep everything clear of the camera cutout / notch
        body: SafeArea(child: Column(
          children: [
            // ─── RECONNECTING BANNER ───
            if (!provider.isConnected)
              Container(
                width: double.infinity,
                color: const Color(0xFFB45309),
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 14, height: 14,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Text('پەیوەندی نەبوو — چاوەڕوانبە...',
                        style: GoogleFonts.notoKufiArabic(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),

            // ─── TOP: user, refresh, change table, logout ───
            Container(
              color: const Color(0xFFF0F0F0),
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
              child: Row(
                children: [
                  const Icon(Icons.person, size: 18, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      provider.currentUser?.fullName ?? 'admin',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF475569)),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => provider.loadTables(),
                    icon: const Icon(Icons.refresh,
                        color: Color(0xFF64748B), size: 20),
                  ),
                  const SizedBox(width: 4),
                  _actionButton(
                    _isChangeTableMode ? 'پاشگەزبوونەوە' : 'گۆڕینی مێز',
                    _isChangeTableMode
                        ? const Color(0xFFEF4444)
                        : const Color(0xFFE8683A),
                    ts,
                    _toggleChangeTableMode,
                  ),
                  const SizedBox(width: 6),
                  _actionButton(
                      'دەرچوون', const Color(0xFFEF4444), ts, _logout,
                      icon: Icons.logout_rounded),
                ],
              ),
            ),

            // ─── Location tabs ───
            Container(
              color: const Color(0xFFF0F0F0),
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: SizedBox(
                height: MediaQuery.of(context).size.width < 500 ? 34 : 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _locationTab(
                        'ھەموو مێزەکان', null, locationTabColors[0], ts),
                    ...provider.locations.asMap().entries.map((entry) {
                      final loc = entry.value;
                      final color = locationTabColors[
                          (entry.key + 1) % locationTabColors.length];
                      return _locationTab(
                          loc.locationName, loc.locationId, color, ts);
                    }),
                  ],
                ),
              ),
            ),

            // ─── Change Table Panel (like WPF ChangeTablePanel) ───
            if (_isChangeTableMode)
              Builder(builder: (context) {
                final isMobile = MediaQuery.of(context).size.width < 500;
                final dropdownStyle = ts.copyWith(fontSize: isMobile ? 12 : 13, color: const Color(0xFF1A202C));
                final hintStyle = ts.copyWith(fontSize: isMobile ? 12 : 13, color: const Color(0xFF718096));

                Widget sourceDropdown = Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: _sourceTableId,
                      isExpanded: true,
                      hint: Text('مێزی گیراو هەڵبژێرە', style: hintStyle),
                      style: dropdownStyle,
                      items: occupiedTables.map((t) {
                        return DropdownMenuItem<int>(
                          value: t.tableId,
                          child: Text('🔴 ${t.tableName} - ${t.locationName}', style: dropdownStyle),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setState(() { _sourceTableId = val; _destinationTableId = null; });
                      },
                    ),
                  ),
                );

                Widget destDropdown = Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: _destinationTableId,
                      isExpanded: true,
                      hint: Text('مێزی بەردەست هەڵبژێرە', style: hintStyle),
                      style: dropdownStyle,
                      items: availableTables.map((t) {
                        return DropdownMenuItem<int>(
                          value: t.tableId,
                          child: Text('🟢 ${t.tableName} - ${t.locationName}', style: dropdownStyle),
                        );
                      }).toList(),
                      onChanged: _sourceTableId == null ? null : (val) { setState(() => _destinationTableId = val); },
                    ),
                  ),
                );

                Widget actionBtns = Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: _executeTableChange,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(color: const Color(0xFF2EAE6D), borderRadius: BorderRadius.circular(8)),
                          child: Text('گۆڕین', style: ts.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white), textAlign: TextAlign.center),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: _toggleChangeTableMode,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(8)),
                          child: Text('پاشگەزبوونەوە', style: ts.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white), textAlign: TextAlign.center),
                        ),
                      ),
                    ),
                  ],
                );

                return Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  padding: EdgeInsets.all(isMobile ? 10 : 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: isMobile
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('مێزی کۆن:', style: ts.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          sourceDropdown,
                          const SizedBox(height: 10),
                          Text('مێزی نوێ:', style: ts.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          destDropdown,
                          const SizedBox(height: 10),
                          actionBtns,
                        ],
                      )
                    : Row(
                        children: [
                          Text('مێزی کۆن:', style: ts.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
                          const SizedBox(width: 10),
                          Expanded(child: sourceDropdown),
                          const SizedBox(width: 20),
                          Text('مێزی نوێ:', style: ts.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
                          const SizedBox(width: 10),
                          Expanded(child: destDropdown),
                          const SizedBox(width: 20),
                          GestureDetector(
                            onTap: _executeTableChange,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                              decoration: BoxDecoration(color: const Color(0xFF2EAE6D), borderRadius: BorderRadius.circular(8)),
                              child: Text('گۆڕین', style: ts.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _toggleChangeTableMode,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                              decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(8)),
                              child: Text('پاشگەزبوونەوە', style: ts.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                            ),
                          ),
                        ],
                      ),
                );
              }),

            // ─── Tables carousel (swipe sideways) ───
            Expanded(
              child: filteredTables.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: Color(0xFF5B6ABF)))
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
        )),
      ),
    );
  }

  Widget _locationTab(
      String label, int? locationId, Color color, TextStyle ts) {
    final isSelected = _selectedLocationId == locationId;
    final isMobile = MediaQuery.of(context).size.width < 500;
    return GestureDetector(
      onTap: () => setState(() => _selectedLocationId = locationId),
      child: Container(
        height: isMobile ? 34 : 42,
        margin: const EdgeInsets.only(left: 4),
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.5),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  )
                ]
              : null,
        ),
        child: Text(label,
            style: ts.copyWith(
                fontSize: isMobile ? 11 : 13,
                fontWeight: FontWeight.w700,
                color: Colors.white)),
      ),
    );
  }

  Widget _actionButton(
      String label, Color color, TextStyle ts, VoidCallback onTap,
      {IconData? icon}) {
    final isMobile = MediaQuery.of(context).size.width < 500;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: isMobile ? 34 : 42,
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
        child: icon != null
            ? (label.isEmpty
                ? Icon(icon, color: Colors.white, size: isMobile ? 16 : 16)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: Colors.white, size: 16),
                      const SizedBox(width: 6),
                      Text(label,
                          style: ts.copyWith(
                              fontSize: isMobile ? 10 : 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                    ],
                  ))
            : Text(label,
                style: ts.copyWith(
                    fontSize: isMobile ? 10 : 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
      ),
    );
  }

  Widget _tableCard(table, bool isOccupied, bool isReserved, bool isInvoicePrinted, bool isInvoiceChanged, TextStyle ts) {
    final Color iconColor = isInvoiceChanged
        ? const Color(0xFFDC2626)
        : isOccupied
            ? const Color(0xFFEF4444)
            : isInvoicePrinted
                ? const Color(0xFF8B5CF6)
                : isReserved
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFF0D7C66);

    final Color statusColor = isInvoiceChanged
        ? const Color(0xFFDC2626)
        : isOccupied
            ? const Color(0xFFEF4444)
            : isInvoicePrinted
                ? const Color(0xFF8B5CF6)
                : isReserved
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFF2EAE6D);

    final String statusText = isInvoiceChanged
        ? 'پسووڵە گۆڕدراوە'
        : isOccupied
            ? 'گیراوە'
            : isInvoicePrinted
                ? 'پسووڵە چاپکراوە'
                : isReserved
                    ? 'تەرخانکراوە'
                    : 'بەردەست';

    return Material(
      color: Colors.transparent,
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
        borderRadius: BorderRadius.circular(6),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFD0D5DD), width: 1),
          ),
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 2),
                  child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        table.tableName,
                        style: ts.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1A202C),
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          table.seat > 6 ? 6 : table.seat,
                          (i) => Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 1),
                            child: Icon(
                              Icons.person,
                              size: 17,
                              color: iconColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ))),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(5, 0, 5, 5),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(
                    statusText,
                    style: ts.copyWith(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  )),
                ),
              ),
            ],
          ),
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
          ElevatedButton(
            style: ElevatedButton.styleFrom(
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
          ElevatedButton(
            style: ElevatedButton.styleFrom(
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
          ElevatedButton(
            style: ElevatedButton.styleFrom(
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
                                    ? const Color(0xFF5B6ABF)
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
