/**
 * DropJet REST API Server
 * Zero-dependency Node.js HTTP server with clean route handling and CORS support.
 */

import http from 'node:http';
import { randomUUID } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import {
  calculateAllQuotes,
  calculateQuote,
  PricingError,
} from './pricing.js';
import {
  ORDER_STATES,
  OrderStateError,
  generateOtp,
  transitionOrder,
} from './stateMachine.js';
import { createDriverRegistry } from './dispatch.js';

function sendJson(res, statusCode, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(body),
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  });
  res.end(body);
}

function readJsonBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let totalBytes = 0;
    const MAX_BODY_BYTES = 1024 * 1024; // 1 MB

    req.on('data', (chunk) => {
      totalBytes += chunk.length;
      if (totalBytes > MAX_BODY_BYTES) {
        reject(new PricingError('Request body too large', 'PAYLOAD_TOO_LARGE', 413));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });

    req.on('end', () => {
      if (chunks.length === 0) {
        resolve({});
        return;
      }
      const raw = Buffer.concat(chunks).toString('utf8').trim();
      if (!raw) {
        resolve({});
        return;
      }
      try {
        resolve(JSON.parse(raw));
      } catch {
        reject(new PricingError('Invalid JSON request body', 'INVALID_JSON', 400));
      }
    });

    req.on('error', (err) => reject(err));
  });
}

function round2(value) {
  return Math.round((value + Number.EPSILON) * 100) / 100;
}

/**
 * Create an isolated DropJet HTTP server instance.
 */
