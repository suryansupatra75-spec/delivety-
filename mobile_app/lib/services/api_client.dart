import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import '../models/delivery_models.dart';

/// REST client for DropJet backend with automatic local simulation fallback
/// so the app works seamlessly even when no backend server is reachable.
class DropJetApiClient {
  DropJetApiClient({
    this.baseUrl = 'http://10.0.2.2:4000',
    this.offlineOnly = false,
    this.timeout = const Duration(seconds: 2),
  });

  final String baseUrl;
  final bool offlineOnly;
  final Duration timeout;

  final Map<String, DeliveryOrder> _offlineOrders = {};
  int _orderSequence = 100;

  static const double _earthRadiusKm = 6371.0;
  static const double _platformFeeRate = 0.05;
  static const double _gstRate = 0.18;

  /// Fetch itemized quotes for all eligible vehicles (`POST /api/quotes`).
  Future<QuoteResponse> getQuotes(QuoteRequest request) async {
    if (!offlineOnly) {
      try {
        final data = await _postJson('/api/quotes', request.toJson());
        final rawQuotes = (data['quotes'] as List<dynamic>?) ?? const [];
        final quotes = rawQuotes
            .whereType<Map<String, dynamic>>()
            .map(VehicleQuote.fromJson)
            .toList();
        if (quotes.isNotEmpty) {
          return QuoteResponse(
            distanceKm: ((data['distanceKm'] as num?) ?? 0).toDouble(),
            weightKg: ((data['weightKg'] as num?) ?? request.weightKg)
                .toDouble(),
            quotes: quotes,
          );
        }
      } catch (_) {
        // Fall back to local pricing simulation when backend is unreachable.
      }
    }

    return calculateLocalQuotes(request);
  }

  /// Create a delivery order (`POST /api/orders`).
  Future<DeliveryOrder> createOrder({
    required QuoteRequest request,
    required VehicleQuote selectedQuote,
    String customerName = 'DropJet Customer',
  }) async {
    final payload = {
      'pickup': request.pickup.toJson(),
      'dropoff': request.dropoff.toJson(),
      'vehicleType': selectedQuote.tier.id,
      'weightKg': request.weightKg,
      'needsHelper': request.needsHelper,
      'isFragile': request.isFragile,
      'surgeMultiplier': request.surgeMultiplier,
      'itemDescription': '${request.itemCategory} (${request.weightKg.toStringAsFixed(0)} kg)',
      'customerName': customerName,
    };

    if (!offlineOnly) {
      try {
        final data = await _postJson('/api/orders', payload);
        return DeliveryOrder.fromJson(data);
      } catch (_) {
        // Fall back to local order simulation.
      }
    }

    _orderSequence += 1;
    final now = DateTime.now();
    final rng = math.Random(_orderSequence * 31 + now.millisecond);
    final pickupOtp = (1000 + rng.nextInt(9000)).toString();
    final deliveryOtp = (1000 + rng.nextInt(9000)).toString();
    final orderId = 'ord_demo_$_orderSequence';

    final order = DeliveryOrder(
      id: orderId,
      status: OrderStatus.driverAssigned,
      vehicleType: selectedQuote.tier,
      pickup: request.pickup,
      dropoff: request.dropoff,
      weightKg: request.weightKg,
      itemDescription:
          '${request.itemCategory} (${request.weightKg.toStringAsFixed(0)} kg)',
      pickupOtp: pickupOtp,
      deliveryOtp: deliveryOtp,
      quote: selectedQuote,
      driver: _mockDriverForTier(selectedQuote.tier),
      createdAt: now,
      updatedAt: now,
      isSimulated: true,
    );
    _offlineOrders[orderId] = order;
    return order;
  }

  /// Fetch latest order status (`GET /api/orders/:id`).
  Future<DeliveryOrder> getOrder(String orderId) async {
    final local = _offlineOrders[orderId];
    if (local != null && local.isSimulated) {
      return local;
    }

    if (!offlineOnly) {
      try {
        final data = await _getJson('/api/orders/${Uri.encodeComponent(orderId)}');
        return DeliveryOrder.fromJson(data);
      } catch (_) {
        if (local != null) return local;
      }
    }

    if (local != null) return local;
    throw StateError('Order not found: $orderId');
  }

