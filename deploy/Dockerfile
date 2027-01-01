# Born Here on the web: the page at /, and the game itself at /play/ (leave it out with WITH_GAME=0).
# Build from the root of the repository: docker build -f deploy/Dockerfile -t born-here .

FROM node:24-alpine AS page
WORKDIR /site
COPY site/package.json site/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY site/ ./
RUN npx tsc --noEmit && npx next build
# The test room is for the makers, not for visitors.
RUN rm -rf out/test out/test.html out/test.txt out/moves

FROM python:3.13-slim AS game
ARG WITH_GAME=1
ENV GODOT=4.8-stable
WORKDIR /game
COPY deploy/fetch_godot.py /fetch_godot.py
RUN mkdir -p /out/play && if [ "$WITH_GAME" = 1 ]; then python3 /fetch_godot.py "$GODOT"; fi
COPY project.godot ./
COPY deploy/export_presets.cfg ./
COPY data data
COPY sim sim
COPY game game
COPY art/export art/export
# The scripts that give the models their materials when they are imported.
COPY art/blender art/blender
RUN if [ "$WITH_GAME" = 1 ]; then \
      godot --headless --path . --import > /tmp/log 2>&1 && \
      godot --headless --path . --export-release Web /out/play/index.html >> /tmp/log 2>&1 && \
      if grep -E 'Failed loading|SCRIPT ERROR|Parse Error' /tmp/log; then exit 1; fi && \
      test -s /out/play/index.pck && \
      gzip -9 -k /out/play/index.pck /out/play/index.wasm /out/play/index.js; fi

FROM caddy:2-alpine
COPY deploy/Caddyfile /etc/caddy/Caddyfile
COPY --from=page /site/out /srv
COPY --from=game /out/play /srv/play
EXPOSE 8080 80 443
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://127.0.0.1:8081/ok || exit 1
