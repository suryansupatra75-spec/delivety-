/// Vehicle tiers aligned with backend `VEHICLE_TIERS` in `backend/src/pricing.js`.
enum VehicleTier {
  bike(
    id: 'bike',
    displayName: '2-Wheeler',
    maxWeightKg: 20,
    freeWeightKg: 5,
    weightSurchargePerKg: 5.0,
    baseFare: 40.0,
    perKmRate: 12.0,
    helperFee: 0.0,
    fragileFee: 20.0,
    dimensions: '40cm x 40cm x 40cm',
    etaMinutes: 4,
    tagline: 'Documents, keys & small parcels',
  ),
  threeWheeler(
    id: 'three_wheeler',
    displayName: '3-Wheeler / Auto',
    maxWeightKg: 500,
    freeWeightKg: 100,
    weightSurchargePerKg: 2.0,
    baseFare: 120.0,
    perKmRate: 22.0,
    helperFee: 100.0,
    fragileFee: 50.0,
    dimensions: '5.5ft x 4.5ft x 5ft',
    etaMinutes: 6,
    tagline: 'Appliances, cartons & retail stock',
  ),
  miniTruck(
    id: 'mini_truck',
    displayName: 'Mini Truck 7ft',
    maxWeightKg: 750,
    freeWeightKg: 200,
    weightSurchargePerKg: 2.5,
    baseFare: 250.0,
    perKmRate: 32.0,
    helperFee: 150.0,
    fragileFee: 75.0,
    dimensions: '7ft x 4.8ft x 5ft',
    etaMinutes: 8,
    tagline: '1BHK shifting, furniture & crates',
  ),
  pickup8ft(
    id: 'pickup_8ft',
    displayName: 'Pickup 8ft',
    maxWeightKg: 1200,
    freeWeightKg: 350,
    weightSurchargePerKg: 3.0,
    baseFare: 400.0,
    perKmRate: 42.0,
    helperFee: 200.0,
    fragileFee: 100.0,
    dimensions: '8ft x 5ft x 5.5ft',
    etaMinutes: 11,
    tagline: '2BHK+ moves & heavy machinery',
  );

  const VehicleTier({
    required this.id,
    required this.displayName,
    required this.maxWeightKg,
    required this.freeWeightKg,
    required this.weightSurchargePerKg,
    required this.baseFare,
    required this.perKmRate,
    required this.helperFee,
    required this.fragileFee,
    required this.dimensions,
    required this.etaMinutes,
    required this.tagline,
  });

  final String id;
  final String displayName;
  final int maxWeightKg;
  final int freeWeightKg;
  final double weightSurchargePerKg;
  final double baseFare;
  final double perKmRate;
  final double helperFee;
  final double fragileFee;
  final String dimensions;
  final int etaMinutes;
  final String tagline;

  static VehicleTier fromId(String id) {
    return VehicleTier.values.firstWhere(
      (tier) => tier.id == id,
      orElse: () => VehicleTier.bike,
    );
  }
}

/// Payment options for the checkout selector.
enum PaymentMethod {
  upi('UPI', 'GPay / PhonePe / Paytm'),
  card('Card', 'Credit / Debit Card'),
  wallet('Wallet', 'DropJet Credits'),
  cash('Cash', 'Pay on Delivery');

  const PaymentMethod(this.label, this.subtitle);

  final String label;
  final String subtitle;
}

/// Order lifecycle states aligned with `ORDER_STATES` in `backend/src/stateMachine.js`.
enum OrderStatus {
  searchingDriver('SEARCHING_DRIVER', 'Searching Driver'),
  driverAssigned('DRIVER_ASSIGNED', 'Driver Assigned'),
  arrivedAtPickup('ARRIVED_AT_PICKUP', 'Arrived at Pickup'),
  pickupVerified('PICKUP_VERIFIED', 'Pickup Verified'),
  inTransit('IN_TRANSIT', 'In Transit'),
  delivered('DELIVERED', 'Delivered'),
  cancelled('CANCELLED', 'Cancelled');

  const OrderStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  bool get isPrePickup =>
      this == OrderStatus.searchingDriver ||
      this == OrderStatus.driverAssigned ||
      this == OrderStatus.arrivedAtPickup;

  bool get isTerminal =>
      this == OrderStatus.delivered || this == OrderStatus.cancelled;

  static OrderStatus fromApi(String value) {
    return OrderStatus.values.firstWhere(
      (s) => s.apiValue == value,
      orElse: () => OrderStatus.searchingDriver,
    );
  }
}

class LocationPoint {
  const LocationPoint({
    required this.name,
    required this.address,
    required this.lat,
    required this.lng,
    this.tag,
  });

  final String name;
  final String address;
  final double lat;
  final double lng;
  final String? tag;

  Map<String, dynamic> toJson() => {
        'name': name,
        'address': address,
        'lat': lat,
        'lng': lng,
      };

