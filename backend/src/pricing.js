/**
 * DropJet Pricing Engine
 * Haversine distance, vehicle tier validation, and itemized dynamic fare calculation.
 */

const EARTH_RADIUS_KM = 6371;
const MIN_SURGE = 1.0;
const MAX_SURGE = 2.0;
const PLATFORM_FEE_RATE = 0.05;
const GST_RATE = 0.18;

export class PricingError extends Error {
  constructor(message, code = 'PRICING_VALIDATION_ERROR', statusCode = 400) {
    super(message);
    this.name = 'PricingError';
    this.code = code;
    this.statusCode = statusCode;
  }
}

export const VEHICLE_TIERS = Object.freeze({
  bike: {
    id: 'bike',
    name: '2-Wheeler',
    maxWeightKg: 20,
    freeWeightKg: 5,
    weightSurchargePerKg: 5,
    baseFare: 40,
    perKmRate: 12,
    helperFee: 0,
    fragileFee: 20,
    dimensions: '40cm x 40cm x 40cm',
  },
  three_wheeler: {
    id: 'three_wheeler',
    name: '3-Wheeler / Auto',
    maxWeightKg: 500,
    freeWeightKg: 100,
    weightSurchargePerKg: 2,
    baseFare: 120,
    perKmRate: 22,
    helperFee: 100,
    fragileFee: 50,
    dimensions: '5.5ft x 4.5ft x 5ft',
  },
  mini_truck: {
    id: 'mini_truck',
    name: 'Mini Truck 7ft',
    maxWeightKg: 750,
    freeWeightKg: 200,
    weightSurchargePerKg: 2.5,
    baseFare: 250,
    perKmRate: 32,
    helperFee: 150,
    fragileFee: 75,
    dimensions: '7ft x 4.8ft x 5ft',
  },
  pickup_8ft: {
    id: 'pickup_8ft',
    name: 'Pickup 8ft',
    maxWeightKg: 1200,
    freeWeightKg: 350,
    weightSurchargePerKg: 3,
    baseFare: 400,
    perKmRate: 42,
    helperFee: 200,
    fragileFee: 100,
    dimensions: '8ft x 5ft x 5.5ft',
  },
});

function round2(value) {
  return Math.round((value + Number.EPSILON) * 100) / 100;
}

function toRadians(degrees) {
  return (degrees * Math.PI) / 180;
}

/**
 * Validate a { lat, lng } coordinate object.
 */
export function validateCoords(coords, label = 'location') {
  if (!coords || typeof coords !== 'object') {
    throw new PricingError(`${label} must be an object with lat and lng`, 'INVALID_COORDS');
  }
  const { lat, lng } = coords;
  if (typeof lat !== 'number' || !Number.isFinite(lat) || lat < -90 || lat > 90) {
    throw new PricingError(
      `${label}.lat must be a finite number between -90 and 90`,
      'INVALID_COORDS'
    );
  }
  if (typeof lng !== 'number' || !Number.isFinite(lng) || lng < -180 || lng > 180) {
    throw new PricingError(
      `${label}.lng must be a finite number between -180 and 180`,
      'INVALID_COORDS'
    );
  }
}

/**
 * Validate item weight in kg.
 */
export function validateWeight(weightKg) {
  if (typeof weightKg !== 'number' || !Number.isFinite(weightKg) || weightKg < 0) {
    throw new PricingError('weightKg must be a non-negative finite number', 'INVALID_WEIGHT');
  }
}

/**
 * Calculate Haversine distance in kilometers between two { lat, lng } points.
 */
export function calculateHaversineKm(pickup, dropoff) {
  validateCoords(pickup, 'pickup');
  validateCoords(dropoff, 'dropoff');

  const dLat = toRadians(dropoff.lat - pickup.lat);
  const dLng = toRadians(dropoff.lng - pickup.lng);
  const lat1 = toRadians(pickup.lat);
  const lat2 = toRadians(dropoff.lat);

  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(lat1) * Math.cos(lat2) * Math.sin(dLng / 2) * Math.sin(dLng / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));

  return round2(EARTH_RADIUS_KM * c);
}

/**
 * Clamp surge multiplier to [1.0, 2.0].
 */
