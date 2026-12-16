/**
 * DropJet Order State Machine
 * Enforces strict order lifecycle transitions and 4-digit OTP verification.
 */

import { randomInt } from 'node:crypto';

export const ORDER_STATES = Object.freeze({
  SEARCHING_DRIVER: 'SEARCHING_DRIVER',
  DRIVER_ASSIGNED: 'DRIVER_ASSIGNED',
  ARRIVED_AT_PICKUP: 'ARRIVED_AT_PICKUP',
  PICKUP_VERIFIED: 'PICKUP_VERIFIED',
  IN_TRANSIT: 'IN_TRANSIT',
  DELIVERED: 'DELIVERED',
  CANCELLED: 'CANCELLED',
});

export const PRE_PICKUP_STATES = Object.freeze([
  ORDER_STATES.SEARCHING_DRIVER,
  ORDER_STATES.DRIVER_ASSIGNED,
  ORDER_STATES.ARRIVED_AT_PICKUP,
]);

export const ALLOWED_TRANSITIONS = Object.freeze({
  [ORDER_STATES.SEARCHING_DRIVER]: [
    ORDER_STATES.DRIVER_ASSIGNED,
    ORDER_STATES.CANCELLED,
  ],
  [ORDER_STATES.DRIVER_ASSIGNED]: [
    ORDER_STATES.ARRIVED_AT_PICKUP,
    ORDER_STATES.CANCELLED,
  ],
  [ORDER_STATES.ARRIVED_AT_PICKUP]: [
    ORDER_STATES.PICKUP_VERIFIED,
    ORDER_STATES.CANCELLED,
  ],
  [ORDER_STATES.PICKUP_VERIFIED]: [ORDER_STATES.IN_TRANSIT],
  [ORDER_STATES.IN_TRANSIT]: [ORDER_STATES.DELIVERED],
  [ORDER_STATES.DELIVERED]: [],
  [ORDER_STATES.CANCELLED]: [],
});

export class OrderStateError extends Error {
  constructor(message, code = 'INVALID_TRANSITION', statusCode = 400) {
    super(message);
    this.name = 'OrderStateError';
    this.code = code;
    this.statusCode = statusCode;
  }
}

/**
 * Generate a 4-digit numeric OTP string (1000-9999).
 */
export function generateOtp() {
  return String(randomInt(1000, 10000));
}

/**
 * Check whether transitioning from currentState to nextState is permitted.
 */
export function canTransition(currentState, nextState) {
  const allowed = ALLOWED_TRANSITIONS[currentState];
  if (!allowed) {
    return false;
  }
  return allowed.includes(nextState);
}

/**
 * Verify a provided OTP against an expected OTP.
 */
export function verifyOtp(providedOtp, expectedOtp, label = 'OTP') {
  if (providedOtp === undefined || providedOtp === null || String(providedOtp).trim() === '') {
    throw new OrderStateError(`${label} is required`, 'OTP_REQUIRED', 400);
  }
  if (String(providedOtp).trim() !== String(expectedOtp)) {
    throw new OrderStateError(`Invalid ${label}`, 'INVALID_OTP', 403);
  }
  return true;
}

/**
 * Transition an order to nextState, enforcing lifecycle rules and OTP checks.
 * Mutates and returns the order object.
 */
export function transitionOrder(order, nextState, context = {}) {
  if (!order || !order.status) {
    throw new OrderStateError('Invalid order object', 'INVALID_ORDER', 400);
  }

  if (!Object.values(ORDER_STATES).includes(nextState)) {
    throw new OrderStateError(`Unknown order state: ${nextState}`, 'UNKNOWN_STATE', 400);
  }

  if (!canTransition(order.status, nextState)) {
    throw new OrderStateError(
      `Cannot transition order from ${order.status} to ${nextState}`,
      'INVALID_TRANSITION',
      400
    );
  }

  if (nextState === ORDER_STATES.PICKUP_VERIFIED) {
    verifyOtp(context.pickupOtp, order.pickupOtp, 'pickupOtp');
  }

  if (nextState === ORDER_STATES.DELIVERED) {
    verifyOtp(context.deliveryOtp, order.deliveryOtp, 'deliveryOtp');
  }

  const now = new Date().toISOString();
  order.status = nextState;
  order.updatedAt = now;

  if (!Array.isArray(order.history)) {
    order.history = [];
  }
  order.history.push({
    status: nextState,
    timestamp: now,
    ...(context.note ? { note: context.note } : {}),
  });

  return order;
}
