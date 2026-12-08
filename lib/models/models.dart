// ─── User ───
class User {
  final int userId;
  final String username;
  final String fullName;
  final int roleId;
  final String roleName;
  final int? defaultLocationId;

  User({
    required this.userId,
    required this.username,
    required this.fullName,
    required this.roleId,
    required this.roleName,
    this.defaultLocationId,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
        userId: json['userID'] ?? json['userId'] ?? 0,
        username: json['username'] ?? '',
        fullName: json['fullName'] ?? '',
        roleId: json['roleID'] ?? json['roleId'] ?? 0,
        roleName: json['roleName'] ?? '',
        defaultLocationId: json['defaultLocationID'] ?? json['defaultLocationId'],
      );
}

// ─── Table ───
class RestaurantTable {
  final int tableId;
  final String tableName;
  final String tableStatus;
  final int seat;
  final int locationId;
  final String locationName;
  final bool hasActiveOrder;

  RestaurantTable({
    required this.tableId,
    required this.tableName,
    required this.tableStatus,
    required this.seat,
    required this.locationId,
    required this.locationName,
    required this.hasActiveOrder,
  });

  factory RestaurantTable.fromJson(Map<String, dynamic> json) =>
      RestaurantTable(
        tableId: json['tableId'] ?? 0,
        tableName: json['tableName'] ?? '',
        tableStatus: json['tableStatus'] ?? 'Available',
        seat: json['seat'] ?? 4,
        locationId: json['locationId'] ?? 0,
        locationName: json['locationName'] ?? '',
        hasActiveOrder: json['hasActiveOrder'] == true || json['hasActiveOrder'] == 1,
      );
}

// ─── Table Location ───
class TableLocation {
  final int locationId;
  final String floor;
  final String locationName;
  final String? description;

  TableLocation({
    required this.locationId,
    required this.floor,
    required this.locationName,
    this.description,
  });

  factory TableLocation.fromJson(Map<String, dynamic> json) => TableLocation(
        locationId: json['locationId'] ?? 0,
        floor: json['floor'] ?? '',
        locationName: json['locationName'] ?? '',
        description: json['description'],
      );
}

// ─── Category ───
class Category {
  final int id;
  final String name;
  final String printLocation;
  final bool isActive;
  final String? buttonColor;

  Category({
    required this.id,
    required this.name,
    required this.printLocation,
    required this.isActive,
    this.buttonColor,
  });

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] ?? 0,
        name: json['name'] ?? '',
        printLocation: (json['printLocation'] ?? '').toString(),
        isActive: json['isActive'] == true || json['isActive'] == 1,
        buttonColor: json['buttonColor'] as String?,
      );
}

// ─── MenuItem ───
class MenuItem {
  final int id;
  final String name;
  final double price;
  final int categoryId;
  final String categoryName;
  final int sortOrder;
  final bool isAvailable;
  final bool isOffer;
  final String? imageChecksum;
  final String? buttonColor;

  MenuItem({
    required this.id,
    required this.name,
    required this.price,
    required this.categoryId,
    required this.categoryName,
    required this.sortOrder,
    required this.isAvailable,
    required this.isOffer,
    this.imageChecksum,
    this.buttonColor,
  });

  bool get hasImage => imageChecksum != null && imageChecksum!.isNotEmpty;

  factory MenuItem.fromJson(Map<String, dynamic> json) => MenuItem(
        id: json['id'] ?? 0,
        name: json['name'] ?? '',
        price: (json['price'] ?? 0).toDouble(),
        categoryId: json['categoryId'] ?? 0,
        categoryName: json['categoryName'] ?? '',
        sortOrder: json['sortOrder'] ?? 0,
        isAvailable: json['isAvailable'] == true || json['isAvailable'] == 1,
        isOffer: json['isOffer'] == true || json['isOffer'] == 1,
        imageChecksum: json['imageChecksum'],
        buttonColor: json['buttonColor'] as String?,
      );
}

// ─── Side ───
class Side {
  final int sideId;
  final String sideName;
  final double additionalPrice;
  final int categoryId;

  Side({
    required this.sideId,
    required this.sideName,
    required this.additionalPrice,
    required this.categoryId,
  });