  factory LocationPoint.fromJson(Map<String, dynamic> json) {
    return LocationPoint(
      name: (json['name'] as String?) ?? 'Location',
      address: (json['address'] as String?) ??
          '${json['lat'] ?? 0}, ${json['lng'] ?? 0}',
      lat: ((json['lat'] as num?) ?? 0).toDouble(),
      lng: ((json['lng'] as num?) ?? 0).toDouble(),
    );
  }
}

class QuoteRequest {
  const QuoteRequest({
    required this.pickup,
    required this.dropoff,
    required this.weightKg,
    this.stops = const [],
    this.itemCategory = 'Parcel',
    this.needsHelper = false,
    this.isFragile = false,
    this.surgeMultiplier = 1.0,
    this.receiverName,
    this.receiverPhone,
  });

  final LocationPoint pickup;
  final LocationPoint dropoff;
  final List<LocationPoint> stops;
  final double weightKg;
  final String itemCategory;
  final bool needsHelper;
  final bool isFragile;
  final double surgeMultiplier;
  final String? receiverName;
  final String? receiverPhone;

  QuoteRequest copyWith({
    LocationPoint? pickup,
    LocationPoint? dropoff,
    List<LocationPoint>? stops,
    double? weightKg,
    String? itemCategory,
    bool? needsHelper,
    bool? isFragile,
    double? surgeMultiplier,
    String? receiverName,
    String? receiverPhone,
  }) {
    return QuoteRequest(
      pickup: pickup ?? this.pickup,
      dropoff: dropoff ?? this.dropoff,
      stops: stops ?? this.stops,
      weightKg: weightKg ?? this.weightKg,
      itemCategory: itemCategory ?? this.itemCategory,
      needsHelper: needsHelper ?? this.needsHelper,
      isFragile: isFragile ?? this.isFragile,
      surgeMultiplier: surgeMultiplier ?? this.surgeMultiplier,
      receiverName: receiverName ?? this.receiverName,
      receiverPhone: receiverPhone ?? this.receiverPhone,
    );
  }

  Map<String, dynamic> toJson() => {
        'pickup': pickup.toJson(),
        'dropoff': dropoff.toJson(),
        'weightKg': weightKg,
        'needsHelper': needsHelper,
        'isFragile': isFragile,
        'surgeMultiplier': surgeMultiplier,
      };
}

class QuoteBreakdown {
  const QuoteBreakdown({
    required this.baseFare,
    required this.perKmRate,
    required this.distanceFare,
    required this.weightSurcharge,
    required this.helperFee,
    required this.fragileHandlingFee,
    required this.subtotalBeforeSurge,
    required this.surgeAmount,
    required this.serviceFare,
    required this.platformFee,
    required this.gst,
    required this.total,
  });

  final double baseFare;
  final double perKmRate;
  final double distanceFare;
  final double weightSurcharge;
  final double helperFee;
  final double fragileHandlingFee;
  final double subtotalBeforeSurge;
  final double surgeAmount;
  final double serviceFare;
  final double platformFee;
  final double gst;
  final double total;

  factory QuoteBreakdown.fromJson(Map<String, dynamic> json) {
    return QuoteBreakdown(
      baseFare: ((json['baseFare'] as num?) ?? 0).toDouble(),
      perKmRate: ((json['perKmRate'] as num?) ?? 0).toDouble(),
      distanceFare: ((json['distanceFare'] as num?) ?? 0).toDouble(),
      weightSurcharge: ((json['weightSurcharge'] as num?) ?? 0).toDouble(),
      helperFee: ((json['helperFee'] as num?) ?? 0).toDouble(),
      fragileHandlingFee:
          ((json['fragileHandlingFee'] as num?) ?? 0).toDouble(),
      subtotalBeforeSurge:
          ((json['subtotalBeforeSurge'] as num?) ?? 0).toDouble(),
      surgeAmount: ((json['surgeAmount'] as num?) ?? 0).toDouble(),
      serviceFare: ((json['serviceFare'] as num?) ?? 0).toDouble(),
      platformFee: ((json['platformFee'] as num?) ?? 0).toDouble(),
      gst: ((json['gst'] as num?) ?? 0).toDouble(),
      total: ((json['total'] as num?) ?? 0).toDouble(),
    );
  }
}

class VehicleQuote {
  const VehicleQuote({
    required this.tier,
    required this.distanceKm,
    required this.weightKg,
    required this.surgeMultiplier,
    required this.breakdown,
    required this.total,
    this.currency = 'INR',
  });

  final VehicleTier tier;
  final double distanceKm;
  final double weightKg;
  final double surgeMultiplier;
  final QuoteBreakdown breakdown;
  final double total;
  final String currency;

  int get estimatedTripMinutes =>
      (distanceKm * 2.8 + 4).round().clamp(8, 95).toInt();

