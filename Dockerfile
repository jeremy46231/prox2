FROM node:25 AS base

# Install dependencies only when needed
FROM base AS deps
# RUN apk add --no-cache libc6-compat
WORKDIR /app

# Copy package files
COPY package*.json yarn.lock* ./
RUN yarn install --frozen-lockfile

RUN ls -la

# Development stage with hot reloading
FROM base AS dev
WORKDIR /app

# Copy dependencies from deps stage (cached!)
COPY --from=deps /app/node_modules ./node_modules
COPY package.json yarn.lock* ./

# Copy config files
COPY tsconfig.json next-env.d.ts next.config.js .babelrc ./

# Copy source code (will be overridden by volume mounts in compose)
COPY lib ./lib
COPY pages ./pages
COPY web ./web

ENV NODE_ENV=development
ENV NODE_OPTIONS=--openssl-legacy-provider

EXPOSE 3000
CMD ["yarn", "dev"]

# Production builder stage
FROM base AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .

# Build the Next.js app
ENV NODE_ENV=production
ENV NODE_OPTIONS=--openssl-legacy-provider
RUN yarn build

# Production image, copy all the files and run next
FROM base AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV NODE_OPTIONS=--openssl-legacy-provider

RUN addgroup -g 1001 -S nodejs
RUN adduser -S -u 1001 -G nodejs nextjs

# Copy necessary files from builder
COPY --from=builder --chown=nextjs:nodejs /app/.next ./.next
COPY --from=builder --chown=nextjs:nodejs /app/node_modules ./node_modules
COPY --from=builder --chown=nextjs:nodejs /app/package.json ./package.json
# COPY --from=builder --chown=nextjs:nodejs /app/next-env.d.ts ./next-env.d.ts
# COPY --from=builder --chown=nextjs:nodejs /app/tsconfig.json ./tsconfig.json
# COPY --from=builder --chown=nextjs:nodejs /app/next.config.js ./next.config.js
# COPY --from=builder --chown=nextjs:nodejs /app/.babelrc ./.babelrc

# Copy source files needed at runtime
# COPY --from=builder --chown=nextjs:nodejs /app/lib ./lib
# COPY --from=builder --chown=nextjs:nodejs /app/pages ./pages
# COPY --from=builder --chown=nextjs:nodejs /app/web ./web

# Create public directory if it doesn't exist (Next.js expects it)
# RUN mkdir -p public && chown nextjs:nodejs public

USER nextjs

EXPOSE 3000

ENV PORT=3000
ENV HOSTNAME="0.0.0.0"

CMD ["node_modules/.bin/next", "start"]
