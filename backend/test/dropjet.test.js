import { describe, it, before, after } from 'node:test';
import assert from 'node:assert/strict';
import {
  PricingError,
  VEHICLE_TIERS,
  calculateHaversineKm,
  normalizeSurgeMultiplier,
  calculateQuote,
  calculateAllQuotes,
} from '../src/pricing.js';
import {
  ORDER_STATES,
  OrderStateError,
  generateOtp,
  canTransition,
  transitionOrder,
} from '../src/stateMachine.js';
import { createDriverRegistry } from '../src/dispatch.js';
import { createApp } from '../src/server.js';

const PICKUP_BLR = { lat: 12.9716, lng: 77.5946 };
const DROPOFF_BLR = { lat: 12.9352, lng: 77.6245 };

function round2(n) {
  return Math.round((n + Number.EPSILON) * 100) / 100;
}

describe('Pricing Engine', () => {
  it('calculates haversine distance accurately', () => {
    assert.equal(calculateHaversineKm(PICKUP_BLR, PICKUP_BLR), 0);

    // 1 degree of latitude is ~111.19 km
    const oneDegLat = calculateHaversineKm({ lat: 0, lng: 0 }, { lat: 1, lng: 0 });
    assert.ok(oneDegLat >= 111.1 && oneDegLat <= 111.3, `Expected ~111.19km, got ${oneDegLat}`);

    // Bangalore MG Road -> Koramangala (~5.18 km)
    const blrDist = calculateHaversineKm(PICKUP_BLR, DROPOFF_BLR);
    assert.ok(blrDist >= 5.0 && blrDist <= 5.4, `Expected ~5.18km, got ${blrDist}`);
  });

  it('produces valid quotes for all 4 vehicle tiers', () => {
    const tierIds = Object.keys(VEHICLE_TIERS);
    assert.deepEqual(tierIds, ['bike', 'three_wheeler', 'mini_truck', 'pickup_8ft']);

    for (const vehicleType of tierIds) {
      const quote = calculateQuote({
        pickup: PICKUP_BLR,
        dropoff: DROPOFF_BLR,
        vehicleType,
        weightKg: 10,
      });
      assert.equal(quote.vehicleType, vehicleType);
      assert.equal(quote.currency, 'INR');
      assert.ok(quote.total > 0);
      assert.equal(quote.total, quote.breakdown.total);
    }

    // All-quotes filters out bike when weightKg > 20
    const heavyQuotes = calculateAllQuotes({
      pickup: PICKUP_BLR,
      dropoff: DROPOFF_BLR,
      weightKg: 25,
    });
    assert.deepEqual(
      heavyQuotes.map((q) => q.vehicleType),
      ['three_wheeler', 'mini_truck', 'pickup_8ft']
    );
  });

  it('rejects overweight and negative weight inputs', () => {
    assert.throws(
      () =>
        calculateQuote({
          pickup: PICKUP_BLR,
          dropoff: DROPOFF_BLR,
          vehicleType: 'bike',
          weightKg: 21,
        }),
      (err) => err instanceof PricingError && err.code === 'OVERWEIGHT' && err.statusCode === 400
    );

    assert.throws(
      () =>
        calculateAllQuotes({
          pickup: PICKUP_BLR,
          dropoff: DROPOFF_BLR,
          weightKg: 1201,
        }),
      (err) => err instanceof PricingError && err.code === 'OVERWEIGHT'
    );

    assert.throws(
      () =>
        calculateQuote({
          pickup: PICKUP_BLR,
          dropoff: DROPOFF_BLR,
          vehicleType: 'bike',
          weightKg: -5,
        }),
      (err) => err instanceof PricingError && err.code === 'INVALID_WEIGHT'
    );
  });

  it('rejects invalid coordinates and unsupported vehicles', () => {
    assert.throws(
      () => calculateHaversineKm({ lat: 95, lng: 77.5 }, DROPOFF_BLR),
      (err) => err instanceof PricingError && err.code === 'INVALID_COORDS'
    );
    assert.throws(
      () => calculateHaversineKm(PICKUP_BLR, { lat: 12.9, lng: -181 }),
      (err) => err instanceof PricingError && err.code === 'INVALID_COORDS'
    );
    assert.throws(
      () => calculateHaversineKm(null, DROPOFF_BLR),
      (err) => err instanceof PricingError && err.code === 'INVALID_COORDS'
    );
    assert.throws(
      () =>
        calculateQuote({
          pickup: PICKUP_BLR,
          dropoff: DROPOFF_BLR,
          vehicleType: 'helicopter',
          weightKg: 5,
        }),
      (err) => err instanceof PricingError && err.code === 'UNSUPPORTED_VEHICLE'
    );
  });

  it('clamps surge multiplier between 1.0 and 2.0', () => {
    assert.equal(normalizeSurgeMultiplier(0.5), 1.0);
    assert.equal(normalizeSurgeMultiplier(1.0), 1.0);
    assert.equal(normalizeSurgeMultiplier(1.45), 1.45);
    assert.equal(normalizeSurgeMultiplier(2.0), 2.0);
    assert.equal(normalizeSurgeMultiplier(3.5), 2.0);
  });

  it('computes itemized breakdown math accurately', () => {
    const quote = calculateQuote({
      pickup: PICKUP_BLR,
      dropoff: DROPOFF_BLR,
      vehicleType: 'mini_truck',
      weightKg: 250, // 50kg over 200kg freeWeight * 2.5 = 125
      helpers: 2, // 2 * 150 = 300
      isFragile: true, // 75
      surgeMultiplier: 1.5,
    });

    const b = quote.breakdown;
    const expectedDistanceFare = round2(32 * quote.distanceKm);
    const expectedWeightSurcharge = 125;
    const expectedHelperFee = 300;
    const expectedFragileFee = 75;
    const expectedSubtotal = round2(
      250 + expectedDistanceFare + expectedWeightSurcharge + expectedHelperFee + expectedFragileFee
    );
    const expectedServiceFare = round2(expectedSubtotal * 1.5);
    const expectedSurgeAmount = round2(expectedServiceFare - expectedSubtotal);
    const expectedPlatformFee = round2(expectedServiceFare * 0.05);
    const expectedGst = round2((expectedServiceFare + expectedPlatformFee) * 0.18);
    const expectedTotal = round2(expectedServiceFare + expectedPlatformFee + expectedGst);

    assert.equal(b.baseFare, 250);
    assert.equal(b.distanceFare, expectedDistanceFare);
    assert.equal(b.weightSurcharge, expectedWeightSurcharge);
    assert.equal(b.helperFee, expectedHelperFee);
    assert.equal(b.fragileHandlingFee, expectedFragileFee);
    assert.equal(b.subtotalBeforeSurge, expectedSubtotal);
    assert.equal(b.serviceFare, expectedServiceFare);
    assert.equal(b.surgeAmount, expectedSurgeAmount);
    assert.equal(b.platformFee, expectedPlatformFee);
    assert.equal(b.gst, expectedGst);
    assert.equal(b.total, expectedTotal);
    assert.equal(quote.total, expectedTotal);
  });
});