  factory VehicleQuote.fromJson(Map<String, dynamic> json) {
    final breakdownMap =
        (json['breakdown'] as Map<String, dynamic>?) ?? const {};
    return VehicleQuote(
      tier: VehicleTier.fromId((json['vehicleType'] as String?) ?? 'bike'),
      distanceKm: ((json['distanceKm'] as num?) ?? 0).toDouble(),
      weightKg: ((json['weightKg'] as num?) ?? 0).toDouble(),
      surgeMultiplier: ((json['surgeMultiplier'] as num?) ?? 1.0).toDouble(),
      breakdown: QuoteBreakdown.fromJson(breakdownMap),
      total: ((json['total'] as num?) ?? 0).toDouble(),
      currency: (json['currency'] as String?) ?? 'INR',
    );
  }
}

class QuoteResponse {
  const QuoteResponse({
    required this.distanceKm,
    required this.weightKg,
    required this.quotes,
    this.isOfflineFallback = false,
  });

  final double distanceKm;
  final double weightKg;
  final List<VehicleQuote> quotes;
  final bool isOfflineFallback;
}

class DriverInfo {
  const DriverInfo({
    required this.id,
    required this.name,
    required this.phone,
    required this.vehicleType,
    required this.vehicleNumber,
    required this.rating,
  });

  final String id;
  final String name;
  final String phone;
  final VehicleTier vehicleType;
  final String vehicleNumber;
  final double rating;

  factory DriverInfo.fromJson(Map<String, dynamic> json) {
    return DriverInfo(
      id: (json['id'] as String?) ?? 'drv-local',
      name: (json['name'] as String?) ?? 'DropJet Partner',
      phone: (json['phone'] as String?) ?? '+91-9800000001',
      vehicleType:
          VehicleTier.fromId((json['vehicleType'] as String?) ?? 'bike'),
      vehicleNumber: (json['vehicleNumber'] as String?) ?? 'KA-01-DJ-1001',
      rating: ((json['rating'] as num?) ?? 4.8).toDouble(),
    );
  }
}

class DeliveryOrder {
  const DeliveryOrder({
    required this.id,
    required this.status,
    required this.vehicleType,
    required this.pickup,
    required this.dropoff,
    required this.weightKg,
    required this.itemDescription,
    required this.pickupOtp,
    required this.deliveryOtp,
    required this.quote,
    required this.createdAt,
    required this.updatedAt,
    this.driver,
    this.isSimulated = false,
  });

  final String id;
  final OrderStatus status;
  final VehicleTier vehicleType;
  final LocationPoint pickup;
  final LocationPoint dropoff;
  final double weightKg;
  final String itemDescription;
  final String pickupOtp;
  final String deliveryOtp;
  final VehicleQuote quote;
  final DriverInfo? driver;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isSimulated;

  DeliveryOrder copyWith({
    OrderStatus? status,
    DriverInfo? driver,
    DateTime? updatedAt,
  }) {
    return DeliveryOrder(
      id: id,
      status: status ?? this.status,
      vehicleType: vehicleType,
      pickup: pickup,
      dropoff: dropoff,
      weightKg: weightKg,
      itemDescription: itemDescription,
      pickupOtp: pickupOtp,
      deliveryOtp: deliveryOtp,
      quote: quote,
      driver: driver ?? this.driver,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isSimulated: isSimulated,
    );
  }

  factory DeliveryOrder.fromJson(
    Map<String, dynamic> json, {
    bool isSimulated = false,
  }) {
    final driverMap = json['driver'] as Map<String, dynamic>?;
    return DeliveryOrder(
      id: (json['id'] as String?) ?? 'ord_unknown',
      status: OrderStatus.fromApi((json['status'] as String?) ?? ''),
      vehicleType:
          VehicleTier.fromId((json['vehicleType'] as String?) ?? 'bike'),
      pickup: LocationPoint.fromJson(
        (json['pickup'] as Map<String, dynamic>?) ?? const {},
      ),
      dropoff: LocationPoint.fromJson(
        (json['dropoff'] as Map<String, dynamic>?) ?? const {},
      ),
      weightKg: ((json['weightKg'] as num?) ?? 0).toDouble(),
      itemDescription: (json['itemDescription'] as String?) ?? 'Parcel',
      pickupOtp: (json['pickupOtp'] as String?) ?? '0000',
      deliveryOtp: (json['deliveryOtp'] as String?) ?? '0000',
      quote: VehicleQuote.fromJson(
        (json['quote'] as Map<String, dynamic>?) ?? const {},
      ),
      driver: driverMap != null ? DriverInfo.fromJson(driverMap) : null,
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
          DateTime.now(),
      isSimulated: isSimulated,
    );
  }
}

/// Saved and preset Bengaluru hubs for 1-tap booking.
class PresetLocations {
  PresetLocations._();

