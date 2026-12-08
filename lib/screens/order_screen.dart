import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_provider.dart';

class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key});

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  int _currentGroupNumber = 1;
  bool _groupInitialized = false;
  bool _isSendingToKitchen = false;
  bool _invoicePrinted = false;
  bool _isPrintingInvoice = false;
  int? _lastTableId;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<AppProvider>();
      if (provider.selectedTableId != null) {
        provider.startWatchingOrder(provider.selectedTableId!);
      }
      provider.startWatchingMenu();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    final provider = context.read<AppProvider>();
    provider.stopWatchingOrder();
    provider.stopWatchingMenu();
    super.dispose();
  }

  void _initGroupNumber(AppProvider provider) {
    if (_groupInitialized) return;
    // Wait until the order has actually loaded from the API.
    // currentOrder is null while the fetch is in flight, so we return and
    // let the next build() call try again once the data arrives.
    // We do NOT gate on enableGroupOrdering here because that setting also
    // loads asynchronously and defaults to false — checking it early would
    // permanently lock _groupInitialized before either value is ready.
    if (provider.currentOrder == null) return;
    _groupInitialized = true;
    if (provider.currentOrder!.items.isNotEmpty) {
      final maxGroup = provider.currentOrder!.items
          .map((i) => i.groupNumber)
          .reduce((a, b) => a > b ? a : b);
      _currentGroupNumber = maxGroup;
      final hasSent = provider.currentOrder!.items.any(
          (i) => i.groupNumber == maxGroup &&
                 (i.itemStatus == '1' || i.itemStatus.toLowerCase() == 'true'));
      if (hasSent) _currentGroupNumber = maxGroup + 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    _initGroupNumber(provider);
    final order = provider.currentOrder;
    final table = provider.tables
        .where((t) => t.tableId == provider.selectedTableId)
        .firstOrNull;
    // Reset invoice state when switching tables
    if (provider.selectedTableId != _lastTableId) {
      _lastTableId = provider.selectedTableId;
      _invoicePrinted = false;
      _isPrintingInvoice = false;
    }
    // Auto-detect if invoice was already printed for this table
    if (table != null && (table.tableStatus == 'InvoicePrinted' || table.tableStatus == 'InvoiceChanged')) {
      _invoicePrinted = true;
    }
    final textStyle = GoogleFonts.notoKufiArabic();
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isPortrait = screenHeight > screenWidth;
    final orderPanelWidth = screenWidth < 650 ? 210.0 : screenWidth < 850 ? 290.0 : 380.0;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        // Keep categories clear of the camera cutout / notch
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

            // ─── MAIN CONTENT ───
            Expanded(child: isPortrait
              ? _buildPortraitLayout(provider, order, table, textStyle)
              : _buildLandscapeLayout(provider, order, table, textStyle, orderPanelWidth)),
          ],
        )),
      ),
    );
  }

  Widget _buildLandscapeLayout(AppProvider provider, dynamic order, dynamic table, TextStyle textStyle, double orderPanelWidth) {
    return Row(
      children: [
        // LEFT: Menu area
        Expanded(
          child: Column(
            children: [
              _buildCategoryTabs(provider, textStyle),
              _buildSearchBox(provider),
              Expanded(child: _buildMenuGrid(provider, textStyle)),
            ],
          ),
        ),
        // RIGHT: Order panel
        Container(
          width: orderPanelWidth,
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
                left: BorderSide(color: Color(0xFFE2E8F0), width: 1)),
          ),
          child: _buildOrderPanel(provider, order, table, textStyle),
        ),
      ],
    );
  }

  Widget _buildPortraitLayout(AppProvider provider, dynamic order, dynamic table, TextStyle textStyle) {
    final itemCount = order?.items.length ?? 0;
    final isMobile = MediaQuery.of(context).size.width < 500;
    // On mobile portrait: use flex layout so order panel gets proper space
    if (isMobile) {
      return Column(
        children: [
          // TOP: Menu area
          Expanded(
            flex: 5,
            child: Column(
              children: [
                _buildCategoryTabs(provider, textStyle),
                _buildSearchBox(provider),
                Expanded(child: _buildMenuGrid(provider, textStyle)),
              ],
            ),
          ),
          // BOTTOM: Order panel — just its header bar while the order is empty
          Flexible(
            flex: itemCount > 0 ? 5 : 0,
            fit: itemCount > 0 ? FlexFit.tight : FlexFit.loose,
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                    top: BorderSide(color: Color(0xFFE2E8F0), width: 2)),
              ),
              child: _buildOrderPanel(provider, order, table, textStyle,
                  headerOnly: itemCount == 0),
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        // TOP: Menu area
        Expanded(
          flex: itemCount > 0 ? 4 : 6,
          child: Column(
            children: [
              _buildCategoryTabs(provider, textStyle),
              _buildSearchBox(provider),
              Expanded(child: _buildMenuGrid(provider, textStyle)),
            ],
          ),
        ),
        // BOTTOM: Order panel — flex-based so it grows with items
        Expanded(
          flex: itemCount > 0 ? 6 : 3,
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                  top: BorderSide(color: Color(0xFFE2E8F0), width: 2)),
            ),
            child: _buildOrderPanel(provider, order, table, textStyle),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBox(AppProvider provider) {
    final isMobile = MediaQuery.of(context).size.shortestSide < 500;
    return Container(
      height: isMobile ? 44 : null,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: TextField(
        controller: _searchController,
        onChanged: (v) => provider.setSearchQuery(v),
        decoration: InputDecoration(
          hintText: 'گەڕان...',
          prefixIcon: const Icon(Icons.search, color: Colors.grey),
          suffixIcon: provider.searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close, color: Colors.grey),
                  onPressed: () {
                    _searchController.clear();
                    provider.clearSearch();
                  },
                )
              : null,
          isDense: isMobile,
          contentPadding: EdgeInsets.symmetric(vertical: isMobile ? 4 : 8, horizontal: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFF6366F1)),
          ),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
    );
  }

  // Category tabs — WrapPanel style: buttons wrap automatically to next row
  // On mobile: single horizontal scrollable row for compact display
  Widget _buildCategoryTabs(AppProvider provider, TextStyle textStyle) {
    final allCategories = provider.categories;
    return LayoutBuilder(builder: (context, constraints) {
      final sw = MediaQuery.of(context).size.width;
      final isMobile = sw < 500;
      final chipW = isMobile ? 80.0 : sw < 650 ? 95.0 : sw < 850 ? 112.0 : 130.0;
      final chipH = isMobile ? 42.0 : sw < 650 ? 58.0 : sw < 850 ? 65.0 : 75.0;
      final buttons = <Widget>[
        _categoryChip('هەموو', null, '📋', provider, textStyle, chipW: chipW, chipH: chipH),
        ...allCategories.map((c) => _categoryChip(
              c.name, c.id, _getCategoryEmoji(c.name), provider, textStyle,
              buttonColor: c.buttonColor, chipW: chipW, chipH: chipH)),
      ];
      if (isMobile) {
        // Single horizontal scrollable row on mobile
        return Container(
          color: Colors.white,
          height: chipH + 8,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: buttons.map((b) => Padding(padding: const EdgeInsets.only(left: 4), child: b)).toList(),
          ),
        );
      }
      return Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        constraints: const BoxConstraints(maxHeight: 170),
        child: SingleChildScrollView(
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            children: buttons,
          ),
        ),
      );
    });
  }

  String _getCategoryEmoji(String name) {
    // ─── Café / Sweets ───
    if (name.contains('شیرینی و محەلەبی')) return '🍮';
    if (name.contains('کریپ')) return '🥞';
    if (name.contains('شەربەتی فرێش') || name.contains('شەربەت')) return '🍊';
    if (name.contains('مێڵک شەیک') || name.contains('شەیک')) return '🥛';
    if (name.contains('خواردنەوەی گەرم') || name.contains('قاوە') || name.contains('چا')) return '☕';
    if (name.contains('خواردنەوە گازیەکان') || name.contains('گازی')) return '🥤';
    if (name.contains('ئایس کۆفێ') || name.contains('کۆفێ')) return '🧋';
    if (name.contains('کونافە')) return '🍯';
    if (name.contains('مۆکتێل')) return '🍹';
    if (name.contains('دۆندرمە')) return '🍦';
    if (name.contains('کێک')) return '🎂';
    if (name.contains('قاپی میوەکان') || name.contains('میوە')) return '🍇';
    if (name.contains('ڕازاندنەوە')) return '🧃';
    if (name.contains('شیرینی')) return '🧁';
    // ─── Fast Food ───
    if (name.contains('شاورما')) return '🥙';
    if (name.contains('بەرگر')) return '🍔';
    if (name.contains('کنتاکی')) return '🍗';
    if (name.contains('سنگی مریشک') || name.contains('سنگی')) return '🍖';
    if (name.contains('شیش تاوق') || name.contains('شیش')) return '🍢';
    if (name.contains('فەلافل')) return '🧆';
    if (name.contains('فنگر')) return '🍟';
    if (name.contains('موقەبلات')) return '🥗';
    if (name.contains('پیتزا')) return '🍕';
    if (name.contains('پاستا')) return '🍝';
    if (name.contains('وەجبەکان') || name.contains('وەجبە')) return '🍱';
    if (name.contains('ریزۆ') || name.contains('بریانی')) return '🍚';
    if (name.contains('ستاف')) return '👨‍🍳';
    return '🍽️';
  }

  Widget _categoryChip(
      String label, int? categoryId, String emoji, AppProvider provider, TextStyle ts,
      {String? buttonColor, double chipW = 130, double chipH = 75}) {
    final isSelected = provider.selectedCategoryId == categoryId;
    final Color customColor = _parseHexColor(buttonColor);
    final bool hasCustomColor = buttonColor != null && buttonColor.isNotEmpty;
    final Color bgColor = isSelected
        ? (hasCustomColor ? customColor : const Color(0xFF667eea))
        : (hasCustomColor ? customColor.withOpacity(0.15) : Colors.white);
    final Color borderColor = isSelected
        ? (hasCustomColor ? customColor : const Color(0xFF667eea))
        : (hasCustomColor ? customColor : const Color(0xFFE2E8F0));
    final Color textColor = isSelected
        ? Colors.white
        : (hasCustomColor ? customColor : const Color(0xFF1A202C));
    final bool isMobileChip = chipH <= 42;
    final double emojiSize = chipH < 65 ? 16 : chipH < 70 ? 18 : 20;
    final double labelSize = isMobileChip ? 11 : chipW < 100 ? 10 : chipW < 120 ? 11 : 12;

    return GestureDetector(
        onTap: () {
          provider.selectCategory(categoryId);
          if (_searchController.text.isNotEmpty) {
            _searchController.clear();
            provider.clearSearch();
          }
        },
        child: Container(
          width: chipW,
          height: chipH,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor, width: isSelected ? 2 : 1),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: isMobileChip
            // Mobile: just name, no emoji, centered
            ? Text(
                label,
                style: ts.copyWith(
                  fontSize: labelSize,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(emoji, style: TextStyle(fontSize: emojiSize)),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: ts.copyWith(
                      fontSize: labelSize,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
        ),
    );
  }

  Color _parseHexColor(String? hex) {
    if (hex == null || hex.isEmpty) return const Color(0xFF667eea);
    try {
      final clean = hex.replaceAll('#', '');
      if (clean.length == 6) return Color(int.parse('FF$clean', radix: 16));
      if (clean.length == 8) return Color(int.parse(clean, radix: 16));
    } catch (_) {}
    return const Color(0xFF667eea);
  }

  // Menu grid - matches WPF MenuItemsPanel WrapPanel
  Widget _buildMenuGrid(AppProvider provider, TextStyle textStyle) {
    var items = provider.filteredMenuItems;

    if (items.isEmpty) {
      return Center(
          child: Text('هیچ بابەتێک نییە',
              style: textStyle.copyWith(
                  color: const Color(0xFF718096), fontSize: 15)));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isMobile = MediaQuery.of(context).size.width < 500;
        int crossAxisCount;
        if (isMobile) {
          crossAxisCount = width >= 350 ? 4 : 3;
        } else if (width >= 900) {
          crossAxisCount = 6;
        } else if (width >= 700) {
          crossAxisCount = 5;
        } else if (width >= 450) {
          crossAxisCount = 4;
        } else if (width >= 300) {
          crossAxisCount = 3;
        } else {
          crossAxisCount = 2;
        }
        return GridView.builder(
          padding: EdgeInsets.all(isMobile ? 2 : 4),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: isMobile ? 0.75 : 1.05,
            crossAxisSpacing: isMobile ? 2 : 4,
            mainAxisSpacing: isMobile ? 2 : 4,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return _menuItemCard(item, provider, textStyle);
          },
        );
      },
    );
  }

  // Get category gradient colors
  List<Color> _getCategoryGradientColors(String categoryName) {
    // ─── Café / Sweets ───
    if (categoryName.contains('شیرینی و محەلەبی')) return [const Color(0xFFAB56BA), const Color(0xFF8564C0)];
    if (categoryName.contains('کریپ')) return [const Color(0xFFFF9B7D), const Color(0xFFFF7A52)];
    if (categoryName.contains('شەربەتی فرێش') || categoryName.contains('شەربەت')) return [const Color(0xFFFFCA28), const Color(0xFFFFA726)];
    if (categoryName.contains('مێڵک شەیک') || categoryName.contains('شەیک')) return [const Color(0xFFF4A8C4), const Color(0xFFEC7DA2)];
    if (categoryName.contains('خواردنەوەی گەرم') || categoryName.contains('قاوە') || categoryName.contains('چا')) return [const Color(0xFF947E6E), const Color(0xFF806256)];
    if (categoryName.contains('خواردنەوە گازیەکان') || categoryName.contains('گازی')) return [const Color(0xFF6EBC72), const Color(0xFF56AE5C)];
    if (categoryName.contains('ئایس کۆفێ') || categoryName.contains('کۆفێ')) return [const Color(0xFF8298A4), const Color(0xFF6C8494)];
    if (categoryName.contains('کونافە')) return [const Color(0xFFFFB300), const Color(0xFFE69100)];
    if (categoryName.contains('مۆکتێل')) return [const Color(0xFFEC4882), const Color(0xFFAB56BA)];
    if (categoryName.contains('دۆندرمە')) return [const Color(0xFF38B8F0), const Color(0xFF19A8EE)];
    if (categoryName.contains('کێک')) return [const Color(0xFFFFD664), const Color(0xFFFFCA28)];
    if (categoryName.contains('قاپی میوەکان') || categoryName.contains('میوە')) return [const Color(0xFFE56060), const Color(0xFFDB6060)];
    if (categoryName.contains('ڕازاندنەوە')) return [const Color(0xFF6A78C0), const Color(0xFF5664B0)];
    if (categoryName.contains('شیرینی')) return [const Color(0xFFAB56BA), const Color(0xFF8564C0)];
    // ─── Fast Food ───
    if (categoryName.contains('شاورما')) return [const Color(0xFFE53935), const Color(0xFFC62828)];
    if (categoryName.contains('بەرگر')) return [const Color(0xFFBF360C), const Color(0xFF8D1A00)];
    if (categoryName.contains('کنتاکی')) return [const Color(0xFFD32F2F), const Color(0xFFB71C1C)];
    if (categoryName.contains('سنگی مریشک') || categoryName.contains('سنگی')) return [const Color(0xFF5D4037), const Color(0xFF3E2723)];
    if (categoryName.contains('شیش تاوق') || categoryName.contains('شیش')) return [const Color(0xFFFFB300), const Color(0xFFF57F17)];
    if (categoryName.contains('فەلافل')) return [const Color(0xFF558B2F), const Color(0xFF33691E)];
    if (categoryName.contains('فنگر')) return [const Color(0xFFFFC107), const Color(0xFFFF8F00)];
    if (categoryName.contains('موقەبلات')) return [const Color(0xFF66BB6A), const Color(0xFF388E3C)];
    if (categoryName.contains('پیتزا')) return [const Color(0xFFE53935), const Color(0xFFAD1457)];
    if (categoryName.contains('پاستا')) return [const Color(0xFFFF7043), const Color(0xFFE64A19)];
    if (categoryName.contains('وەجبەکان') || categoryName.contains('وەجبە')) return [const Color(0xFF7E57C2), const Color(0xFF512DA8)];
    if (categoryName.contains('ریزۆ') || categoryName.contains('بریانی')) return [const Color(0xFFBCAAA4), const Color(0xFF8D6E63)];
    if (categoryName.contains('ستاف')) return [const Color(0xFF90A4AE), const Color(0xFF607D8B)];
    return [const Color(0xFF8498EE), const Color(0xFF947CBC)];
  }

  // Get item emoji based on category
  String _getItemEmoji(String categoryName) {
    // ─── Café / Sweets ───
    if (categoryName.contains('شیرینی و محەلەبی')) return '🍮';
    if (categoryName.contains('کریپ')) return '🥞';
    if (categoryName.contains('شەربەتی فرێش') || categoryName.contains('شەربەت')) return '🍊';
    if (categoryName.contains('مێڵک شەیک') || categoryName.contains('شەیک')) return '🥛';
    if (categoryName.contains('خواردنەوەی گەرم') || categoryName.contains('قاوە') || categoryName.contains('چا')) return '☕';
    if (categoryName.contains('خواردنەوە گازیەکان') || categoryName.contains('گازی')) return '🥤';
    if (categoryName.contains('ئایس کۆفێ') || categoryName.contains('کۆفێ')) return '🧋';
    if (categoryName.contains('کونافە')) return '🍯';
    if (categoryName.contains('مۆکتێل')) return '🍹';
    if (categoryName.contains('دۆندرمە')) return '🍦';
    if (categoryName.contains('کێک')) return '🎂';
    if (categoryName.contains('قاپی میوەکان') || categoryName.contains('میوە')) return '🍇';
    if (categoryName.contains('ڕازاندنەوە')) return '🧃';
    if (categoryName.contains('شیرینی')) return '🧁';
    // ─── Fast Food ───
    if (categoryName.contains('شاورما')) return '🥙';
    if (categoryName.contains('بەرگر')) return '🍔';
    if (categoryName.contains('کنتاکی')) return '🍗';
    if (categoryName.contains('سنگی مریشک') || categoryName.contains('سنگی')) return '🍖';
    if (categoryName.contains('شیش تاوق') || categoryName.contains('شیش')) return '🍢';
    if (categoryName.contains('فەلافل')) return '🧆';
    if (categoryName.contains('فنگر')) return '🍟';
    if (categoryName.contains('موقەبلات')) return '🥗';
    if (categoryName.contains('پیتزا')) return '🍕';
    if (categoryName.contains('پاستا')) return '🍝';
    if (categoryName.contains('وەجبەکان') || categoryName.contains('وەجبە')) return '🍱';
    if (categoryName.contains('ریزۆ') || categoryName.contains('بریانی')) return '🍚';
    if (categoryName.contains('ستاف')) return '👨‍🍳';
    return '🍽️';
  }

  String _getImageUrl(MenuItem item) {
    final baseUrl = Provider.of<AppProvider>(context, listen: false).api.baseUrl;
    return '$baseUrl/api/menu/items/${item.id}/image?v=${item.imageChecksum}';
  }

  Widget _gradientFallback(List<Color> gradientColors, String emoji) {
    final isMobile = MediaQuery.of(context).size.width < 500;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(10),
          topRight: Radius.circular(10),
        ),
      ),
      child: Center(
        child: Text(emoji, style: TextStyle(fontSize: isMobile ? 22 : 30)),
      ),
    );
  }

  Widget _menuItemCard(
      MenuItem item, AppProvider provider, TextStyle textStyle) {
    final List<Color> gradientColors;
    if (item.buttonColor != null && item.buttonColor!.isNotEmpty) {
      final c = _parseHexColor(item.buttonColor);
      final hsl = HSLColor.fromColor(c);
      final darkened = hsl.withLightness((hsl.lightness - 0.15).clamp(0.0, 1.0)).toColor();
      gradientColors = [c, darkened];
    } else {
      gradientColors = _getCategoryGradientColors(item.categoryName);
    }
    final emoji = _getItemEmoji(item.categoryName);
    final sw = MediaQuery.of(context).size.width;
    final isMobileCard = sw < 500;
    final nameFontSize = isMobileCard ? 10.0 : sw < 650 ? 12.0 : sw < 850 ? 12.0 : 11.0;
    final priceFontSize = isMobileCard ? 11.0 : sw < 650 ? 13.0 : 12.0;

    return GestureDetector(
      onTap: () async {
        // Auto-create new plate if current has sent items (same as WPF EnsureNewPlateIfNeeded)
        if (provider.enableGroupOrdering && provider.currentOrder != null) {
          final currentGroupHasSentItems = provider.currentOrder!.items.any(
              (i) => i.groupNumber == _currentGroupNumber && (i.itemStatus == '1' || i.itemStatus.toLowerCase() == 'true'));
          if (currentGroupHasSentItems) {
            setState(() => _currentGroupNumber++);
          }
        }
        final ok = await provider.addItemToOrder(item, groupNumber: _currentGroupNumber);
        if (!ok && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(provider.error ?? 'Failed to add item'), backgroundColor: Colors.red),
          );
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            // Top 65%: image if available, otherwise gradient+emoji fallback
            Expanded(
              flex: isMobileCard ? 53 : 65,
              child: Stack(
                children: [
                  if (item.hasImage)
                    ClipRRect(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(10),
                        topRight: Radius.circular(10),
                      ),
                      child: CachedNetworkImage(
                        imageUrl: _getImageUrl(item),
                        cacheKey: 'menu_${item.id}_${item.imageChecksum}',
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        httpHeaders: const {'X-Api-Key': 'IsphESTrtKNuQcGZfj4eL8O7wgUXFkYxAlHz6qCW'},
                        fadeInDuration: const Duration(milliseconds: 150),
                        placeholder: (_, __) => _gradientFallback(gradientColors, emoji),
                        errorWidget: (_, __, ___) => _gradientFallback(gradientColors, emoji),
                        memCacheWidth: 200,
                      ),
                    )
                  else
                    _gradientFallback(gradientColors, emoji),
                  if (item.isOffer)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('عرض',
                            style: textStyle.copyWith(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                ],
              ),
            ),
            // Bottom 35%: name + price + sides button
            Expanded(
              flex: isMobileCard ? 47 : 35,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(4),
                child: Row(
                  textDirection: TextDirection.ltr,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sides button (left side)
                    GestureDetector(
                      onTap: () async {
                        // Check if item already exists as pending in order
                        OrderItem? existingItem;
                        if (provider.currentOrder != null) {
                          final pending = provider.currentOrder!.items.where(
                            (i) => i.itemId == item.id &&
                                   (i.itemStatus == '0' || i.itemStatus.toLowerCase() == 'false' || i.itemStatus.toLowerCase() == 'pending'),
                          );
                          if (pending.isNotEmpty) {
                            existingItem = pending.last;
                          }
                        }

                        if (existingItem != null) {
                          // Item already in order — just open sides dialog
                          if (mounted) {
                            _showSidesDialog(existingItem, provider, textStyle);
                          }
                        } else {
                          // Item not in order — add it first, then open sides
                          if (provider.enableGroupOrdering && provider.currentOrder != null) {
                            final currentGroupHasSentItems = provider.currentOrder!.items.any(
                                (i) => i.groupNumber == _currentGroupNumber && (i.itemStatus == '1' || i.itemStatus.toLowerCase() == 'true'));
                            if (currentGroupHasSentItems) {
                              setState(() => _currentGroupNumber++);
                            }
                          }
                          final ok = await provider.addItemToOrder(item, groupNumber: _currentGroupNumber);
                          if (!ok && mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(provider.error ?? 'Failed to add item'), backgroundColor: Colors.red),
                            );
                            return;
                          }
                          if (provider.currentOrder != null && mounted) {
                            final orderItem = provider.currentOrder!.items.lastWhere(
                              (i) => i.itemId == item.id,
                              orElse: () => provider.currentOrder!.items.last,
                            );
                            _showSidesDialog(orderItem, provider, textStyle);
                          }
                        }
                      },
                      child: Container(
                        width: isMobileCard ? 24 : 28,
                        height: isMobileCard ? 24 : 28,
                        margin: const EdgeInsets.only(right: 4, top: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFF8B5CF6),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Center(
                          child: Text('✏️', style: TextStyle(fontSize: isMobileCard ? 12 : 14)),
                        ),
                      ),
                    ),
                    // Name + price
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: textStyle.copyWith(
                                fontSize: nameFontSize,
                                fontWeight: FontWeight.bold,
                                color: Colors.black),
                            textDirection: TextDirection.rtl,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${item.price.toStringAsFixed(0)}',
                            style: textStyle.copyWith(
                              fontSize: priceFontSize,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF667eea),
                            ),
                            textDirection: TextDirection.rtl,
                          ),
                        ],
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

  // Order panel - matches WPF right panel
  Widget _buildOrderPanel(AppProvider provider, TemporaryOrder? order,
      RestaurantTable? table, TextStyle ts, {bool headerOnly = false}) {
    final isSent = (String status) =>
        status == 'Sent' || status == '1' || status == 'True';
    final pendingItems = order?.items
            .where((i) => !isSent(i.itemStatus))
            .toList() ??
        [];

    final isMobile = MediaQuery.of(context).size.width < 500;
    return Column(
      mainAxisSize: headerOnly ? MainAxisSize.min : MainAxisSize.max,
      children: [
        // Header
        Container(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    height: isMobile ? 36 : 45,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('🍽️', style: TextStyle(fontSize: 14)),
                        const SizedBox(width: 8),
                        Text(table?.tableName ?? 'مێز',
                            style: ts.copyWith(
                                color: Colors.white,
                                fontSize: isMobile ? 13 : 15,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ),
              if (provider.enableGroupOrdering) ...[
                const SizedBox(width: 5),
                // Plate button — matches WPF NewPlateButton
                GestureDetector(
                  onTap: () => setState(() => _currentGroupNumber++),
                  child: Container(
                    height: isMobile ? 36 : 45,
                    width: isMobile ? 90 : 112,
                    decoration: BoxDecoration(
                      color: const Color(0xFF11998e),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_circle_rounded,
                            color: const Color(0xFFFFAA00), size: isMobile ? 20 : 26),
                        const SizedBox(width: 5),
                        Text('قاپ ($_currentGroupNumber)',
                            style: ts.copyWith(
                                color: Colors.white,
                                fontSize: isMobile ? 11 : 13,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        // Order Items List — grouped by plate
        if (!headerOnly) Expanded(
          child: order == null || order.items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('🛒', style: TextStyle(fontSize: isMobile ? 30 : 45)),
                      SizedBox(height: isMobile ? 8 : 15),
                      Text('هیچ داواکاریەک نییە',
                          style: ts.copyWith(
                              fontSize: isMobile ? 14 : 18,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1A202C))),
                      const SizedBox(height: 8),
                      Text('خواردن و خواردنەوە داوابکە',
                          style: ts.copyWith(
                              fontSize: isMobile ? 12 : 14,
                              color: const Color(0xFF718096))),
                    ],
                  ),
                )
              : provider.enableGroupOrdering
                  ? _buildGroupedOrderList(order, isSent, provider, ts)
                  : _buildFlatOrderList(order, isSent, provider, ts),
        ),

        // Summary + Buttons — always visible at bottom
        if (order != null && order.items.isNotEmpty)
          Container(
            margin: const EdgeInsets.all(5),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFEDF2F7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Price breakdown
                Builder(builder: (_) {
                  final subtotal = order.totalAmount;
                  final serviceAmount = subtotal * provider.serviceChargeRate;
                  final taxAmount = subtotal * provider.taxRate;
                  final grandTotal = subtotal + serviceAmount + taxAmount;
                  final hasCharges = provider.serviceChargeRate > 0 || provider.taxRate > 0;

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasCharges) ...[
                        // Subtotal
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('کۆی بڕگەکان',
                                style: ts.copyWith(fontSize: 13, color: const Color(0xFF4A5568))),
                            Text('${subtotal.toStringAsFixed(0)} دینار',
                                style: ts.copyWith(fontSize: 13, color: const Color(0xFF4A5568))),
                          ],
                        ),
                        if (provider.serviceChargeRate > 0) ...[
                          const SizedBox(height: 3),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('خزمەتگوزاری (${(provider.serviceChargeRate * 100).toStringAsFixed(0)}%)',
                                  style: ts.copyWith(fontSize: 13, color: const Color(0xFF4A5568))),
                              Text('${serviceAmount.toStringAsFixed(0)} دینار',
                                  style: ts.copyWith(fontSize: 13, color: const Color(0xFF4A5568))),
                            ],
                          ),
                        ],
                        if (provider.taxRate > 0) ...[
                          const SizedBox(height: 3),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('باج (${(provider.taxRate * 100).toStringAsFixed(0)}%)',
                                  style: ts.copyWith(fontSize: 13, color: const Color(0xFF4A5568))),
                              Text('${taxAmount.toStringAsFixed(0)} دینار',
                                  style: ts.copyWith(fontSize: 13, color: const Color(0xFF4A5568))),
                            ],
                          ),
                        ],
                        const Divider(height: 10, thickness: 1, color: Color(0xFFCBD5E0)),
                      ],
                      // Grand total
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('کۆی گشتی',
                              style: ts.copyWith(
                                  fontSize: isMobile ? 14 : 16,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF1A202C))),
                          Text(
                            '${grandTotal.toStringAsFixed(0)} دینار',
                            style: ts.copyWith(
                              fontSize: isMobile ? 14 : 16,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF667eea),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                }),
                const SizedBox(height: 8),
                // TakeAway + Delete pending buttons
                Row(
                  children: [
                    // TakeAway button (سەفەری) — moved to top position
                    Expanded(
                      child: SizedBox(
                        height: isMobile ? 34 : 40,
                        child: ElevatedButton.icon(
                          onPressed: order.items.isEmpty || _isSendingToKitchen
                              ? null
                              : () => _takeAway(provider, order, pendingItems, ts),
                          icon: const Text('🛍️',
                              style: TextStyle(fontSize: 14)),
                          label: Text('سەفەری',
                              style: ts.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFF59E0B),
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: const Color(0xFFCBD5E0),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Delete pending items button (سڕینەوە)
                    Expanded(
                      child: SizedBox(
                        height: isMobile ? 34 : 40,
                        child: ElevatedButton.icon(
                          onPressed: pendingItems.isEmpty
                              ? null
                              : () =>
                                  _deletePendingItems(provider, pendingItems, ts),
                          icon: const Text('🗑️',
                              style: TextStyle(fontSize: 14)),
                          label: Text('سڕینەوە',
                              style: ts.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFEF4444),
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: const Color(0xFFCBD5E0),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                // Print Invoice button — only when enabled in settings
                if (provider.enableTabletInvoice && order.items.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: isMobile ? 34 : 40,
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: (_invoicePrinted || _isPrintingInvoice || pendingItems.isNotEmpty)
                          ? null
                          : () => _printInvoice(provider, ts),
                      icon: const Text('🧾', style: TextStyle(fontSize: 14)),
                      label: Text(
                        _invoicePrinted ? 'وەسڵ چاپکرا' : 'چاپکردنی وەسڵ',
                        style: ts.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _invoicePrinted
                            ? const Color(0xFF9CA3AF)
                            : const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: const Color(0xFFCBD5E0),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
                // Send to kitchen button (ناردن) — moved to bottom position
                const SizedBox(height: 8),
                SizedBox(
                  height: isMobile ? 34 : 40,
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: pendingItems.isEmpty || _isSendingToKitchen
                        ? null
                        : () => _sendToKitchen(provider, order, ts),
                    icon: const Text('💾', style: TextStyle(fontSize: 14)),
                    label: Text('ناردن',
                        style: ts.copyWith(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF667eea),
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: const Color(0xFFCBD5E0),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // Send pending items to kitchen
  void _sendToKitchen(
      AppProvider provider, TemporaryOrder order, TextStyle ts) async {
    if (_isSendingToKitchen) return;
    setState(() => _isSendingToKitchen = true);
    try {
      final staffName = provider.currentUser?.fullName ?? '';
      final result = await provider.api.sendToKitchen(order.tempOrderId, staffName);
      final foodOrderNumber = result['foodOrderNumber'] ?? 0;
      final printed = result['printed'] ?? false;
      final error = result['error'] as String?;

      if (printed) {
        // Print confirmed — reload order to reflect sent status
        await provider.loadOrderForTable(provider.selectedTableId!);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  foodOrderNumber > 0
                      ? 'داواکارییەکان نێردران بۆ چێشتخانە - ژمارە: $foodOrderNumber'
                      : 'هیچ بڕگەیەکی نوێ نییە بۆ ناردن',
                  style: ts),
              backgroundColor: foodOrderNumber > 0
                  ? const Color(0xFF10B981)
                  : const Color(0xFFF59E0B),
            ),
          );
        }
      } else if (error != null) {
        // Print FAILED — items remain pending, waiter can retry
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'چاپکردن سەرکەوتوو نەبوو! دووبارە هەوڵ بدەرەوە',
                  style: ts),
              backgroundColor: const Color(0xFFEF4444),
              duration: const Duration(seconds: 5),
            ),
          );
        }
      } else {
        // No pending items
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('هیچ بڕگەیەکی نوێ نییە بۆ ناردن', style: ts),
              backgroundColor: const Color(0xFFF59E0B),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('هەڵە لە ناردنی ئۆردەر: $e', style: ts),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSendingToKitchen = false);
    }
  }

  // TakeAway: send pending to kitchen + process payment in one action
  void _takeAway(AppProvider provider, TemporaryOrder order,
      List<OrderItem> pendingItems, TextStyle ts) async {
    if (_isSendingToKitchen) return;
    setState(() => _isSendingToKitchen = true);
    try {
      if (pendingItems.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('هیچ بڕگەیەکی نوێ نییە بۆ ناردن', style: ts),
              backgroundColor: const Color(0xFFF59E0B),
            ),
          );
        }
        return;
      }
      // Add "سەفەری" note to each pending item so kitchen paper shows it
      for (final item in pendingItems) {
        final existingNotes = (item.notes ?? '').trim();
        final takeAwayNote = existingNotes.isEmpty
            ? 'سەفەری / Take Away'
            : '$existingNotes | سەفەری / Take Away';
        await provider.api.updateItemNotes(item.tempOrderDetailId, takeAwayNote);
      }
      final staffName = provider.currentUser?.fullName ?? '';
      final result = await provider.api.sendToKitchen(order.tempOrderId, staffName, isTakeAway: true);
      final foodOrderNumber = result['foodOrderNumber'] ?? 0;
      final printed = result['printed'] ?? false;

      await provider.loadOrderForTable(provider.selectedTableId!);

      if (mounted) {
        if (printed && foodOrderNumber > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'سەفەری نێردرا بۆ چێشتخانە - ژمارە: $foodOrderNumber',
                  style: ts),
              backgroundColor: const Color(0xFF10B981),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('سەفەری نێردرا بۆ چێشتخانە', style: ts),
              backgroundColor: const Color(0xFF10B981),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('هەڵە: $e', style: ts),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSendingToKitchen = false);
    }
  }

  // Print customer invoice
  void _printInvoice(AppProvider provider, TextStyle ts) async {
    if (_isPrintingInvoice || _invoicePrinted) return;
    setState(() => _isPrintingInvoice = true);
    try {
      final success = await provider.printInvoice();
      if (mounted) {
        setState(() {
          if (success) _invoicePrinted = true;
          _isPrintingInvoice = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                success ? 'وەسڵ چاپکرا' : '${provider.error ?? "هەڵە لە چاپکردن"}',
                style: ts,
                maxLines: 3),
            backgroundColor: success
                ? const Color(0xFF10B981)
                : const Color(0xFFEF4444),
            duration: Duration(seconds: success ? 3 : 8),
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _isPrintingInvoice = false);
    }
  }

  // Delete only pending (unsent) items — no confirmation needed
  void _deletePendingItems(
      AppProvider provider, List<OrderItem> pendingItems, TextStyle ts) async {
    for (final item in pendingItems) {
      await provider.removeItem(item.tempOrderDetailId);
    }
  }

  bool _isItemSent(String status) =>
      status == 'Sent' || status == '1' || status == 'True';

  // 8-color rotation for plate headers — matches WPF GetGroupColor
  Color _getGroupColor(int groupNumber) {
    const colors = [
      Color(0xFF667EEA), // Purple/Blue
      Color(0xFF10B981), // Green
      Color(0xFFF97316), // Orange
      Color(0xFFEC4899), // Pink
      Color(0xFF0EA5E9), // Sky Blue
      Color(0xFFA855F7), // Purple
      Color(0xFF22C55E), // Emerald
      Color(0xFFFB923C), // Light Orange
    ];
    final idx = groupNumber > 0 ? (groupNumber - 1) % colors.length : 0;
    return colors[idx];
  }

  // Merge display items: combine rows with same item+group+status+notes+sides into one
  // into one line with summed quantity. Keeps original data untouched — returns new list.
  List<OrderItem> _mergeDisplayItems(List<OrderItem> items) {
    final keyOrder = <String>[];
    final mergedQty = <String, double>{};
    final firstItem = <String, OrderItem>{};

    for (final item in items) {
      final sidesKey = (List<OrderSide>.from(item.sides)
            ..sort((a, b) => a.sideId.compareTo(b.sideId)))
          .map((s) => '${s.sideId}:${s.quantity}')
          .join(',');
      final key =
          '${item.itemId}_${item.groupNumber}_${item.itemStatus}_${item.notes ?? ''}_$sidesKey';

      if (firstItem.containsKey(key)) {
        mergedQty[key] = mergedQty[key]! + item.quantity;
      } else {
        keyOrder.add(key);
        firstItem[key] = item;
        mergedQty[key] = item.quantity;
      }
    }

    return keyOrder.map((key) {
      final src = firstItem[key]!;
      final qty = mergedQty[key]!;
      return OrderItem(
        tempOrderDetailId: src.tempOrderDetailId,
        tempOrderId: src.tempOrderId,
        itemId: src.itemId,
        itemName: src.itemName,
        price: src.price,
        quantity: qty,
        itemStatus: src.itemStatus,
        groupNumber: src.groupNumber,
        notes: src.notes,
        isOffer: src.isOffer,
        sides: src.sides,
      );
    }).toList();
  }

  // Build grouped order list — matches WPF POSControl behavior exactly
  Widget _buildGroupedOrderList(TemporaryOrder order,
      bool Function(String) isSent, AppProvider provider, TextStyle ts) {
    final isSentStatus =
        (String s) => s == 'Sent' || s == '1' || s == 'True';
    final isPending = (String s) => !isSentStatus(s);

    // Split items into pending (new) and sent
    final allItems = order.items.map((item) {
      final gn = item.groupNumber < 1 ? 1 : item.groupNumber;
      return OrderItem(
        tempOrderDetailId: item.tempOrderDetailId,
        tempOrderId: item.tempOrderId,
        itemId: item.itemId,
        itemName: item.itemName,
        price: item.price,
        quantity: item.quantity,
        itemStatus: item.itemStatus,
        groupNumber: gn,
        notes: item.notes,
        isOffer: item.isOffer,
        sides: item.sides,
      );
    }).toList();

    final pendingItems =
        allItems.where((i) => isPending(i.itemStatus)).toList()
          ..sort((a, b) => b.tempOrderDetailId.compareTo(a.tempOrderDetailId));
    final sentItems =
        allItems.where((i) => isSentStatus(i.itemStatus)).toList()
          ..sort((a, b) => b.tempOrderDetailId.compareTo(a.tempOrderDetailId));

    final widgets = <Widget>[];

    // Collect all group numbers for move dialog
    final allGroupNumbers = <int>{};
    for (final item in allItems) {
      allGroupNumbers.add(item.groupNumber);
    }
    final allGroups = allGroupNumbers.toList()..sort();

    // Helper to build a group section
    void buildGroupSection(List<OrderItem> items) {
      final groups = <int, List<OrderItem>>{};
      for (final item in items) {
        groups.putIfAbsent(item.groupNumber, () => []).add(item);
      }
      final sortedKeys = groups.keys.toList()..sort();

      for (final groupNum in sortedKeys) {
        final mergedGroupItems = _mergeDisplayItems(groups[groupNum]!);
        final groupColor = _getGroupColor(groupNum);
        final isCurrentPlate = groupNum == _currentGroupNumber;

        // Plate header — DragTarget to receive items
        widgets.add(DragTarget<OrderItem>(
          onWillAcceptWithDetails: (details) => details.data.groupNumber != groupNum,
          onAcceptWithDetails: (details) {
            provider.moveItemToGroup(details.data.tempOrderDetailId, groupNum);
          },
          builder: (context, candidateData, rejectedData) {
            final isHovering = candidateData.isNotEmpty;
            return GestureDetector(
              onTap: () => setState(() => _currentGroupNumber = groupNum),
              child: Container(
                margin: const EdgeInsets.only(bottom: 2, top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isHovering ? Colors.white : groupColor,
                  borderRadius: BorderRadius.circular(6),
                  border: isHovering
                      ? Border.all(color: groupColor, width: 3)
                      : isCurrentPlate
                          ? Border.all(color: Colors.white, width: 3)
                          : null,
                ),
                child: Row(
                  children: [
                    Text(isHovering ? '📥' : '🍽️', style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 6),
                    Text(
                      isHovering
                          ? 'بیهێنە بۆ قاپ $groupNum'
                          : 'قاپ $groupNum',
                      style: ts.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isHovering ? groupColor : Colors.white),
                    ),
                    const Spacer(),
                    if (isCurrentPlate && !isHovering)
                      Container(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(50),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('چالاک',
                            style:
                                ts.copyWith(fontSize: 10, color: Colors.white)),
                      ),
                  ],
                ),
              ),
            );
          },
        ));

        // Items in this group (merged)
        // Mobile: long-press shows move dialog; Tablet: drag-and-drop
        final isMobileView = MediaQuery.of(context).size.width < 500;
        for (final item in mergedGroupItems) {
          if (isMobileView) {
            // Mobile: long-press to show move-to-plate dialog
            widgets.add(GestureDetector(
              onLongPress: () => _showMoveToPlateDialog(item, allGroups, provider, ts),
              child: _orderItemTile(item, isSent(item.itemStatus), provider, ts),
            ));
          } else {
            // Tablet: drag-and-drop — each item is both draggable AND a drop target
            // so you can drop onto any item in another plate, not just the header
            widgets.add(DragTarget<OrderItem>(
              onWillAcceptWithDetails: (details) => details.data.groupNumber != groupNum,
              onAcceptWithDetails: (details) {
                provider.moveItemToGroup(details.data.tempOrderDetailId, groupNum);
              },
              builder: (context, candidateData, rejectedData) {
                final isHovering = candidateData.isNotEmpty;
                return LongPressDraggable<OrderItem>(
                  data: item,
                  delay: const Duration(milliseconds: 300),
                  feedback: Material(
                    elevation: 6,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 200,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF667eea), width: 2),
                      ),
                      child: Text(item.itemName,
                          style: ts.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1A202C))),
                    ),
                  ),
                  childWhenDragging: Opacity(
                    opacity: 0.4,
                    child: _orderItemTile(item, isSent(item.itemStatus), provider, ts),
                  ),
                  child: Container(
                    decoration: isHovering
                        ? BoxDecoration(
                            border: Border.all(color: _getGroupColor(groupNum), width: 2),
                            borderRadius: BorderRadius.circular(6),
                          )
                        : null,
                    child: _orderItemTile(item, isSent(item.itemStatus), provider, ts),
                  ),
                );
              },
            ));
          }
        }
      }
    }

    // Pending items first (top), then sent items below
    if (pendingItems.isNotEmpty) buildGroupSection(pendingItems);
    if (sentItems.isNotEmpty) buildGroupSection(sentItems);

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      children: widgets,
    );
  }

  // Build flat order list — no group headers (when group ordering is disabled)
  Widget _buildFlatOrderList(TemporaryOrder order,
      bool Function(String) isSent, AppProvider provider, TextStyle ts) {
    final isSentStatus = (String s) => s == 'Sent' || s == '1' || s == 'True';
    final sorted = List<OrderItem>.from(order.items)
      ..sort((a, b) {
        final aSent = isSentStatus(a.itemStatus) ? 1 : 0;
        final bSent = isSentStatus(b.itemStatus) ? 1 : 0;
        if (aSent != bSent) return aSent.compareTo(bSent);
        return b.tempOrderDetailId.compareTo(a.tempOrderDetailId);
      });
    final merged = _mergeDisplayItems(sorted);
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      itemCount: merged.length,
      itemBuilder: (context, index) {
        final item = merged[index];
        return _orderItemTile(item, isSent(item.itemStatus), provider, ts);
      },
    );
  }

  // ─── Sides Selection Dialog — matches WPF SidesSelectionDialog ───
  void _showSidesDialog(
      OrderItem item, AppProvider provider, TextStyle ts) async {
    // Load available sides from API
    List<Side> allSides = [];
    try {
      allSides = await provider.api.getSides();
    } catch (_) {}

    // Get unique categories from sides with names
    final categoryMap = <int, String>{};
    for (final s in allSides) {
      if (!categoryMap.containsKey(s.categoryId)) {
        final cat = provider.categories
            .where((c) => c.id == s.categoryId)
            .firstOrNull;
        categoryMap[s.categoryId] = cat?.name ?? 'Cat ${s.categoryId}';
      }
    }

    final int qty = item.quantity.round();
    final bool isMultiItem = qty > 1;

    // Per-item sides and notes (for multi-item mode)
    final itemSidesList = List.generate(qty, (_) => <int, int>{});
    final itemNoteControllers = List.generate(qty, (_) => TextEditingController());

    // For single item, pre-fill existing data
    if (!isMultiItem) {
      for (final s in item.sides) {
        itemSidesList[0][s.sideId] = s.quantity;
      }
      itemNoteControllers[0].text = item.notes ?? '';
    } else {
      // For multi-item, pre-fill first item with existing sides/notes
      for (final s in item.sides) {
        itemSidesList[0][s.sideId] = s.quantity;
      }
      itemNoteControllers[0].text = item.notes ?? '';
    }

    int currentItemIndex = 0;

    // Default to the item's own category (like WPF does)
    final menuItem = provider.menuItems
        .where((m) => m.id == item.itemId)
        .firstOrNull;
    int? filterCategoryId = menuItem?.categoryId;
    // If item's category has no sides, default to first category that has sides
    if (filterCategoryId != null && !categoryMap.containsKey(filterCategoryId)) {
      filterCategoryId = categoryMap.keys.isNotEmpty ? categoryMap.keys.first : null;
    }

    if (!mounted) return;

    // Helper: get selected sides summary for specific item
    String getSidesSummary(Map<int, int> sides) {
      if (sides.isEmpty) return '';
      return sides.keys.map((id) {
        final side = allSides.where((s) => s.sideId == id).firstOrNull;
        return side?.sideName ?? '';
      }).where((n) => n.isNotEmpty).join(' + ');
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final currentSides = itemSidesList[currentItemIndex];
          final filteredSides = filterCategoryId == null
              ? allSides
              : allSides.where((s) => s.categoryId == filterCategoryId).toList();

          return Directionality(
            textDirection: TextDirection.rtl,
            child: Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.all(20),
              child: Container(
                width: 850,
                height: 650,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(60),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // ── ROW 0: HEADER ──
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 25, vertical: 15),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                        ),
                        border: Border(
                          bottom: BorderSide(
                              color: Color(0xFFE5E7EB), width: 1),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF7ED),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Center(
                              child: Text('🍟',
                                  style: TextStyle(fontSize: 24)),
                            ),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${item.itemName} × $qty',
                                  style: ts.copyWith(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF1F2937)),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isMultiItem
                                      ? 'بڕگەی ${currentItemIndex + 1}: ${getSidesSummary(currentSides)}'
                                      : 'هەڵبژاردنی زیادەکان',
                                  style: ts.copyWith(
                                      fontSize: 14,
                                      color: const Color(0xFF6B7280)),
                                ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.pop(ctx),
                            child: Container(
                              width: 32, height: 32,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Center(
                                child: Text('✕',
                                    style: ts.copyWith(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF6B7280))),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── CATEGORIES — two rows ──
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 6),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF9FAFB),
                        border: Border(
                          bottom: BorderSide(
                              color: Color(0xFFE5E7EB), width: 1),
                        ),
                      ),
                      child: SizedBox(
                        height: 150,
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              SizedBox(
                                height: 70,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children: [
                                    ...categoryMap.entries
                                        .toList()
                                        .take((categoryMap.length / 2).ceil())
                                        .map((e) => _sideCategoryBtn(
                                              e.value,
                                              _getCategoryEmoji(e.value),
                                              filterCategoryId == e.key,
                                              () => setDialogState(() =>
                                                  filterCategoryId = e.key),
                                              ts,
                                            )),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 5),
                              if (categoryMap.length > (categoryMap.length / 2).ceil())
                                SizedBox(
                                  height: 70,
                                  child: ListView(
                                    scrollDirection: Axis.horizontal,
                                    children: [
                                      ...categoryMap.entries
                                          .toList()
                                          .skip((categoryMap.length / 2).ceil())
                                          .map((e) => _sideCategoryBtn(
                                                e.value,
                                                _getCategoryEmoji(e.value),
                                                filterCategoryId == e.key,
                                                () => setDialogState(() =>
                                                    filterCategoryId = e.key),
                                                ts,
                                              )),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // ── SIDES GRID + NOTES (side by side when multi-item) ──
                    Expanded(
                      child: isMultiItem
                        ? Row(
                            children: [
                              // LEFT: Sides grid
                              Expanded(
                                flex: 3,
                                child: filteredSides.isEmpty
                                    ? Center(
                                        child: Text('هیچ زیادەیەک نییە',
                                            style: ts.copyWith(
                                                color: Colors.grey, fontSize: 14)))
                                    : GridView.builder(
                                        padding: const EdgeInsets.all(8),
                                        gridDelegate:
                                            const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 3,
                                          childAspectRatio: 0.85,
                                          crossAxisSpacing: 8,
                                          mainAxisSpacing: 8,
                                        ),
                                        itemCount: filteredSides.length,
                                        itemBuilder: (_, i) =>
                                            _buildSideCard(filteredSides[i], currentSides, categoryMap, allSides, setDialogState, ts),
                                      ),
                              ),
                              // Divider
                              Container(width: 1, color: const Color(0xFFE5E7EB)),
                              // RIGHT: Multi-item notes
                              Expanded(
                                flex: 2,
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: ListView.builder(
                                        padding: const EdgeInsets.all(6),
                                        itemCount: qty,
                                        itemBuilder: (_, i) {
                                          final isActive = i == currentItemIndex;
                                          final sidesText = getSidesSummary(itemSidesList[i]);
                                          return GestureDetector(
                                            onTap: () => setDialogState(() => currentItemIndex = i),
                                            child: Container(
                                              margin: const EdgeInsets.only(bottom: 6),
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: isActive
                                                      ? const Color(0xFF667eea)
                                                      : const Color(0xFFD1D5DB),
                                                  width: isActive ? 2 : 1,
                                                ),
                                                color: Colors.white,
                                              ),
                                              padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: SizedBox(
                                                          height: 35,
                                                          child: TextField(
                                                            controller: itemNoteControllers[i],
                                                            onTap: () => setDialogState(() => currentItemIndex = i),
                                                            style: ts.copyWith(fontSize: 14),
                                                            maxLength: 200,
                                                            textDirection: TextDirection.rtl,
                                                            decoration: const InputDecoration(
                                                              counterText: '',
                                                              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                                              border: InputBorder.none,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      Container(
                                                        width: 26,
                                                        height: 26,
                                                        decoration: BoxDecoration(
                                                          color: isActive
                                                              ? const Color(0xFF667eea)
                                                              : const Color(0xFF9CA3AF),
                                                          borderRadius: BorderRadius.circular(13),
                                                        ),
                                                        child: Center(
                                                          child: Text('${i + 1}',
                                                              style: ts.copyWith(
                                                                  fontSize: 12,
                                                                  fontWeight: FontWeight.bold,
                                                                  color: Colors.white)),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  if (sidesText.isNotEmpty)
                                                    Padding(
                                                      padding: const EdgeInsets.only(top: 2),
                                                      child: Align(
                                                        alignment: AlignmentDirectional.topEnd,
                                                        child: Text(
                                                          '$sidesText ✓',
                                                          style: ts.copyWith(
                                                              fontSize: 12,
                                                              color: const Color(0xFF10B981)),
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    // Apply to All button
                                    GestureDetector(
                                      onTap: () {
                                        setDialogState(() {
                                          final sourceNote = itemNoteControllers[currentItemIndex].text;
                                          final sourceSides = Map<int, int>.from(itemSidesList[currentItemIndex]);
                                          for (int i = 0; i < qty; i++) {
                                            itemNoteControllers[i].text = sourceNote;
                                            itemSidesList[i] = Map<int, int>.from(sourceSides);
                                          }
                                        });
                                        ScaffoldMessenger.of(ctx).showSnackBar(
                                          SnackBar(
                                            content: Text('دانانی بۆ هەمووان ✓', style: ts),
                                            backgroundColor: const Color(0xFF3B82F6),
                                            duration: const Duration(seconds: 1),
                                          ),
                                        );
                                      },
                                      child: Container(
                                        height: 36,
                                        margin: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFDBEAFE),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            const Text('📋', style: TextStyle(fontSize: 14)),
                                            const SizedBox(width: 6),
                                            Text('دانانی بۆ هەمووان',
                                                style: ts.copyWith(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: const Color(0xFF1D4ED8))),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : filteredSides.isEmpty
                          ? Center(
                              child: Text('هیچ زیادەیەک نییە',
                                  style: ts.copyWith(
                                      color: Colors.grey, fontSize: 14)))
                          : GridView.builder(
                              padding: const EdgeInsets.all(8),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 5,
                                childAspectRatio: 0.85,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                              itemCount: filteredSides.length,
                              itemBuilder: (_, i) =>
                                  _buildSideCard(filteredSides[i], currentSides, categoryMap, allSides, setDialogState, ts),
                            ),
                    ),

                    // ── FOOTER — per-item note + buttons ──
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 10),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF9FAFB),
                        borderRadius: BorderRadius.only(
                          bottomLeft: Radius.circular(16),
                          bottomRight: Radius.circular(16),
                        ),
                        border: Border(
                          top: BorderSide(
                              color: Color(0xFFE5E7EB), width: 1),
                        ),
                      ),
                      child: Column(
                        children: [
                          // Single-item note (only when qty = 1)
                          if (!isMultiItem)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  Text('تێبینی:',
                                      style: ts.copyWith(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF374151))),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: SizedBox(
                                      height: 40,
                                      child: TextField(
                                        controller: itemNoteControllers[0],
                                        style: ts.copyWith(fontSize: 14),
                                        maxLength: 200,
                                        decoration: InputDecoration(
                                          counterText: '',
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8),
                                            borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8),
                                            borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
                                          ),
                                          filled: true,
                                          fillColor: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          // Action buttons
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => Navigator.pop(ctx),
                                  child: Container(
                                    height: 50,
                                    margin: const EdgeInsets.only(left: 5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF3F4F6),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.close,
                                            size: 18, color: Color(0xFF6B7280)),
                                        const SizedBox(width: 10),
                                        Text('پەشیمانبوونەوە',
                                            style: ts.copyWith(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                color: const Color(0xFF374151))),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () async {
                                    Navigator.pop(ctx);
                                    try {
                                      if (!isMultiItem) {
                                        // Single item — save sides + notes directly
                                        final sidesList = itemSidesList[0].entries
                                            .map((e) => {'sideID': e.key, 'quantity': e.value})
                                            .toList();
                                        final note = itemNoteControllers[0].text.trim();
                                        await provider.api.replaceSides(
                                            item.tempOrderDetailId, sidesList);
                                        await provider.api.updateItemNotes(
                                            item.tempOrderDetailId,
                                            note.isEmpty ? null : note);
                                      } else {
                                        // Multi-item — group by same customization, split if needed
                                        // Build customization key for each item
                                        final groups = <String, List<int>>{};
                                        for (int i = 0; i < qty; i++) {
                                          final note = itemNoteControllers[i].text.trim();
                                          final sidesKey = (itemSidesList[i].keys.toList()..sort()).join(',');
                                          final key = '$note||$sidesKey';
                                          groups.putIfAbsent(key, () => []).add(i);
                                        }

                                        final groupList = groups.values.toList();

                                        // First group: update original item
                                        final firstGroup = groupList[0];
                                        final firstIdx = firstGroup[0];
                                        final firstSides = itemSidesList[firstIdx].entries
                                            .map((e) => {'sideID': e.key, 'quantity': e.value})
                                            .toList();
                                        final firstNote = itemNoteControllers[firstIdx].text.trim();

                                        await provider.api.updateItemQuantity(
                                            item.tempOrderDetailId, firstGroup.length.toDouble());
                                        await provider.api.replaceSides(
                                            item.tempOrderDetailId, firstSides);
                                        await provider.api.updateItemNotes(
                                            item.tempOrderDetailId,
                                            firstNote.isEmpty ? null : firstNote);

                                        // Remaining groups: create new items
                                        for (int g = 1; g < groupList.length; g++) {
                                          final group = groupList[g];
                                          final idx = group[0];
                                          final sides = itemSidesList[idx].entries
                                              .map((e) => {'sideID': e.key, 'quantity': e.value})
                                              .toList();
                                          final note = itemNoteControllers[idx].text.trim();

                                          final newItem = await provider.api.addItemToOrder(
                                            provider.currentOrder!.tempOrderId,
                                            item.itemId,
                                            quantity: group.length.toDouble(),
                                            groupNumber: item.groupNumber,
                                            notes: note.isEmpty ? null : note,
                                            sides: sides,
                                          );
                                          // Note: sides are passed during creation
                                        }
                                      }
                                      await provider.loadOrderForTable(
                                          provider.selectedTableId!);
                                    } catch (_) {}
                                  },
                                  child: Container(
                                    height: 50,
                                    margin: const EdgeInsets.only(right: 5),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [Color(0xFF10B981), Color(0xFF059669)],
                                        begin: Alignment.centerLeft,
                                        end: Alignment.centerRight,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.check_circle,
                                            size: 18, color: Colors.white),
                                        const SizedBox(width: 10),
                                        Text('دڵنیاکردنەوە',
                                            style: ts.copyWith(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // Category button for sides dialog — matches WPF 120x65 with emoji + text
  Widget _buildSideCard(Side side, Map<int, int> currentSides,
      Map<int, String> categoryMap, List<Side> allSides,
      void Function(VoidCallback) setDialogState, TextStyle ts) {
    final isSelected = currentSides.containsKey(side.sideId);
    final sideCatName = categoryMap[side.categoryId] ?? '';
    final gradientColors = _getCategoryGradientColors(sideCatName);

    return GestureDetector(
      onTap: () {
        setDialogState(() {
          if (isSelected) {
            currentSides.remove(side.sideId);
          } else {
            currentSides[side.sideId] = 1;
          }
        });
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF10B981)
                : const Color(0xFFE2E8F0),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              flex: 55,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: gradientColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(10),
                    topRight: Radius.circular(10),
                  ),
                ),
                child: Center(
                  child: Text(
                    _getCategoryEmoji(sideCatName),
                    style: const TextStyle(fontSize: 28),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 45,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      side.sideName,
                      style: ts.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? const Color(0xFF10B981)
                            : const Color(0xFF1F2937),
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      side.additionalPrice > 0
                          ? '${side.additionalPrice.toStringAsFixed(0)} دینار'
                          : 'بێبەرامبەر',
                      style: ts.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isSelected
                            ? const Color(0xFF10B981)
                            : const Color(0xFF667eea),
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

  Widget _sideCategoryBtn(
      String label, String emoji, bool selected, VoidCallback onTap, TextStyle ts) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 120,
        height: 65,
        margin: const EdgeInsets.only(left: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF667eea) : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? const Color(0xFF667eea) : const Color(0xFFE5E7EB),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 2),
            Text(
              label,
              style: ts.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : const Color(0xFF1A202C),
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // Order item tile - matches WPF CreateOrderItemControlSafe
  Widget _orderItemTile(
      OrderItem item, bool sent, AppProvider provider, TextStyle ts) {
    final isMobile = MediaQuery.of(context).size.width < 500;
    final btnSize = isMobile ? 28.0 : 32.0;
    final btnIcon = isMobile ? 12.0 : 14.0;
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: EdgeInsets.all(isMobile ? 6 : 10),
      decoration: BoxDecoration(
        color: sent ? const Color(0xFFF0FDF4) : const Color(0xFFF7FAFC),
        border: Border.all(
          color: sent ? const Color(0xFF22C55E) : const Color(0xFF3B82F6),
          width: 1,
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        children: [
          // Row 1: Status + Name + Sides/Notes + Price on left
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Status icon
              Text(
                sent ? '✓ ' : '⚪ ',
                style: TextStyle(
                  fontSize: sent ? 14 : 12,
                  color: sent
                      ? const Color(0xFF22C55E)
                      : const Color(0xFF3B82F6),
                ),
              ),
              const SizedBox(width: 4),
              // Item name + sides + notes
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.itemName,
                        style: ts.copyWith(
                            fontSize: isMobile ? 13 : 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1A202C))),
                    // Sides
                    if (item.sides.isNotEmpty)
                      ...item.sides.map((s) => Text(
                            '  + ${s.sideName} (${s.quantity}x)',
                            style: ts.copyWith(
                                fontSize: isMobile ? 11 : 12,
                                fontStyle: FontStyle.italic,
                                color: const Color(0xFF6B7280)),
                          )),
                    // Sent timestamp
                    if (sent && item.sentTime != null)
                      Text(
                        '  🕐 ${item.sentTime!.year}-${item.sentTime!.month.toString().padLeft(2, '0')}-${item.sentTime!.day.toString().padLeft(2, '0')}  ${item.sentTime!.hour > 12 ? (item.sentTime!.hour - 12) : item.sentTime!.hour}:${item.sentTime!.minute.toString().padLeft(2, '0')} ${item.sentTime!.hour >= 12 ? 'PM' : 'AM'}',
                        style: ts.copyWith(
                            fontSize: isMobile ? 10 : 11,
                            color: const Color(0xFF2563EB)),
                      ),
                    // Notes
                    if (item.notes != null && item.notes!.isNotEmpty)
                      Text(
                        '  📝 ${item.notes}',
                        style: ts.copyWith(
                            fontSize: isMobile ? 10 : 11,
                            fontStyle: FontStyle.italic,
                            color: const Color(0xFFEA580C)),
                      ),
                  ],
                ),
              ),
              // Price on left (end in RTL) — top row
              Text(
                '${item.lineTotal.toStringAsFixed(0)}',
                style: ts.copyWith(
                    fontSize: isMobile ? 14 : 16,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF667eea)),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 4 : 6),
          // Row 2: Delete + Sides on right, +/- on left
          Row(
            children: [
              // Delete button — role-based for sent items (same as WPF)
              GestureDetector(
                onTap: () {
                  if (!sent) {
                    provider.removeItem(item.tempOrderDetailId);
                  } else if (provider.canDeleteSentItems) {
                    provider.cancelSentItem(item.tempOrderDetailId);
                  }
                },
                child: Container(
                  width: btnSize,
                  height: btnSize,
                  decoration: BoxDecoration(
                    color: sent
                        ? (provider.canDeleteSentItems
                            ? const Color(0xFFEF4444)
                            : const Color(0xFF9CA3AF))
                        : const Color(0xFFEF4444),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Center(
                    child: Text(
                      sent && !provider.canDeleteSentItems ? '🔒' : '🗑️',
                      style: TextStyle(fontSize: btnIcon, color: Colors.white),
                    ),
                  ),
                ),
              ),
              // Move item button
              GestureDetector(
                onTap: () => _showMoveItemDialog(item, provider, ts),
                child: Container(
                  width: btnSize,
                  height: btnSize,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0EA5E9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Center(
                    child: Text('📦', style: TextStyle(fontSize: btnIcon)),
                  ),
                ),
              ),
              // Customize sides button (only for pending)
              if (!sent)
                GestureDetector(
                  onTap: () => _showSidesDialog(item, provider, ts),
                  child: Container(
                    width: btnSize,
                    height: btnSize,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B5CF6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Center(
                      child: Text('✏️', style: TextStyle(fontSize: btnIcon)),
                    ),
                  ),
                ),
              const Spacer(),
              // Quantity controls
              if (!sent)
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: const Color(0xFFE2E8F0), width: 1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _qtyBtn(Icons.remove, () {
                        provider.updateItemQuantity(
                            item.tempOrderDetailId, item.quantity - 1);
                      }),
                      Container(
                        width: isMobile ? 30 : 36,
                        height: isMobile ? 28 : 32,
                        alignment: Alignment.center,
                        child: Text(
                          item.quantity.toStringAsFixed(
                              item.quantity == item.quantity.roundToDouble()
                                  ? 0
                                  : 1),
                          style: ts.copyWith(
                              fontWeight: FontWeight.bold, fontSize: isMobile ? 12 : 13),
                        ),
                      ),
                      _qtyBtn(Icons.add, () {
                        provider.updateItemQuantity(
                            item.tempOrderDetailId, item.quantity + 1);
                      }),
                    ],
                  ),
                ),
              if (sent)
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: isMobile ? 8 : 10, vertical: isMobile ? 4 : 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'x${item.quantity.toStringAsFixed(item.quantity == item.quantity.roundToDouble() ? 0 : 1)}',
                    style: ts.copyWith(
                        fontSize: isMobile ? 12 : 13,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF16A34A)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // Mobile: show dialog to pick which plate to move item to
  void _showMoveToPlateDialog(
      OrderItem item, List<int> allGroups, AppProvider provider, TextStyle ts) {
    // Only show other plates (not the item's current plate)
    final otherGroups = allGroups.where((g) => g != item.groupNumber).toList();
    // Also offer creating a new plate
    final maxGroup = allGroups.isEmpty ? 1 : allGroups.reduce((a, b) => a > b ? a : b);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'گواستنەوەی "${item.itemName}" بۆ قاپێکی تر',
                style: ts.copyWith(fontSize: 14, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              ...otherGroups.map((g) {
                final color = _getGroupColor(g);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      provider.moveItemToGroup(item.tempOrderDetailId, g);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text('قاپ $g', style: ts.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
                  ),
                );
              }),
              // New plate option
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    final newGroup = maxGroup + 1;
                    provider.moveItemToGroup(item.tempOrderDetailId, newGroup);
                    setState(() => _currentGroupNumber = newGroup);
                  },
                  icon: const Icon(Icons.add_circle_rounded, color: Color(0xFFFFAA00)),
                  label: Text('قاپی نوێ (${maxGroup + 1})', style: ts.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    side: const BorderSide(color: Color(0xFF11998e), width: 2),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMoveItemDialog(
      OrderItem item, AppProvider provider, TextStyle ts) {
    final tables = provider.tables
        .where((t) => t.tableId != provider.selectedTableId)
        .toList();

    if (tables.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('هیچ مێزێکی تر بەردەست نییە', style: ts),
          backgroundColor: const Color(0xFFF59E0B),
        ),
      );
      return;
    }

    double qtyToMove = item.quantity;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEBF5FF),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Center(
                            child: Text('📦', style: TextStyle(fontSize: 20))),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('گواستنەوەی کاڵا بۆ مێز',
                                style: ts.copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold)),
                            Text(
                                '${item.itemName} (x${item.quantity.toStringAsFixed(0)})',
                                style: ts.copyWith(
                                    fontSize: 13,
                                    color: const Color(0xFF6B7280))),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Quantity selector
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Text('بڕی گواستنەوە:',
                            style: ts.copyWith(
                                fontSize: 13, fontWeight: FontWeight.w600)),
                        const Spacer(),
                        GestureDetector(
                          onTap: qtyToMove > 1
                              ? () => setState(() => qtyToMove--)
                              : null,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: qtyToMove > 1
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFFD1D5DB),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Center(
                                child: Text('−',
                                    style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white))),
                          ),
                        ),
                        Container(
                          width: 50,
                          alignment: Alignment.center,
                          child: Text(
                            qtyToMove.toStringAsFixed(0),
                            style: ts.copyWith(
                                fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ),
                        GestureDetector(
                          onTap: qtyToMove < item.quantity
                              ? () => setState(() => qtyToMove++)
                              : null,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: qtyToMove < item.quantity
                                  ? const Color(0xFF22C55E)
                                  : const Color(0xFFD1D5DB),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Center(
                                child: Text('+',
                                    style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white))),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('مێزی مەبەست هەڵبژێرە:',
                      style:
                          ts.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
                ],
              ),
              content: SizedBox(
                width: 480,
                height: 320,
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 6,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    childAspectRatio: 1.3,
                  ),
                  itemCount: tables.length,
                  itemBuilder: (_, i) {
                    final table = tables[i];
                    // Status colors matching main table screen
                    Color statusColor;
                    bool showDot = true;
                    switch (table.tableStatus) {
                      case 'Occupied':
                        statusColor = const Color(0xFFEF4444); // red
                        break;
                      case 'Reserved':
                        statusColor = const Color(0xFFF59E0B); // yellow/orange
                        break;
                      case 'InvoicePrinted':
                        statusColor = const Color(0xFF8B5CF6); // purple
                        break;
                      case 'InvoiceChanged':
                        statusColor = const Color(0xFFDC2626); // red
                        break;
                      default: // Available
                        statusColor = const Color(0xFF10B981); // green
                        showDot = false;
                        break;
                    }
                    final isAvailable = table.tableStatus == 'Available';
                    return GestureDetector(
                      onTap: () async {
                        Navigator.pop(ctx);
                        final success = await provider.moveItemToTable(
                            item.tempOrderDetailId,
                            table.tableId,
                            qtyToMove);
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text(
                                  success
                                      ? '${qtyToMove.toStringAsFixed(0)} ${item.itemName} گوازرایەوە بۆ ${table.tableName}'
                                      : '${provider.error ?? "unknown"}',
                                  style: ts,
                                  maxLines: 5),
                              backgroundColor: success
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFEF4444),
                              duration: const Duration(seconds: 10),
                            ),
                          );
                        }
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: isAvailable
                              ? const Color(0xFFECFDF5) // light green tint
                              : statusColor.withOpacity(0.12),
                          border: Border.all(
                              color: const Color(0xFFE5E7EB), width: 1.5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(table.tableName,
                                style: ts.copyWith(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1F2937)),
                                textAlign: TextAlign.center),
                            if (showDot)
                              Text('●',
                                  style: TextStyle(
                                      fontSize: 14,
                                      color: statusColor)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('پەشیمانبوونەوە',
                      style: ts.copyWith(color: const Color(0xFF6B7280))),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _qtyBtn(IconData icon, VoidCallback onPressed) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        child: Icon(icon, size: 16, color: const Color(0xFF1A202C)),
      ),
    );
  }


  void _showPaymentDialog(
      BuildContext context, AppProvider provider, TextStyle ts) {
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text('شێوازی پارەدان', style: ts.copyWith(fontSize: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${provider.currentOrder?.totalAmount.toStringAsFixed(0) ?? "0"} دینار',
                style: ts.copyWith(
                    fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _paymentBtn(
                        ctx, provider, 'CASH', 'نەقد', Icons.money,
                        const Color(0xFF10B981), ts),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _paymentBtn(
                        ctx, provider, 'CARD', 'کارت', Icons.credit_card,
                        const Color(0xFF667eea), ts),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paymentBtn(BuildContext ctx, AppProvider provider, String method,
      String label, IconData icon, Color color, TextStyle ts) {
    return ElevatedButton.icon(
      onPressed: () async {
        Navigator.of(ctx).pop(); // close dialog
        final result = await provider.processSale(paymentMethod: method);
        if (mounted) {
          if (result != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                    'فرۆشتن تەواو بوو! پسوڵە: ${result['invoiceNumber']}',
                    style: ts),
                backgroundColor: const Color(0xFF10B981),
              ),
            );
          }
          Navigator.of(context).pop(); // go back to tables
        }
      },
      icon: Icon(icon),
      label: Text(label, style: ts.copyWith(fontWeight: FontWeight.w600)),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        elevation: 0,
      ),
    );
  }
}
