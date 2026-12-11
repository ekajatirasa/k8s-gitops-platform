# syntax=docker/dockerfile:1.7

# ---- deps: install production dependencies only ----
FROM node:22-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev

# ---- runtime: small, non-root image ----
FROM node:22-alpine AS runtime
ENV NODE_ENV=production PORT=8080
# Patch OS packages and drop package managers the app never uses at runtime.
# npm/yarn/corepack ship their own dependencies (e.g. node-tar) that otherwise
# show up as HIGH/CRITICAL CVEs in the image scan.
RUN apk upgrade --no-cache \
 && rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack \
           /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack \
           /usr/local/bin/yarn /usr/local/bin/yarnpkg /opt/yarn-*
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY package.json ./
COPY src ./src
# numeric UID so Kubernetes runAsNonRoot can verify it (named users fail that check)
USER 1000:1000
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://127.0.0.1:8080/healthz || exit 1
CMD ["node", "src/server.js"]