  static const LocationPoint currentGps = LocationPoint(
    name: 'Current GPS (MG Road)',
    address: 'Church Street & MG Road, Bengaluru',
    lat: 12.9756,
    lng: 77.6066,
    tag: 'GPS',
  );

  static const List<LocationPoint> saved = [
    LocationPoint(
      name: 'Home',
      address: '100 Feet Road, Indiranagar, Bengaluru',
      lat: 12.9784,
      lng: 77.6408,
      tag: 'Home',
    ),
    LocationPoint(
      name: 'Warehouse',
      address: '80 Feet Road, Koramangala 4th Block, Bengaluru',
      lat: 12.9352,
      lng: 77.6245,
      tag: 'Warehouse',
    ),
    LocationPoint(
      name: 'Office',
      address: 'ITPL Main Road, Whitefield, Bengaluru',
      lat: 12.9850,
      lng: 77.7366,
      tag: 'Office',
    ),
  ];

  static const List<LocationPoint> all = [
    LocationPoint(
      name: 'Indiranagar 100ft Rd',
      address: '100 Feet Road, Indiranagar, Bengaluru',
      lat: 12.9784,
      lng: 77.6408,
      tag: 'Home',
    ),
    LocationPoint(
      name: 'Koramangala 4th Block',
      address: '80 Feet Road, Koramangala, Bengaluru',
      lat: 12.9352,
      lng: 77.6245,
      tag: 'Warehouse',
    ),
    LocationPoint(
      name: 'MG Road Metro',
      address: 'Mahatma Gandhi Road, Bengaluru',
      lat: 12.9756,
      lng: 77.6066,
    ),
    LocationPoint(
      name: 'Whitefield ITPL',
      address: 'ITPL Main Road, Whitefield, Bengaluru',
      lat: 12.9850,
      lng: 77.7366,
      tag: 'Office',
    ),
    LocationPoint(
      name: 'HSR Layout Sector 2',
      address: '27th Main Road, HSR Layout, Bengaluru',
      lat: 12.9121,
      lng: 77.6446,
    ),
  ];
}

/// Fleet driver record aligned with `GET /api/drivers` in `backend/src/server.js`.
class FleetDriver {
  const FleetDriver({
    required this.id,
    required this.name,
    required this.phone,
    required this.vehicleType,
    required this.vehicleNumber,
    required this.rating,
    required this.online,
    required this.available,
    this.currentOrderId,
  });

  final String id;
  final String name;
  final String phone;
  final VehicleTier vehicleType;
  final String vehicleNumber;
  final double rating;
  final bool online;
  final bool available;
  final String? currentOrderId;

  String get statusLabel {
    if (!online) return 'Offline';
    if (!available) return 'Busy';
    return 'Available';
  }

  factory FleetDriver.fromJson(Map<String, dynamic> json) {
    return FleetDriver(
      id: (json['id'] as String?) ?? 'drv-unknown',
      name: (json['name'] as String?) ?? 'DropJet Partner',
      phone: (json['phone'] as String?) ?? '+91-9800000000',
      vehicleType:
          VehicleTier.fromId((json['vehicleType'] as String?) ?? 'bike'),
      vehicleNumber: (json['vehicleNumber'] as String?) ?? 'KA-01-DJ-0000',
      rating: ((json['rating'] as num?) ?? 4.8).toDouble(),
      online: (json['online'] as bool?) ?? true,
      available: (json['available'] as bool?) ?? true,
      currentOrderId: json['currentOrderId'] as String?,
    );
  }
}

/// Admin KPI metrics aligned with `GET /api/admin/metrics` in `backend/src/server.js`.
class AdminMetrics {
  const AdminMetrics({
    required this.totalOrders,
    required this.activeOrders,
    required this.completedOrders,
    required this.cancelledOrders,
    required this.revenue,
    this.currency = 'INR',
    this.isOfflineFallback = false,
  });

  final int totalOrders;
  final int activeOrders;
  final int completedOrders;
  final int cancelledOrders;
  final double revenue;
  final String currency;
  final bool isOfflineFallback;

  factory AdminMetrics.fromJson(
    Map<String, dynamic> json, {
    bool isOfflineFallback = false,
  }) {
    return AdminMetrics(
      totalOrders: ((json['totalOrders'] as num?) ?? 0).toInt(),
      activeOrders: ((json['activeOrders'] as num?) ?? 0).toInt(),
      completedOrders: ((json['completedOrders'] as num?) ?? 0).toInt(),
      cancelledOrders: ((json['cancelledOrders'] as num?) ?? 0).toInt(),
      revenue: ((json['revenue'] as num?) ?? 0).toDouble(),
      currency: (json['currency'] as String?) ?? 'INR',
      isOfflineFallback: isOfflineFallback,
    );
  }
}
