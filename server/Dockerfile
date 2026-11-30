FROM node:22-bookworm-slim AS runtime
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip libgl1 libx11-6 libxcursor1 libxinerama1 libxrandr2 libxi6 libasound2 libpulse0 libfontconfig1 libdbus-1-3 libudev1 && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL --retry 3 https://github.com/godotengine/godot-builds/releases/download/4.4.1-stable/Godot_v4.4.1-stable_linux.x86_64.zip -o /tmp/godot.zip && unzip -q /tmp/godot.zip -d /tmp && install -m 755 /tmp/Godot_v4.4.1-stable_linux.x86_64 /usr/local/bin/godot && rm /tmp/godot.zip /tmp/Godot_v4.4.1-stable_linux.x86_64
WORKDIR /app
COPY server/ server/
COPY game/profile.gd game/battle.gd game/roster.gd game/progression.gd game/endgame.gd game/combat_replay.gd game/
COPY game/server/engine_rpc.gd game/server/
RUN printf 'config_version=5\n[application]\nconfig/name="Astral server"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' > game/project.godot && mkdir -p /data && chown node:node /data && godot --version
# Normalize copied source modes independently of the host checkout umask.
# Keep code root-owned and read-only to the runtime user; /data remains writable.
RUN find /app -type d -exec chmod 0755 {} + && find /app -type f -exec chmod 0644 {} +
USER node
ENV HOST=0.0.0.0 PORT=8787 DATA_DIR=/data XDG_DATA_HOME=/tmp/astral-data XDG_CONFIG_HOME=/tmp/astral-config XDG_CACHE_HOME=/tmp/astral-cache
EXPOSE 8787
HEALTHCHECK --interval=30s --timeout=5s CMD node -e "fetch('http://127.0.0.1:8787/health').then(r=>{if(!r.ok)process.exit(1)}).catch(()=>process.exit(1))"
CMD ["node","server/server.mjs"]

# Optional shadow migration / preview worker image. Local API stays dependency-free.
FROM runtime AS scale-tools
USER root
RUN apt-get update && apt-get install -y --no-install-recommends python3 python3-venv && rm -rf /var/lib/apt/lists/* \
    && python3 -m venv /opt/astral-scale \
    && /opt/astral-scale/bin/pip install --no-cache-dir -r /app/server/scale/requirements.txt
ENV PATH=/opt/astral-scale/bin:$PATH PYTHONDONTWRITEBYTECODE=1
USER node
HEALTHCHECK NONE
CMD ["python","server/scale/jobs.py","worker"]

FROM scale-tools AS authority-tools
USER root
COPY server/native/package*.json /opt/astral-native/
# CI generates a reviewable candidate until a transitive lock is committed.
# A private lab can still build without it; the release gate rejects that case.
RUN chmod 0644 /opt/astral-native/package*.json && if [ -f /opt/astral-native/package-lock.json ]; then npm ci --prefix /opt/astral-native --omit=dev --ignore-scripts --no-audit --no-fund; else npm install --prefix /opt/astral-native --omit=dev --ignore-scripts --no-audit --no-fund; fi && npm cache clean --force
USER node

FROM runtime AS default