describe('Order State Machine', () => {
  function makeOrder(status = ORDER_STATES.SEARCHING_DRIVER) {
    return {
      id: 'ord_test',
      status,
      pickupOtp: '1234',
      deliveryOtp: '5678',
      history: [{ status, timestamp: new Date().toISOString() }],
    };
  }

  it('generates valid 4-digit numeric OTPs', () => {
    for (let i = 0; i < 20; i++) {
      const otp = generateOtp();
      assert.match(otp, /^[1-9]\d{3}$/);
    }
  });

  it('allows valid lifecycle transitions and OTP acceptance', () => {
    const order = makeOrder();
    transitionOrder(order, ORDER_STATES.DRIVER_ASSIGNED);
    assert.equal(order.status, ORDER_STATES.DRIVER_ASSIGNED);

    transitionOrder(order, ORDER_STATES.ARRIVED_AT_PICKUP);
    assert.equal(order.status, ORDER_STATES.ARRIVED_AT_PICKUP);

    transitionOrder(order, ORDER_STATES.PICKUP_VERIFIED, { pickupOtp: '1234' });
    assert.equal(order.status, ORDER_STATES.PICKUP_VERIFIED);

    transitionOrder(order, ORDER_STATES.IN_TRANSIT);
    assert.equal(order.status, ORDER_STATES.IN_TRANSIT);

    transitionOrder(order, ORDER_STATES.DELIVERED, { deliveryOtp: '5678' });
    assert.equal(order.status, ORDER_STATES.DELIVERED);
    assert.equal(order.history.length, 6);
  });

  it('rejects illegal transitions such as SEARCHING_DRIVER -> DELIVERED', () => {
    assert.equal(canTransition(ORDER_STATES.SEARCHING_DRIVER, ORDER_STATES.DELIVERED), false);
    const order = makeOrder(ORDER_STATES.SEARCHING_DRIVER);

    assert.throws(
      () => transitionOrder(order, ORDER_STATES.DELIVERED, { deliveryOtp: '5678' }),
      (err) => err instanceof OrderStateError && err.code === 'INVALID_TRANSITION' && err.statusCode === 400
    );

    const inTransit = makeOrder(ORDER_STATES.IN_TRANSIT);
    assert.throws(
      () => transitionOrder(inTransit, ORDER_STATES.CANCELLED),
      (err) => err instanceof OrderStateError && err.code === 'INVALID_TRANSITION'
    );
  });

  it('rejects missing or wrong OTPs with 400 and 403', () => {
    const atPickup = makeOrder(ORDER_STATES.ARRIVED_AT_PICKUP);
    assert.throws(
      () => transitionOrder(atPickup, ORDER_STATES.PICKUP_VERIFIED, {}),
      (err) => err instanceof OrderStateError && err.code === 'OTP_REQUIRED' && err.statusCode === 400
    );
    assert.throws(
      () => transitionOrder(atPickup, ORDER_STATES.PICKUP_VERIFIED, { pickupOtp: '9999' }),
      (err) => err instanceof OrderStateError && err.code === 'INVALID_OTP' && err.statusCode === 403
    );
    assert.equal(atPickup.status, ORDER_STATES.ARRIVED_AT_PICKUP);

    const inTransit = makeOrder(ORDER_STATES.IN_TRANSIT);
    assert.throws(
      () => transitionOrder(inTransit, ORDER_STATES.DELIVERED, { deliveryOtp: '0000' }),
      (err) => err instanceof OrderStateError && err.code === 'INVALID_OTP' && err.statusCode === 403
    );
  });
});

