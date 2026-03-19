FROM node:20-slim

RUN apt-get update -qq && apt-get install -y procps git --no-install-recommends \
    && rm -rf /var/lib/apt/lists/*

RUN npm install -g pnpm@9.0.0 turbo@2.8.19

WORKDIR /app

COPY .gitignore pnpm-workspace.yaml package.json turbo.json ./
COPY packages/ ./packages/

RUN git init
RUN pnpm install --no-frozen-lockfile

# Simulate a large node_modules: 200 packages x 60 subdirs = 12,000 dirs.
RUN for pkg in $(seq 1 200); do \
      for sub in $(seq 1 60); do \
        mkdir -p /app/node_modules/fake-pkg-${pkg}/lib/util${sub}; \
      done; \
    done

ENV INOTIFY_LIMIT=12288

CMD ["sh", "-c", "\
  echo '=== inotify limit: '$INOTIFY_LIMIT' ===' && \
  sysctl -w fs.inotify.max_user_watches=$INOTIFY_LIMIT && \
  echo '' && \
  echo '=== Total dirs ===' && find /app -type d | wc -l && \
  echo '=== node_modules dirs ===' && find /app/node_modules -type d | wc -l && \
  echo '' && \
  echo '=== Starting turbo watch (expect failure) ===' && \
  turbo watch dev \
"]
