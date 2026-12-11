'use strict';

const { createApp } = require('./app');

const port = Number(process.env.PORT || 8080);
const server = createApp().listen(port, () => {
  console.log(JSON.stringify({ level: 'info', msg: 'orders-api listening', port }));
});

// Graceful shutdown so Kubernetes rolling updates don't drop in-flight requests
for (const signal of ['SIGTERM', 'SIGINT']) {
  process.on(signal, () => {
    console.log(JSON.stringify({ level: 'info', msg: `received ${signal}, shutting down` }));
    server.close(() => process.exit(0));
  });
}