describe('Dispatch Engine', () => {
  const customDrivers = [
    {
      id: 'd-offline',
      name: 'Offline Bike',
      vehicleType: 'bike',
      online: false,
      available: true,
      location: { lat: 12.9717, lng: 77.5947 }, // closest, but offline
    },
    {
      id: 'd-busy',
      name: 'Busy Bike',
      vehicleType: 'bike',
      online: true,
      available: false,
      location: { lat: 12.9718, lng: 77.5948 }, // busy
    },
    {
      id: 'd-far',
      name: 'Far Bike',
      vehicleType: 'bike',
      online: true,
      available: true,
      location: { lat: 13.0200, lng: 77.6200 }, // ~6 km
    },
    {
      id: 'd-near',
      name: 'Near Bike',
      vehicleType: 'bike',
      online: true,
      available: true,
      location: { lat: 12.9750, lng: 77.5960 }, // ~0.4 km
    },
    {
      id: 'd-3w',
      name: 'Near 3W',
      vehicleType: 'three_wheeler',
      online: true,
      available: true,
      location: { lat: 12.9716, lng: 77.5946 }, // 0 km, wrong vehicle for bike
    },
  ];

  it('selects nearest online available driver of matching vehicleType and locks atomically', () => {
    const registry = createDriverRegistry(customDrivers);

    const match1 = registry.assignNearestDriver({
      pickup: PICKUP_BLR,
      vehicleType: 'bike',
      orderId: 'ord-1',
    });
    assert.ok(match1);
    assert.equal(match1.driver.id, 'd-near');
    assert.equal(match1.searchRadiusKm, 3);
    assert.equal(registry.getDriver('d-near').available, false);
    assert.equal(registry.getDriver('d-near').currentOrderId, 'ord-1');

    // Next assignment skips locked d-near and picks d-far in 7km radius
    const match2 = registry.assignNearestDriver({
      pickup: PICKUP_BLR,
      vehicleType: 'bike',
      orderId: 'ord-2',
    });
    assert.ok(match2);
    assert.equal(match2.driver.id, 'd-far');
    assert.equal(match2.searchRadiusKm, 7);

    // No more bikes available
    const match3 = registry.assignNearestDriver({
      pickup: PICKUP_BLR,
      vehicleType: 'bike',
      orderId: 'ord-3',
    });
    assert.equal(match3, null);

    // Release d-near and verify it becomes assignable again
    registry.releaseDriver('d-near');
    assert.equal(registry.getDriver('d-near').available, true);
    assert.equal(registry.getDriver('d-near').currentOrderId, null);
  });

  it('returns null when no driver exists within 15km', () => {
    const registry = createDriverRegistry([
      {
        id: 'd-too-far',
        name: 'Far Truck',
        vehicleType: 'mini_truck',
        online: true,
        available: true,
        location: { lat: 13.5, lng: 77.5 }, // > 50 km
      },
    ]);

    const match = registry.assignNearestDriver({
      pickup: PICKUP_BLR,
      vehicleType: 'mini_truck',
      orderId: 'ord-far',
    });
    assert.equal(match, null);
  });
});

