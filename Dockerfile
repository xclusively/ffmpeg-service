# Use Node.js 20
FROM node:20-bookworm-slim

WORKDIR /app

# ffmpeg/ffprobe run inside this image (no Docker CLI, no host Docker socket).
RUN apt-get update && \
    apt-get install -y --no-install-recommends ffmpeg && \
    rm -rf /var/lib/apt/lists/*

# Copy package files
COPY package*.json ./
RUN npm install

# Copy source code
COPY infisical-loader.js ./
COPY index.js ./
COPY src/ ./src/

EXPOSE 8567

# Drop root — run as the image's built-in non-root "node" user (docker:S6471).
# App files are copied world-readable and the service only reads them. ffmpeg's work files go
# under os.tmpdir() (/tmp, writable by every user), so no chown is needed.
USER node

# ARCH-014: liveness probe (node only - no curl/wget in the image). Hits the cheap /health route;
# the port follows the container's PORT env (falls back to the service default). Docker never
# restarts on unhealthy by itself: the deploy gate and the host watcher act on this status.
HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:'+(process.env.PORT||8567)+'/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"

CMD ["node", "index.js"]