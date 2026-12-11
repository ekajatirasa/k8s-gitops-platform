'use strict';

const express = require('express');
const client = require('prom-client');

function createApp() {
  const app = express();
  app.use(express.json());

  // --- Metrics (RED: rate, errors, duration) -------------------------------
  const registry = new client.Registry();
  client.collectDefaultMetrics({ register: registry });

  const httpDuration = new client.Histogram({
    name: 'http_request_duration_seconds',
    help: 'HTTP request duration in seconds',
    labelNames: ['method', 'route', 'status'],
    buckets: [0.01, 0.05, 0.1, 0.25, 0.5, 1, 2.5],
    registers: [registry],
  });

  app.use((req, res, next) => {
    const end = httpDuration.startTimer();
    res.on('finish', () => {
      const route = req.route ? req.route.path : 'unmatched';
      end({ method: req.method, route, status: String(res.statusCode) });
    });
    next();
  });

  // --- In-memory store (demo only) -----------------------------------------
  const orders = [];

  // --- Probes ---------------------------------------------------------------
  app.get('/healthz', (_req, res) => res.json({ status: 'ok' }));
  app.get('/readyz', (_req, res) => res.json({ status: 'ready' }));

  app.get('/metrics', async (_req, res) => {
    res.set('Content-Type', registry.contentType);
    res.end(await registry.metrics());
  });

  // --- API ------------------------------------------------------------------
  app.get('/api/orders', (_req, res) => res.json(orders));

  app.post('/api/orders', (req, res) => {
    const { item, quantity } = req.body || {};
    if (typeof item !== 'string' || !item.trim() || !Number.isInteger(quantity) || quantity < 1) {
      return res.status(400).json({ error: 'item (string) and quantity (integer >= 1) are required' });
    }
    const order = { id: orders.length + 1, item: item.trim(), quantity, createdAt: new Date().toISOString() };
    orders.push(order);
    return res.status(201).json(order);
  });

  app.get('/api/orders/:id', (req, res) => {
    const order = orders.find((o) => o.id === Number(req.params.id));
    if (!order) return res.status(404).json({ error: 'order not found' });
    return res.json(order);
  });

  return app;
}

module.exports = { createApp };