  /// Cancel an order (`POST /api/orders/:id/cancel`).
  Future<DeliveryOrder> cancelOrder(
    String orderId, {
    String reason = 'Cancelled by customer',
  }) async {
    final local = _offlineOrders[orderId];
    if (local != null && local.isSimulated) {
      if (!local.status.isPrePickup) {
        throw StateError('Cannot cancel order after pickup');
      }
      final updated = local.copyWith(
        status: OrderStatus.cancelled,
        updatedAt: DateTime.now(),
      );
      _offlineOrders[orderId] = updated;
      return updated;
    }

    if (!offlineOnly) {
      final data = await _postJson(
        '/api/orders/${Uri.encodeComponent(orderId)}/cancel',
        {'reason': reason},
      );
      return DeliveryOrder.fromJson(data);
    }

    throw StateError('Order not found: $orderId');
  }

  /// Advance a simulated order to the next lifecycle state for offline demos.
  DeliveryOrder advanceSimulatedOrder(String orderId) {
    final current = _offlineOrders[orderId];
    if (current == null) {
      throw StateError('Simulated order not found: $orderId');
    }

    final nextStatus = switch (current.status) {
      OrderStatus.searchingDriver => OrderStatus.driverAssigned,
      OrderStatus.driverAssigned => OrderStatus.arrivedAtPickup,
      OrderStatus.arrivedAtPickup => OrderStatus.pickupVerified,
      OrderStatus.pickupVerified => OrderStatus.inTransit,
      OrderStatus.inTransit => OrderStatus.delivered,
      OrderStatus.delivered => OrderStatus.delivered,
      OrderStatus.cancelled => OrderStatus.cancelled,
    };

    final updated = current.copyWith(
      status: nextStatus,
      updatedAt: DateTime.now(),
    );
    _offlineOrders[orderId] = updated;
    return updated;
  }

  /// Latest non-terminal order in local cache for seamless Driver tab testing.
  DeliveryOrder? get latestActiveOrder {
    for (final order in _offlineOrders.values.toList().reversed) {
      if (!order.status.isTerminal) return order;
    }
    return null;
  }

  /// Create a demo job for Driver Mode when no order is active yet.
  Future<DeliveryOrder> createDemoDriverJob() async {
    final request = QuoteRequest(
      pickup: PresetLocations.all[0],
      dropoff: PresetLocations.all[1],
      weightKg: 8,
      itemCategory: 'Electronics',
    );
    final quotes = await getQuotes(request);
    return createOrder(
      request: request,
      selectedQuote: quotes.quotes.first,
      customerName: 'Riya Kapoor',
    );
  }

  /// Driver arrived at pickup (`POST /api/orders/:id/driver-arrived`).
  Future<DeliveryOrder> driverArrived(String orderId) async {
    return _transitionDriverOrder(
      orderId: orderId,
      action: 'driver-arrived',
      expectedFrom: OrderStatus.driverAssigned,
      nextStatus: OrderStatus.arrivedAtPickup,
    );
  }

  /// Verify pickup OTP (`POST /api/orders/:id/verify-pickup`).
  Future<DeliveryOrder> verifyPickup(String orderId, String otp) async {
    return _transitionDriverOrder(
      orderId: orderId,
      action: 'verify-pickup',
      expectedFrom: OrderStatus.arrivedAtPickup,
      nextStatus: OrderStatus.pickupVerified,
      body: {'pickupOtp': otp.trim()},
      otpToCheck: otp.trim(),
      isPickupOtp: true,
    );
  }

  /// Start transit (`POST /api/orders/:id/start-transit`).
  Future<DeliveryOrder> startTransit(String orderId) async {
    return _transitionDriverOrder(
      orderId: orderId,
      action: 'start-transit',
      expectedFrom: OrderStatus.pickupVerified,
      nextStatus: OrderStatus.inTransit,
    );
  }

  /// Complete delivery with OTP (`POST /api/orders/:id/complete-delivery`).
  Future<DeliveryOrder> completeDelivery(String orderId, String otp) async {
    return _transitionDriverOrder(
      orderId: orderId,
      action: 'complete-delivery',
      expectedFrom: OrderStatus.inTransit,
      nextStatus: OrderStatus.delivered,
      body: {'deliveryOtp': otp.trim()},
      otpToCheck: otp.trim(),
      isPickupOtp: false,
    );
  }

  Future<DeliveryOrder> _transitionDriverOrder({
    required String orderId,
    required String action,
    required OrderStatus expectedFrom,
    required OrderStatus nextStatus,
    Map<String, dynamic> body = const {},
    String? otpToCheck,
    bool isPickupOtp = true,
  }) async {
    final local = _offlineOrders[orderId];
    if (local != null && local.isSimulated) {
      if (local.status != expectedFrom) {
        throw StateError(
          'Cannot transition from ${local.status.apiValue} to ${nextStatus.apiValue}',
        );
      }
      if (otpToCheck != null) {
        final expectedOtp = isPickupOtp ? local.pickupOtp : local.deliveryOtp;
        if (otpToCheck != expectedOtp) {
          throw StateError('Invalid OTP. Expected $expectedOtp');
        }
      }
      final updated = local.copyWith(
        status: nextStatus,
        updatedAt: DateTime.now(),
      );
      _offlineOrders[orderId] = updated;
      return updated;
    }

    if (!offlineOnly) {
      final data = await _postJson(
        '/api/orders/${Uri.encodeComponent(orderId)}/$action',
        body,
      );
      return DeliveryOrder.fromJson(data);
    }

    throw StateError('Order not found: $orderId');
  }

