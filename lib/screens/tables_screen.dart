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
    final occupiedCount = allTables
        .where((t) => t.hasActiveOrder || t.tableStatus == 'Occupied' || t.tableStatus == 'InvoicePrinted' || t.tableStatus == 'InvoiceChanged')
        .length;
    final reservedCount = allTables
        .where((t) => !t.hasActiveOrder && t.tableStatus == 'Reserved')
        .length;
    final availableCount = allTables.length - occupiedCount - reservedCount;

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
        body: Column(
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

            // ─── TOP: Stats Cards ───
            Builder(builder: (context) {
              final isMobile = MediaQuery.of(context).size.width < 500;
              if (isMobile) {
                // Compact inline stats on mobile
                return Container(
                  color: const Color(0xFFF0F0F0),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _miniStat('${allTables.length}', 'کۆی', const Color(0xFF5B6ABF), ts),
                      _miniStat('$availableCount', 'بەردەست', const Color(0xFF2EAE6D), ts),
                      _miniStat('$occupiedCount', 'گیراو', const Color(0xFFEF4444), ts),
                      _miniStat('$reservedCount', 'تەرخان', const Color(0xFFF59E0B), ts),
                    ],
                  ),
                );
              }
              return Container(
                color: const Color(0xFFF0F0F0),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Row(
                  children: [
                    _statCard('${allTables.length}', 'کۆی مێزەکان',
                        const Color(0xFF5B6ABF), ts),
                    const SizedBox(width: 10),
                    _statCard('$availableCount', 'کۆی مێزە بەردەستەکان',
                        const Color(0xFF2EAE6D), ts),
                    const SizedBox(width: 10),
                    _statCard('$occupiedCount', 'کۆی مێزە گیراوەکان',
                        const Color(0xFFEF4444), ts),
                    const SizedBox(width: 10),
                    _statCard('$reservedCount', 'کۆی مێزە تەرخانکراوەکان',
                        const Color(0xFFF59E0B), ts),
                  ],
                ),
              );
            }),

            // ─── MIDDLE: Location Tabs + Action Buttons ───
            Builder(builder: (context) {
              final isMobile = MediaQuery.of(context).size.width < 500;
              final tabHeight = isMobile ? 34.0 : 42.0;
              final locationTabs = SizedBox(
                height: tabHeight,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _locationTab('ھەموو مێزەکان', null,
                        locationTabColors[0], ts),
                    ...provider.locations.asMap().entries.map((entry) {
                      final loc = entry.value;
                      final color = locationTabColors[
                          (entry.key + 1) % locationTabColors.length];
                      return _locationTab(
                          loc.locationName, loc.locationId, color, ts);
                    }),
                  ],
                ),
              );
              final actionButtons = SizedBox(
                height: tabHeight,
                child: Row(
                  mainAxisAlignment: isMobile ? MainAxisAlignment.end : MainAxisAlignment.start,
                  children: [
                    _actionButton(
                      _isChangeTableMode ? 'پاشگەزبوونەوە' : 'گۆڕینی مێز',
                      _isChangeTableMode
                          ? const Color(0xFFEF4444)
                          : const Color(0xFFE8683A),
                      ts,
                      _toggleChangeTableMode,
                    ),
                    const SizedBox(width: 4),
                    _actionButton(
                        isMobile ? '' : 'داواکاری چالاک (0)', const Color(0xFF2EAE6D), ts, () {},
                        icon: isMobile ? Icons.notifications_active : null),
                    const SizedBox(width: 4),
                    _actionButton(isMobile ? '' : 'دەرچوون', const Color(0xFFEF4444), ts, _logout,
                        icon: Icons.logout_rounded),
                  ],
                ),
              );

              return Container(
                color: const Color(0xFFF0F0F0),
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
                child: isMobile
                    ? Column(
                        children: [
                          locationTabs,
                          const SizedBox(height: 6),
                          actionButtons,
                        ],
                      )
                    : SizedBox(
                        height: 42,
                        child: Row(
                          children: [
                            Expanded(child: locationTabs),
                            const SizedBox(width: 6),
                            actionButtons,
                          ],
                        ),
                      ),
              );
            }),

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

            // ─── Section Title ───
            Container(
              color: const Color(0xFFEDF2F7),
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 8),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  _selectedLocationId == null
                      ? 'ھەموو مێزەکان'
                      : provider.locations
                          .firstWhere(
                              (l) => l.locationId == _selectedLocationId,
                              orElse: () => provider.locations.first)
                          .locationName,
                  style: ts.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1A202C)),
                ),
              ),
            ),

            // ─── Tables Grid ───
            Expanded(
              child: filteredTables.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: Color(0xFF5B6ABF)))
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = constraints.maxWidth < 400 ? 2
                              : constraints.maxWidth < 600 ? 3
                              : constraints.maxWidth < 800 ? 4
                              : 6;
                          return GridView.builder(
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          childAspectRatio: 1.1,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemCount: filteredTables.length,
                        itemBuilder: (context, index) {
                          final table = filteredTables[index];
                          final isOccupied = table.hasActiveOrder ||
                              table.tableStatus == 'Occupied';
                          final isReserved = !table.hasActiveOrder &&
                              table.tableStatus == 'Reserved';
                          final isInvoicePrinted = table.tableStatus == 'InvoicePrinted';
                          final isInvoiceChanged = table.tableStatus == 'InvoiceChanged';
                          return _tableCard(table, isOccupied, isReserved, isInvoicePrinted, isInvoiceChanged, ts);
                        },
                      );
                        },
                    ),
                    ),
            ),

            // ─── Bottom Status Bar ───
            Container(
              color: const Color(0xFFE2E8F0),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.person,
                          size: 16, color: Color(0xFF64748B)),
                      const SizedBox(width: 4),
                      Text(provider.currentUser?.fullName ?? 'admin',
                          style: ts.copyWith(
                              fontSize: 12, color: const Color(0xFF64748B))),
                    ],
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: () => provider.loadTables(),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(Icons.refresh,
                          color: Color(0xFF64748B), size: 18),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      provider.logout();
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                            builder: (_) => const LoginScreen()),
                      );
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(Icons.logout,
                          color: Color(0xFF64748B), size: 18),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text('Version: 2.1.0.0',
                      style: ts.copyWith(
                          fontSize: 11, color: const Color(0xFF94A3B8))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String number, String label, Color color, TextStyle ts) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(number,
              style: ts.copyWith(
                  fontSize: 16, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(width: 4),
          Text(label,
              style: ts.copyWith(
                  fontSize: 10, color: const Color(0xFF718096))),
        ],
      ),
    );
  }

  Widget _statCard(String number, String label, Color color, TextStyle ts) {
    final isMobile = MediaQuery.of(context).size.width < 500;
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: isMobile ? 6 : 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            Text(number,
                style: ts.copyWith(
                    fontSize: isMobile ? 20 : 30,
                    fontWeight: FontWeight.w800,
                    color: color)),
            const SizedBox(height: 2),
            Text(label,
                style: ts.copyWith(
                    fontSize: isMobile ? 9 : 12, color: const Color(0xFF718096))),
          ],
        ),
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
                  padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
                  child: Column(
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
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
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
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    statusText,
                    style: ts.copyWith(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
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