export function normalizeSurgeMultiplier(surgeMultiplier = 1.0) {
  if (typeof surgeMultiplier !== 'number' || !Number.isFinite(surgeMultiplier)) {
    throw new PricingError('surgeMultiplier must be a finite number', 'INVALID_SURGE');
  }
  return round2(Math.min(MAX_SURGE, Math.max(MIN_SURGE, surgeMultiplier)));
}

/**
 * Calculate an itemized quote for a specific vehicle tier.
 */
export function calculateQuote({
  pickup,
  dropoff,
  vehicleType,
  weightKg = 0,
  helpers = 0,
  needsHelper = false,
  isFragile = false,
  fragile = false,
  surgeMultiplier = 1.0,
}) {
  validateWeight(weightKg);

  const tier = VEHICLE_TIERS[vehicleType];
  if (!tier) {
    throw new PricingError(`Unsupported vehicleType: ${vehicleType}`, 'UNSUPPORTED_VEHICLE');
  }

  if (weightKg > tier.maxWeightKg) {
    throw new PricingError(
      `Weight ${weightKg}kg exceeds ${tier.name} limit of ${tier.maxWeightKg}kg`,
      'OVERWEIGHT'
    );
  }

  const distanceKm = calculateHaversineKm(pickup, dropoff);
  const appliedSurge = normalizeSurgeMultiplier(surgeMultiplier);

  const helperCount =
    typeof helpers === 'number' && Number.isFinite(helpers) && helpers > 0
      ? Math.floor(helpers)
      : needsHelper
        ? 1
        : 0;
  const fragileFlag = Boolean(isFragile || fragile);

  const baseFare = tier.baseFare;
  const distanceFare = round2(tier.perKmRate * distanceKm);
  const extraWeightKg = Math.max(0, weightKg - tier.freeWeightKg);
  const weightSurcharge = round2(extraWeightKg * tier.weightSurchargePerKg);
  const helperFee = round2(helperCount * tier.helperFee);
  const fragileHandlingFee = fragileFlag ? tier.fragileFee : 0;

  const subtotalBeforeSurge = round2(
    baseFare + distanceFare + weightSurcharge + helperFee + fragileHandlingFee
  );
  const serviceFare = round2(subtotalBeforeSurge * appliedSurge);
  const surgeAmount = round2(serviceFare - subtotalBeforeSurge);
  const platformFee = round2(serviceFare * PLATFORM_FEE_RATE);
  const gst = round2((serviceFare + platformFee) * GST_RATE);
  const total = round2(serviceFare + platformFee + gst);

  return {
    vehicleType: tier.id,
    vehicleName: tier.name,
    maxWeightKg: tier.maxWeightKg,
    currency: 'INR',
    distanceKm,
    weightKg,
    surgeMultiplier: appliedSurge,
    breakdown: {
      baseFare,
      perKmRate: tier.perKmRate,
      distanceFare,
      weightSurcharge,
      helperFee,
      fragileHandlingFee,
      subtotalBeforeSurge,
      surgeAmount,
      serviceFare,
      platformFee,
      gst,
      total,
    },
    total,
  };
}

/**
 * Calculate quotes for all eligible vehicles given weightKg.
 */
export function calculateAllQuotes({
  pickup,
  dropoff,
  weightKg = 0,
  helpers = 0,
  needsHelper = false,
  isFragile = false,
  fragile = false,
  surgeMultiplier = 1.0,
}) {
  validateCoords(pickup, 'pickup');
  validateCoords(dropoff, 'dropoff');
  validateWeight(weightKg);
  normalizeSurgeMultiplier(surgeMultiplier);

  const eligibleTiers = Object.values(VEHICLE_TIERS).filter(
    (tier) => weightKg <= tier.maxWeightKg
  );

  if (eligibleTiers.length === 0) {
    throw new PricingError(
      `Weight ${weightKg}kg exceeds maximum capacity of all available vehicles`,
      'OVERWEIGHT'
    );
  }

  return eligibleTiers.map((tier) =>
    calculateQuote({
      pickup,
      dropoff,
      vehicleType: tier.id,
      weightKg,
      helpers,
      needsHelper,
      isFragile,
      fragile,
      surgeMultiplier,
    })
  );
}
