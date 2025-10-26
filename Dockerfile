# 3Speak Video Encoder
# Official Docker image for easy deployment

FROM node:18-alpine

# Install FFmpeg
RUN apk add --no-cache ffmpeg

# Create app directory
WORKDIR /app

# Copy package files
COPY package*.json ./

# Install all dependencies (including devDependencies for build)
RUN npm install

# Copy app source
COPY . .

# Build TypeScript
RUN npm run build

# Copy dashboard files to dist
RUN cp -r src/dashboard dist/

# Remove devDependencies after build
RUN npm prune --production

# Create work directory for video processing
RUN mkdir -p /app/work && chmod 777 /app/work

# Expose ports
EXPOSE 3001 3002

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=40s --retries=3 \
  CMD curl -f http://localhost:3001/api/health || exit 1

# Default environment variables
ENV NODE_ENV=production
ENV LOG_LEVEL=info
ENV WORK_DIR=/app/work

# Start the encoder (using compiled version)
CMD ["npm", "run", "start:compiled"]

# Labels for metadata
LABEL org.opencontainers.image.title="Sagar Video Encoder"
LABEL org.opencontainers.image.description="Sagar video encoding for Web3"
LABEL org.opencontainers.image.url="https://3speak.tv"
LABEL org.opencontainers.image.source="https://github.com/menobass/3speakencoder"
LABEL org.opencontainers.image.vendor="3Speak"
LABEL org.opencontainers.image.licenses="MIT"