  /// Fetch fleet drivers (`GET /api/drivers`).
  Future<List<FleetDriver>> getDrivers() async {
    if (!offlineOnly) {
      try {
        final data = await _getJson('/api/drivers');
        final raw = (data['drivers'] as List<dynamic>?) ?? const [];
        return raw
            .whereType<Map<String, dynamic>>()
            .map(FleetDriver.fromJson)
            .toList();
      } catch (_) {
        // Fall back to offline fleet roster.
      }
    }

    final active = latestActiveOrder;
    return [
      FleetDriver(
        id: 'drv-bike-1',
        name: 'Aarav Sharma',
        phone: '+91-9800000001',
        vehicleType: VehicleTier.bike,
        vehicleNumber: 'KA-01-DJ-1001',
        rating: 4.9,
        online: true,
        available: active == null || active.vehicleType != VehicleTier.bike,
        currentOrderId:
            active?.vehicleType == VehicleTier.bike ? active?.id : null,
      ),
      const FleetDriver(
        id: 'drv-bike-3',
        name: 'Rohan Das',
        phone: '+91-9800000003',
        vehicleType: VehicleTier.bike,
        vehicleNumber: 'KA-01-DJ-1003',
        rating: 4.8,
        online: false,
        available: true,
      ),
      const FleetDriver(
        id: 'drv-3w-1',
        name: 'Suresh Gowda',
        phone: '+91-9800000004',
        vehicleType: VehicleTier.threeWheeler,
        vehicleNumber: 'KA-02-DJ-2001',
        rating: 4.8,
        online: true,
        available: true,
      ),
      const FleetDriver(
        id: 'drv-mini-1',
        name: 'Karthik Reddy',
        phone: '+91-9800000006',
        vehicleType: VehicleTier.miniTruck,
        vehicleNumber: 'KA-03-DJ-3001',
        rating: 4.9,
        online: true,
        available: true,
      ),
      const FleetDriver(
        id: 'drv-pickup-1',
        name: 'Imran Khan',
        phone: '+91-9800000008',
        vehicleType: VehicleTier.pickup8ft,
        vehicleNumber: 'KA-04-DJ-4001',
        rating: 4.8,
        online: true,
        available: true,
      ),
    ];
  }

  /// Fetch admin metrics (`GET /api/admin/metrics`).
  Future<AdminMetrics> getAdminMetrics() async {
    if (!offlineOnly) {
      try {
        final data = await _getJson('/api/admin/metrics');
        return AdminMetrics.fromJson(data);
      } catch (_) {
        // Fall back to offline metrics.
      }
    }

    var total = 0;
    var active = 0;
    var completed = 0;
    var cancelled = 0;
    var revenue = 0.0;

    for (final order in _offlineOrders.values) {
      total += 1;
      if (order.status == OrderStatus.delivered) {
        completed += 1;
        revenue += order.quote.total;
      } else if (order.status == OrderStatus.cancelled) {
        cancelled += 1;
      } else {
        active += 1;
      }
    }

    // Seed baseline demo metrics if no offline orders exist yet
    if (total == 0) {
      return const AdminMetrics(
        totalOrders: 14,
        activeOrders: 2,
        completedOrders: 11,
        cancelledOrders: 1,
        revenue: 4820.50,
        isOfflineFallback: true,
      );
    }

    return AdminMetrics(
      totalOrders: total,
      activeOrders: active,
      completedOrders: completed,
      cancelledOrders: cancelled,
      revenue: _round2(revenue),
      isOfflineFallback: true,
    );
  }

