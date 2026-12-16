/**
 * DropJet Dispatch Engine
 * Driver registry, expanding-radius nearest-available matching (3km -> 7km -> 15km),
 * and atomic driver locking/releasing.
 */

import { calculateHaversineKm, validateCoords, VEHICLE_TIERS } from './pricing.js';

export const SEARCH_RADII_KM = Object.freeze([3, 7, 15]);

export const DEFAULT_SEED_DRIVERS = Object.freeze([
  {
    id: 'drv-bike-1',
    name: 'Aarav Sharma',
    phone: '+91-9800000001',
    vehicleType: 'bike',
    vehicleNumber: 'KA-01-DJ-1001',
    rating: 4.9,
    online: true,
    available: true,
    location: { lat: 12.9750, lng: 77.5960 },
    currentOrderId: null,
  },
  {
    id: 'drv-bike-2',
    name: 'Vikram Nair',
    phone: '+91-9800000002',
    vehicleType: 'bike',
    vehicleNumber: 'KA-01-DJ-1002',
    rating: 4.7,
    online: true,
    available: true,
    location: { lat: 13.0100, lng: 77.6200 },
    currentOrderId: null,
  },
  {
    id: 'drv-bike-3',
    name: 'Rohan Das',
    phone: '+91-9800000003',
    vehicleType: 'bike',
    vehicleNumber: 'KA-01-DJ-1003',
    rating: 4.8,
    online: false,
    available: true,
    location: { lat: 12.9720, lng: 77.5950 },
    currentOrderId: null,
  },
  {
    id: 'drv-3w-1',
    name: 'Suresh Gowda',
    phone: '+91-9800000004',
    vehicleType: 'three_wheeler',
    vehicleNumber: 'KA-02-DJ-2001',
    rating: 4.8,
    online: true,
    available: true,
    location: { lat: 12.9780, lng: 77.5900 },
    currentOrderId: null,
  },
  {
    id: 'drv-3w-2',
    name: 'Manjunath K',
    phone: '+91-9800000005',
    vehicleType: 'three_wheeler',
    vehicleNumber: 'KA-02-DJ-2002',
    rating: 4.6,
    online: true,
    available: true,
    location: { lat: 12.9350, lng: 77.6240 },
    currentOrderId: null,
  },
  {
    id: 'drv-mini-1',
    name: 'Karthik Reddy',
    phone: '+91-9800000006',
    vehicleType: 'mini_truck',
    vehicleNumber: 'KA-03-DJ-3001',
    rating: 4.9,
    online: true,
    available: true,
    location: { lat: 12.9680, lng: 77.6010 },
    currentOrderId: null,
  },
  {
    id: 'drv-mini-2',
    name: 'Prakash Verma',
    phone: '+91-9800000007',
    vehicleType: 'mini_truck',
    vehicleNumber: 'KA-03-DJ-3002',
    rating: 4.7,
    online: true,
    available: true,
    location: { lat: 13.0550, lng: 77.5946 },
    currentOrderId: null,
  },
  {
    id: 'drv-pickup-1',
    name: 'Imran Khan',
    phone: '+91-9800000008',
    vehicleType: 'pickup_8ft',
    vehicleNumber: 'KA-04-DJ-4001',
    rating: 4.85,
    online: true,
    available: true,
    location: { lat: 12.9700, lng: 77.5880 },
    currentOrderId: null,
  },
  {
    id: 'drv-pickup-2',
    name: 'Deepak Patel',
    phone: '+91-9800000009',
    vehicleType: 'pickup_8ft',
    vehicleNumber: 'KA-04-DJ-4002',
    rating: 4.65,
    online: true,
    available: true,
    location: { lat: 12.9050, lng: 77.5946 },
    currentOrderId: null,
  },
]);

/**
 * Create an isolated driver registry & dispatch engine.
 */
export function createDriverRegistry(initialDrivers = DEFAULT_SEED_DRIVERS) {
  const drivers = new Map();

  for (const driver of initialDrivers) {
    drivers.set(driver.id, {
      ...driver,
      location: { ...driver.location },
    });
  }

  function listDrivers(filters = {}) {
    const result = [];
    for (const driver of drivers.values()) {
      if (filters.vehicleType && driver.vehicleType !== filters.vehicleType) {
        continue;
      }
      if (filters.online !== undefined && driver.online !== filters.online) {
        continue;
      }
      if (filters.available !== undefined && driver.available !== filters.available) {
        continue;
      }
      result.push({ ...driver, location: { ...driver.location } });
    }
    return result;
  }

  function getDriver(driverId) {
    const driver = drivers.get(driverId);
    return driver ? { ...driver, location: { ...driver.location } } : null;
  }

  function registerDriver(driver) {
    validateCoords(driver.location, 'driver.location');
    if (!VEHICLE_TIERS[driver.vehicleType]) {
      throw new Error(`Unsupported vehicleType: ${driver.vehicleType}`);
    }
    const record = {
      online: true,
      available: true,
      rating: 5.0,
      currentOrderId: null,
      ...driver,
      location: { ...driver.location },
    };
    drivers.set(record.id, record);
    return { ...record, location: { ...record.location } };
  }

  /**
   * Atomically find and lock the nearest available online driver within expanding radii.
   */
  function assignNearestDriver({ pickup, vehicleType, orderId = null }) {
    validateCoords(pickup, 'pickup');
    if (!VEHICLE_TIERS[vehicleType]) {
      throw new Error(`Unsupported vehicleType: ${vehicleType}`);
    }

    for (const radiusKm of SEARCH_RADII_KM) {
      const candidates = [];

      for (const driver of drivers.values()) {
        if (!driver.online || !driver.available || driver.vehicleType !== vehicleType) {
          continue;
        }
        const distanceKm = calculateHaversineKm(pickup, driver.location);
        if (distanceKm <= radiusKm) {
          candidates.push({ driver, distanceKm });
        }
      }

      if (candidates.length > 0) {
        candidates.sort((a, b) => a.distanceKm - b.distanceKm);
        const chosen = candidates[0];
        // Atomic lock
        chosen.driver.available = false;
        chosen.driver.currentOrderId = orderId;

        return {
          driver: { ...chosen.driver, location: { ...chosen.driver.location } },
          distanceKm: chosen.distanceKm,
          searchRadiusKm: radiusKm,
        };
      }
    }

    return null;
  }

  /**
   * Release a driver lock on order completion or cancellation.
   */
  function releaseDriver(driverId) {
    if (!driverId) {
      return null;
    }
    const driver = drivers.get(driverId);
    if (!driver) {
      return null;
    }
    driver.available = true;
    driver.currentOrderId = null;
    return { ...driver, location: { ...driver.location } };
  }

  return {
    listDrivers,
    getDriver,
    registerDriver,
    assignNearestDriver,
    releaseDriver,
  };
}