  factory Side.fromJson(Map<String, dynamic> json) => Side(
        sideId: json['sideID'] ?? 0,
        sideName: json['sideName'] ?? '',
        additionalPrice: (json['additionalPrice'] ?? 0).toDouble(),
        categoryId: json['categoryID'] ?? 0,
      );
}

// ─── Note ───
class Note {
  final int noteId;
  final int categoryId;
  final String noteText;
  final double optionalPrice;

  Note({
    required this.noteId,
    required this.categoryId,
    required this.noteText,
    required this.optionalPrice,
  });

  factory Note.fromJson(Map<String, dynamic> json) => Note(
        noteId: json['noteID'] ?? 0,
        categoryId: json['categoryID'] ?? 0,
        noteText: json['noteText'] ?? '',
        optionalPrice: (json['optionalPrice'] ?? 0).toDouble(),
      );
}

// ─── Order ───
class TemporaryOrder {
  final int tempOrderId;
  final int tableId;
  final String tableName;
  final DateTime createdAt;
  final int createdBy;
  final List<OrderItem> items;

  TemporaryOrder({
    required this.tempOrderId,
    required this.tableId,
    required this.tableName,
    required this.createdAt,
    required this.createdBy,
    required this.items,
  });

  factory TemporaryOrder.fromJson(Map<String, dynamic> json) => TemporaryOrder(
        tempOrderId: json['tempOrderID'] ?? 0,
        tableId: json['tableID'] ?? json['tableId'] ?? 0,
        tableName: json['tableName'] ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] ?? '') ?? DateTime.now(),
        createdBy: json['createdBy'] ?? 0,
        items: (json['items'] as List?)
                ?.map((e) => OrderItem.fromJson(e))
                .toList() ??
            [],
      );

  double get totalAmount {
    double total = 0;
    for (var item in items) {
      total += item.price * item.quantity;
      for (var side in item.sides) {
        total += side.price * side.quantity;
      }
    }
    return total;
  }
}

class OrderItem {
  final int tempOrderDetailId;
  final int tempOrderId;
  final int itemId;
  final String itemName;
  final double price;
  double quantity;
  final String itemStatus;
  final int groupNumber;
  final String? notes;
  final bool isOffer;
  final DateTime? sentTime;
  final List<OrderSide> sides;

  OrderItem({
    required this.tempOrderDetailId,
    required this.tempOrderId,
    required this.itemId,
    required this.itemName,
    required this.price,
    required this.quantity,
    required this.itemStatus,
    required this.groupNumber,
    this.notes,
    this.isOffer = false,
    this.sentTime,
    required this.sides,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
        tempOrderDetailId: json['tempOrderDetailID'] ?? 0,
        tempOrderId: json['tempOrderID'] ?? 0,
        itemId: json['itemID'] ?? json['itemId'] ?? 0,
        itemName: json['itemName'] ?? '',
        price: (json['price'] ?? 0).toDouble(),
        quantity: (json['quantity'] ?? 1).toDouble(),
        itemStatus: (json['itemStatus'] ?? 'Pending').toString(),
        groupNumber: (json['groupNumber'] as int? ?? 1).clamp(1, 9999),
        notes: json['notes'],
        isOffer: json['isOffer'] == true || json['isOffer'] == 1,
        sentTime: json['sentTime'] != null
            ? DateTime.tryParse(json['sentTime'].toString())
            : null,
        sides: (json['sides'] as List?)
                ?.map((e) => OrderSide.fromJson(e))
                .toList() ??
            [],
      );

  double get lineTotal {
    double sidesTotal = sides.fold(0.0, (sum, s) => sum + s.price * s.quantity);
    return (price + sidesTotal) * quantity;
  }
}

class OrderSide {
  final int sideId;
  final String sideName;
  final int quantity;
  final double price;

  OrderSide({
    required this.sideId,
    required this.sideName,
    required this.quantity,
    required this.price,
  });

  factory OrderSide.fromJson(Map<String, dynamic> json) => OrderSide(
        sideId: json['sideID'] ?? json['sideId'] ?? 0,
        sideName: json['sideName'] ?? '',
        quantity: json['quantity'] ?? 1,
        price: (json['price'] ?? 0).toDouble(),
      );
}
