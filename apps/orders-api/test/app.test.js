'use strict';

const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const { createApp } = require('../src/app');

let server;
let base;

before(async () => {
  server = createApp().listen(0);
  await new Promise((resolve) => server.once('listening', resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => server.close());

test('GET /healthz returns ok', async () => {
  const res = await fetch(`${base}/healthz`);
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { status: 'ok' });
});

test('POST /api/orders validates input', async () => {
  const res = await fetch(`${base}/api/orders`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ item: '', quantity: 0 }),
  });
  assert.equal(res.status, 400);
});

test('POST then GET /api/orders/:id round-trips an order', async () => {
  const created = await fetch(`${base}/api/orders`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ item: 'keyboard', quantity: 2 }),
  });
  assert.equal(created.status, 201);
  const { id } = await created.json();

  const res = await fetch(`${base}/api/orders/${id}`);
  assert.equal(res.status, 200);
  assert.equal((await res.json()).item, 'keyboard');
});

test('GET /metrics exposes request histogram', async () => {
  const res = await fetch(`${base}/metrics`);
  assert.equal(res.status, 200);
  assert.match(await res.text(), /http_request_duration_seconds_bucket/);
});
