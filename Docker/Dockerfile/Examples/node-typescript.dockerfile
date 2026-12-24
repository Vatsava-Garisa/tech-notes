# ================================
#   STAGE 1 — Builder
# ================================
FROM node:18-alpine AS builder

WORKDIR /app

# Copy dependency manifests
COPY package*.json ./
COPY tsconfig*.json ./

# Install all dependencies INCLUDING devDependencies
RUN npm install

# Copy full source code
COPY src ./src

# Build TypeScript
RUN npm run build


# ================================
#   STAGE 2 — Production Image
# ================================
FROM node:18-alpine

WORKDIR /app

# Create non-root user (optional, Node image already has "node")
RUN addgroup -g 1001 -S nodejs && adduser -u 1001 -S nodejs

# Copy only manifest files (needed for npm ci)
COPY package*.json ./

# Install only production deps
RUN npm ci --only=production && npm cache clean --force

# Copy built code from builder stage
COPY --from=builder --chown=nodejs:nodejs /app/dist ./dist

# Switch to non-root user
USER nodejs

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD node -e "require('http').get('http://localhost:3000/health', (res) => {process.exit(res.statusCode === 200 ? 0 : 1)})"

# Ensure this file exists inside /app/dist
ENTRYPOINT ["node", "dist/server.js"]