  /// Local Haversine + itemized pricing matching `backend/src/pricing.js`.
  static QuoteResponse calculateLocalQuotes(QuoteRequest request) {
    final distanceKm = calculateHaversineKm(request.pickup, request.dropoff);
    final appliedSurge = _round2(
      request.surgeMultiplier.clamp(1.0, 2.0).toDouble(),
    );

    final eligibleTiers = VehicleTier.values
        .where((tier) => request.weightKg <= tier.maxWeightKg)
        .toList();

    final quotes = eligibleTiers.map((tier) {
      final baseFare = tier.baseFare;
      final distanceFare = _round2(tier.perKmRate * distanceKm);
      final extraWeightKg = math.max(0.0, request.weightKg - tier.freeWeightKg);
      final weightSurcharge = _round2(extraWeightKg * tier.weightSurchargePerKg);
      final helperFee = request.needsHelper ? tier.helperFee : 0.0;
      final fragileHandlingFee = request.isFragile ? tier.fragileFee : 0.0;

      final subtotalBeforeSurge = _round2(
        baseFare +
            distanceFare +
            weightSurcharge +
            helperFee +
            fragileHandlingFee,
      );
      final serviceFare = _round2(subtotalBeforeSurge * appliedSurge);
      final surgeAmount = _round2(serviceFare - subtotalBeforeSurge);
      final platformFee = _round2(serviceFare * _platformFeeRate);
      final gst = _round2((serviceFare + platformFee) * _gstRate);
      final total = _round2(serviceFare + platformFee + gst);

      return VehicleQuote(
        tier: tier,
        distanceKm: distanceKm,
        weightKg: request.weightKg,
        surgeMultiplier: appliedSurge,
        total: total,
        breakdown: QuoteBreakdown(
          baseFare: baseFare,
          perKmRate: tier.perKmRate,
          distanceFare: distanceFare,
          weightSurcharge: weightSurcharge,
          helperFee: helperFee,
          fragileHandlingFee: fragileHandlingFee,
          subtotalBeforeSurge: subtotalBeforeSurge,
          surgeAmount: surgeAmount,
          serviceFare: serviceFare,
          platformFee: platformFee,
          gst: gst,
          total: total,
        ),
      );
    }).toList();

    return QuoteResponse(
      distanceKm: distanceKm,
      weightKg: request.weightKg,
      quotes: quotes,
      isOfflineFallback: true,
    );
  }

  static double calculateHaversineKm(LocationPoint a, LocationPoint b) {
    final dLat = _toRadians(b.lat - a.lat);
    final dLng = _toRadians(b.lng - a.lng);
    final lat1 = _toRadians(a.lat);
    final lat2 = _toRadians(b.lat);

    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
    return _round2(_earthRadiusKm * c);
  }

  static double _toRadians(double deg) => deg * math.pi / 180.0;

  static double _round2(double value) => (value * 100).roundToDouble() / 100.0;

  DriverInfo _mockDriverForTier(VehicleTier tier) {
    return switch (tier) {
      VehicleTier.bike => const DriverInfo(
          id: 'drv-bike-1',
          name: 'Aarav Sharma',
          phone: '+91-9800000001',
          vehicleType: VehicleTier.bike,
          vehicleNumber: 'KA-01-DJ-1001',
          rating: 4.9,
        ),
      VehicleTier.threeWheeler => const DriverInfo(
          id: 'drv-3w-1',
          name: 'Suresh Gowda',
          phone: '+91-9800000004',
          vehicleType: VehicleTier.threeWheeler,
          vehicleNumber: 'KA-02-DJ-2001',
          rating: 4.8,
        ),
      VehicleTier.miniTruck => const DriverInfo(
          id: 'drv-mini-1',
          name: 'Karthik Reddy',
          phone: '+91-9800000006',
          vehicleType: VehicleTier.miniTruck,
          vehicleNumber: 'KA-03-DJ-3001',
          rating: 4.9,
        ),
      VehicleTier.pickup8ft => const DriverInfo(
          id: 'drv-pickup-1',
          name: 'Imran Khan',
          phone: '+91-9800000008',
          vehicleType: VehicleTier.pickup8ft,
          vehicleNumber: 'KA-04-DJ-4001',
          rating: 4.8,
        ),
    };
  }

  Future<Map<String, dynamic>> _getJson(String path) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final uri = Uri.parse('$baseUrl$path');
      final req = await client.getUrl(uri).timeout(timeout);
      final res = await req.close().timeout(timeout);
      final body = await utf8.decodeStream(res).timeout(timeout);
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      if (res.statusCode >= 400) {
        throw HttpException(
          (decoded['error'] as String?) ?? 'HTTP ${res.statusCode}',
          uri: uri,
        );
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> payload,
  ) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final uri = Uri.parse('$baseUrl$path');
      final req = await client.postUrl(uri).timeout(timeout);
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(payload));
      final res = await req.close().timeout(timeout);
      final body = await utf8.decodeStream(res).timeout(timeout);
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      if (res.statusCode >= 400) {
        throw HttpException(
          (decoded['error'] as String?) ?? 'HTTP ${res.statusCode}',
          uri: uri,
        );
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }
}
