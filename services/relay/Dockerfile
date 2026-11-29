FROM debian:bookworm-slim AS fetch
ARG TARGETARCH=amd64
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip && rm -rf /var/lib/apt/lists/*
# Official Godot 4.5.1 release assets, pinned by the release's published SHA-256.
RUN case "$TARGETARCH" in \
      amd64) platform=x86_64; checksum=02ec53d1cc7dbb9cc6355393c61b9ab43d1244751a124f10248a4802830788cd ;; \
      arm64) platform=arm64; checksum=4a2c6bd5066aca9d207c75f540645e29272b129f2cf321d8ba30d922af11b00f ;; \
      *) exit 2 ;; \
    esac && \
    curl --fail --location --retry 3 "https://github.com/godotengine/godot-builds/releases/download/4.5.1-stable/Godot_v4.5.1-stable_linux.${platform}.zip" -o /tmp/godot.zip && \
    echo "$checksum  /tmp/godot.zip" | sha256sum --check - && \
    unzip /tmp/godot.zip -d /tmp/godot && \
    mv "/tmp/godot/Godot_v4.5.1-stable_linux.${platform}" /usr/local/bin/godot && chmod 755 /usr/local/bin/godot

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates libstdc++6 libgcc-s1 zlib1g libfontconfig1 libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libgl1 libasound2 libpulse0 && rm -rf /var/lib/apt/lists/* && useradd --create-home --uid 10001 relay
COPY --from=fetch /usr/local/bin/godot /usr/local/bin/godot
WORKDIR /app
COPY project.godot /app/project.godot
COPY scripts/net/coop_protocol.gd /app/scripts/net/coop_protocol.gd
COPY services/relay/server.gd services/relay/relay_server.gd /app/services/relay/
USER 10001:10001
EXPOSE 28740/udp
HEALTHCHECK --interval=30s --timeout=3s --retries=3 CMD kill -0 1 || exit 1
ENTRYPOINT ["godot", "--headless", "--path", "/app", "--script", "res://services/relay/server.gd", "--"]
CMD ["--port=28740", "--bind=*"]