export function createApp({ initialDrivers } = {}) {
  const orders = new Map();
  const registry = createDriverRegistry(initialDrivers);

  function getOrderOrThrow(orderId) {
    const order = orders.get(orderId);
    if (!order) {
      throw new OrderStateError(`Order not found: ${orderId}`, 'ORDER_NOT_FOUND', 404);
    }
    return order;
  }

  const server = http.createServer(async (req, res) => {
    if (req.method === 'OPTIONS') {
      res.writeHead(204, {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type, Authorization',
      });
      res.end();
      return;
    }

    const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
    const pathname = url.pathname;
    const method = req.method || 'GET';

    try {
      // GET /health
      if (method === 'GET' && pathname === '/health') {
        sendJson(res, 200, {
          status: 'ok',
          service: 'dropjet-backend',
          timestamp: new Date().toISOString(),
        });
        return;
      }

      // POST /api/quotes
      if (method === 'POST' && pathname === '/api/quotes') {
        const body = await readJsonBody(req);
        const quotes = calculateAllQuotes({
          pickup: body.pickup,
          dropoff: body.dropoff,
          weightKg: body.weightKg ?? 0,
          helpers: body.helpers ?? 0,
          needsHelper: body.needsHelper ?? false,
          isFragile: body.isFragile ?? false,
          fragile: body.fragile ?? false,
          surgeMultiplier: body.surgeMultiplier ?? 1.0,
        });
        sendJson(res, 200, {
          distanceKm: quotes[0].distanceKm,
          weightKg: quotes[0].weightKg,
          quotes,
        });
        return;
      }

      // POST /api/orders
      if (method === 'POST' && pathname === '/api/orders') {
        const body = await readJsonBody(req);
        const quote = calculateQuote({
          pickup: body.pickup,
          dropoff: body.dropoff,
          vehicleType: body.vehicleType,
          weightKg: body.weightKg ?? 0,
          helpers: body.helpers ?? 0,
          needsHelper: body.needsHelper ?? false,
          isFragile: body.isFragile ?? false,
          fragile: body.fragile ?? false,
          surgeMultiplier: body.surgeMultiplier ?? 1.0,
        });

        const now = new Date().toISOString();
        const id = `ord_${randomUUID().slice(0, 8)}`;
        const order = {
          id,
          status: ORDER_STATES.SEARCHING_DRIVER,
          vehicleType: quote.vehicleType,
          pickup: { ...body.pickup },
          dropoff: { ...body.dropoff },
          weightKg: quote.weightKg,
          itemDescription: body.itemDescription || 'Standard parcel',
          customerName: body.customerName || 'DropJet Customer',
          customerPhone: body.customerPhone || null,
          pickupOtp: generateOtp(),
          deliveryOtp: generateOtp(),
          quote,
          driverId: null,
          driver: null,
          dispatchMeta: null,
          createdAt: now,
          updatedAt: now,
          history: [
            {
              status: ORDER_STATES.SEARCHING_DRIVER,
              timestamp: now,
            },
          ],
        };

        const match = registry.assignNearestDriver({
          pickup: order.pickup,
          vehicleType: order.vehicleType,
          orderId: order.id,
        });

        if (match) {
          transitionOrder(order, ORDER_STATES.DRIVER_ASSIGNED, {
            note: `Assigned driver ${match.driver.id}`,
          });
          order.driverId = match.driver.id;
          order.driver = match.driver;
          order.dispatchMeta = {
            distanceToPickupKm: match.distanceKm,
            searchRadiusKm: match.searchRadiusKm,
          };
        }

        orders.set(order.id, order);
        sendJson(res, 201, order);
        return;
      }

      // GET /api/drivers
      if (method === 'GET' && pathname === '/api/drivers') {
        const filters = {};
        const vehicleType = url.searchParams.get('vehicleType');
        const available = url.searchParams.get('available');
        const online = url.searchParams.get('online');

        if (vehicleType) filters.vehicleType = vehicleType;
        if (available === 'true') filters.available = true;
        if (available === 'false') filters.available = false;
        if (online === 'true') filters.online = true;
        if (online === 'false') filters.online = false;

        const drivers = registry.listDrivers(filters);
        sendJson(res, 200, { count: drivers.length, drivers });
        return;
      }

      // GET /api/admin/metrics
      if (method === 'GET' && pathname === '/api/admin/metrics') {
        let totalOrders = 0;
        let activeOrders = 0;
        let completedOrders = 0;
        let cancelledOrders = 0;
        let revenue = 0;

        for (const order of orders.values()) {
          totalOrders += 1;
          if (order.status === ORDER_STATES.DELIVERED) {
            completedOrders += 1;
            revenue += order.quote?.total || 0;
          } else if (order.status === ORDER_STATES.CANCELLED) {
            cancelledOrders += 1;
          } else {
            activeOrders += 1;
          }
        }

        sendJson(res, 200, {
          totalOrders,
          activeOrders,
          completedOrders,
          cancelledOrders,
          revenue: round2(revenue),
          currency: 'INR',
        });
        return;
      }

      // Order-specific routes: /api/orders/:id[/action]
      const orderMatch = pathname.match(/^\/api\/orders\/([^/]+)(?:\/([^/]+))?$/);
      if (orderMatch) {
        const orderId = decodeURIComponent(orderMatch[1]);
        const action = orderMatch[2] || null;

        if (method === 'GET' && !action) {
          const order = getOrderOrThrow(orderId);
          sendJson(res, 200, order);
          return;
        }

        if (method === 'POST' && action === 'driver-arrived') {
          const order = getOrderOrThrow(orderId);
          transitionOrder(order, ORDER_STATES.ARRIVED_AT_PICKUP);
          sendJson(res, 200, order);
          return;
        }

        if (method === 'POST' && action === 'verify-pickup') {
          const order = getOrderOrThrow(orderId);
          const body = await readJsonBody(req);
          transitionOrder(order, ORDER_STATES.PICKUP_VERIFIED, {
            pickupOtp: body.pickupOtp,
          });
          sendJson(res, 200, order);
          return;
        }

        if (method === 'POST' && action === 'start-transit') {
          const order = getOrderOrThrow(orderId);
          transitionOrder(order, ORDER_STATES.IN_TRANSIT);
          sendJson(res, 200, order);
          return;
        }

        if (method === 'POST' && action === 'complete-delivery') {
          const order = getOrderOrThrow(orderId);
          const body = await readJsonBody(req);
          transitionOrder(order, ORDER_STATES.DELIVERED, {
            deliveryOtp: body.deliveryOtp,
          });
          if (order.driverId) {
            registry.releaseDriver(order.driverId);
          }
          sendJson(res, 200, order);
          return;
        }

        if (method === 'POST' && action === 'cancel') {
          const order = getOrderOrThrow(orderId);
          const body = await readJsonBody(req);
          transitionOrder(order, ORDER_STATES.CANCELLED, {
            note: body.reason ? `Cancelled: ${body.reason}` : 'Cancelled by user',
          });
          if (order.driverId) {
            registry.releaseDriver(order.driverId);
          }
          sendJson(res, 200, order);
          return;
        }
      }

      sendJson(res, 404, {
        error: `Route not found: ${method} ${pathname}`,
        code: 'NOT_FOUND',
      });
    } catch (err) {
      if (err instanceof PricingError || err instanceof OrderStateError) {
        sendJson(res, err.statusCode, {
          error: err.message,
          code: err.code,
        });
        return;
      }

      sendJson(res, 500, {
        error: err.message || 'Internal Server Error',
        code: 'INTERNAL_ERROR',
      });
    }
  });

  server.registry = registry;
  server.orders = orders;

  return server;
}

const isMainModule =
  process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;

if (isMainModule) {
  const port = Number(process.env.PORT) || 4000;
  const app = createApp();
  app.listen(port, () => {
    console.log(`DropJet backend listening on http://localhost:${port}`);
  });
}