describe('HTTP API End-to-End Integration', () => {
  let server;
  let baseUrl;

  before(async () => {
    server = createApp();
    await new Promise((resolve) => {
      server.listen(0, '127.0.0.1', resolve);
    });
    const addr = server.address();
    baseUrl = `http://127.0.0.1:${addr.port}`;
  });

  after(async () => {
    await new Promise((resolve, reject) => {
      server.close((err) => (err ? reject(err) : resolve()));
    });
  });

  async function request(method, path, body) {
    const res = await fetch(`${baseUrl}${path}`, {
      method,
      headers: body !== undefined ? { 'Content-Type': 'application/json' } : undefined,
      body: body !== undefined ? JSON.stringify(body) : undefined,
    });
    const data = await res.json();
    return { status: res.status, data };
  }

  it('GET /health returns 200 ok', async () => {
    const res = await request('GET', '/health');
    assert.equal(res.status, 200);
    assert.equal(res.data.status, 'ok');
    assert.equal(res.data.service, 'dropjet-backend');
  });

  it('completes full happy path and updates admin metrics and driver availability', async () => {
    // 1. Quotes
    const quotesRes = await request('POST', '/api/quotes', {
      pickup: PICKUP_BLR,
      dropoff: DROPOFF_BLR,
      weightKg: 10,
      isFragile: true,
    });
    assert.equal(quotesRes.status, 200);
    assert.equal(quotesRes.data.quotes.length, 4);

    // 2. Create order
    const createRes = await request('POST', '/api/orders', {
      pickup: PICKUP_BLR,
      dropoff: DROPOFF_BLR,
      vehicleType: 'bike',
      weightKg: 10,
      isFragile: true,
      customerName: 'Ananya',
    });
    assert.equal(createRes.status, 201);
    const order = createRes.data;
    assert.equal(order.status, ORDER_STATES.DRIVER_ASSIGNED);
    assert.ok(order.driverId);
    assert.match(order.pickupOtp, /^[1-9]\d{3}$/);
    assert.match(order.deliveryOtp, /^[1-9]\d{3}$/);

    // Verify GET /api/orders/:id
    const getRes = await request('GET', `/api/orders/${order.id}`);
    assert.equal(getRes.status, 200);
    assert.equal(getRes.data.id, order.id);

    // 3. Driver arrived
    const arrivedRes = await request('POST', `/api/orders/${order.id}/driver-arrived`, {});
    assert.equal(arrivedRes.status, 200);
    assert.equal(arrivedRes.data.status, ORDER_STATES.ARRIVED_AT_PICKUP);

    // 4. Verify pickup with valid OTP
    const verifyRes = await request('POST', `/api/orders/${order.id}/verify-pickup`, {
      pickupOtp: order.pickupOtp,
    });
    assert.equal(verifyRes.status, 200);
    assert.equal(verifyRes.data.status, ORDER_STATES.PICKUP_VERIFIED);

    // 5. Start transit
    const transitRes = await request('POST', `/api/orders/${order.id}/start-transit`, {});
    assert.equal(transitRes.status, 200);
    assert.equal(transitRes.data.status, ORDER_STATES.IN_TRANSIT);

    // 6. Complete delivery with valid OTP
    const deliverRes = await request('POST', `/api/orders/${order.id}/complete-delivery`, {
      deliveryOtp: order.deliveryOtp,
    });
    assert.equal(deliverRes.status, 200);
    assert.equal(deliverRes.data.status, ORDER_STATES.DELIVERED);

    // Driver should be released
    const driversRes = await request('GET', '/api/drivers?vehicleType=bike');
    assert.equal(driversRes.status, 200);
    const assignedDriver = driversRes.data.drivers.find((d) => d.id === order.driverId);
    assert.equal(assignedDriver.available, true);

    // 7. Admin metrics
    const metricsRes = await request('GET', '/api/admin/metrics');
    assert.equal(metricsRes.status, 200);
    assert.equal(metricsRes.data.totalOrders, 1);
    assert.equal(metricsRes.data.completedOrders, 1);
    assert.equal(metricsRes.data.activeOrders, 0);
    assert.equal(metricsRes.data.revenue, order.quote.total);
  });

  it('handles cancellation and error status codes (400, 403, 404)', async () => {
    // 400 on invalid coordinates
    const badQuote = await request('POST', '/api/quotes', {
      pickup: { lat: 200, lng: 77 },
      dropoff: DROPOFF_BLR,
      weightKg: 5,
    });
    assert.equal(badQuote.status, 400);

    // 404 on missing order & unknown route
    const missingOrder = await request('GET', '/api/orders/ord_missing');
    assert.equal(missingOrder.status, 404);
    const unknownRoute = await request('GET', '/api/does-not-exist');
    assert.equal(unknownRoute.status, 404);

    // Create order for OTP/transition/cancel tests
    const createRes = await request('POST', '/api/orders', {
      pickup: PICKUP_BLR,
      dropoff: DROPOFF_BLR,
      vehicleType: 'three_wheeler',
      weightKg: 50,
    });
    assert.equal(createRes.status, 201);
    const order = createRes.data;

    // 400 on illegal transition (start-transit before arrived/verified)
    const illegalTransit = await request('POST', `/api/orders/${order.id}/start-transit`, {});
    assert.equal(illegalTransit.status, 400);

    // Move to ARRIVED_AT_PICKUP and test wrong OTP -> 403
    await request('POST', `/api/orders/${order.id}/driver-arrived`, {});
    const wrongOtp = await request('POST', `/api/orders/${order.id}/verify-pickup`, {
      pickupOtp: order.pickupOtp === '1111' ? '2222' : '1111',
    });
    assert.equal(wrongOtp.status, 403);

    // Cancel order and verify driver is released
    const cancelRes = await request('POST', `/api/orders/${order.id}/cancel`, {
      reason: 'Customer rescheduled',
    });
    assert.equal(cancelRes.status, 200);
    assert.equal(cancelRes.data.status, ORDER_STATES.CANCELLED);

    const driversRes = await request('GET', '/api/drivers?vehicleType=three_wheeler');
    const releasedDriver = driversRes.data.drivers.find((d) => d.id === order.driverId);
    assert.equal(releasedDriver.available, true);
  });
});
