# syntax=docker/dockerfile:1

ARG ALPINE_VERSION=3.22

FROM alpine:${ALPINE_VERSION} AS fetch

ARG OPENCODE_VERSION=2.6.7
ARG TARGETARCH

RUN apk add --no-cache ca-certificates curl libgcc libstdc++ tar

WORKDIR /download

RUN set -eux; \
    case "${TARGETARCH}" in \
      amd64) asset="opencode-linux-x64-baseline-musl.tar.gz" ;; \
      arm64) asset="opencode-linux-arm64-musl.tar.gz" ;; \
      *) echo "Unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    base="https://github.com/anomalyco/opencode/releases/download/v${OPENCODE_VERSION}"; \
    curl -fsSL -o "${asset}" "${base}/${asset}"; \
    curl -fsSL -o SHA256SUMS "${base}/SHA256SUMS"; \
    expected="$(awk -v file="${asset}" '$2 == file { print $1 }' SHA256SUMS | head -n 1)"; \
    test -n "${expected}"; \
    echo "${expected}  ${asset}" | sha256sum -c -; \
    tar -xzf "${asset}"; \
    chmod 0755 opencode; \
    ./opencode --version; \
    mkdir -p /out; \
    gzip -9 -c opencode > /out/opencode.gz; \
    rm -rf /download

FROM alpine:${ALPINE_VERSION} AS bun

ARG BUN_VERSION=1.4.4
ARG TARGETARCH

RUN apk add --no-cache curl libgcc libstdc++ unzip

RUN set -eux; \
    case "${TARGETARCH}" in \
      amd64) asset="bun-linux-x64-musl-baseline.zip" ;; \
      arm64) asset="bun-linux-aarch64-musl.zip" ;; \
      *) echo "Unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    curl -fsSL -o /tmp/bun.zip "https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/${asset}"; \
    unzip -q /tmp/bun.zip -d /tmp/bun; \
    mkdir -p /out; \
    cp /tmp/bun/bun-linux-*/bun /out/bun; \
    chmod 0755 /out/bun; \
    /out/bun --version; \
    rm -rf /tmp/bun /tmp/bun.zip

FROM alpine:${ALPINE_VERSION} AS base

ARG OPENCODE_VERSION

LABEL org.opencontainers.image.source="https://github.com/argoagentic/opencode-docker" \
      org.opencontainers.image.title="opencode-docker" \
      org.opencontainers.image.description="OpenCode CLI and server for Docker Desktop" \
      org.opencontainers.image.version="${OPENCODE_VERSION}" \
      org.opencontainers.image.licenses="MIT"

ENV HOME=/home/opencode \
    XDG_CONFIG_HOME=/home/opencode/.config \
    XDG_DATA_HOME=/home/opencode/.local/share \
    XDG_CACHE_HOME=/home/opencode/.cache \
    XDG_STATE_HOME=/home/opencode/.local/state \
    PATH=/home/opencode/.local/bin:/home/opencode/.opencode/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    LANG=C.UTF-8 \
    BUN_RUNTIME_TRANSPILER_CACHE_PATH=0 \
    PUID=1000 \
    PGID=1000 \
    OPENCODE_MODE=auto \
    OPENCODE_HOST=0.0.0.0 \
    OPENCODE_PORT=4096

RUN apk add --no-cache \
      bash \
      ca-certificates \
      curl \
      git \
      gzip \
      less \
      libgcc \
      libstdc++ \
      openssh-client \
      su-exec \
      tar \
      tini \
    && addgroup -g 1000 -S opencode \
    && adduser -u 1000 -D -S -G opencode -h /home/opencode -s /bin/bash opencode \
    && mkdir -p \
      /home/opencode/.config \
      /home/opencode/.local/share \
      /home/opencode/.local/state \
      /home/opencode/.local/bin \
      /home/opencode/.cache \
      /home/opencode/.opencode/bin \
      /opt/opencode \
      /workspace \
    && chown -R opencode:opencode /home/opencode /workspace

COPY --from=fetch /out/opencode.gz /opt/opencode/opencode.gz
RUN chmod 0644 /opt/opencode/opencode.gz \
    && gzip -t /opt/opencode/opencode.gz \
    && printf '%s\n' "${OPENCODE_VERSION}" > /etc/opencode-version

COPY --chmod=0755 entrypoint.sh /usr/local/bin/entrypoint.sh

WORKDIR /workspace
EXPOSE 4096
VOLUME ["/home/opencode"]
STOPSIGNAL SIGTERM

ENTRYPOINT ["/sbin/tini", "--", "/usr/local/bin/entrypoint.sh"]
CMD []

FROM base AS slim

FROM base AS full

ENV PATH=/home/opencode/.bun/bin:/home/opencode/.npm-global/bin:${PATH} \
    BUN_INSTALL=/home/opencode/.bun \
    NPM_CONFIG_PREFIX=/home/opencode/.npm-global

RUN apk add --no-cache \
      jq \
      nodejs \
      npm \
      py3-pip \
      python3 \
      ripgrep \
      uv

COPY --from=bun /out/bun /usr/local/bin/bun
RUN ln -sf /usr/local/bin/bun /usr/local/bin/bunx \
    && chmod 0755 /usr/local/bin/bun \
    && bun --version \
    && node --version \
    && uv --version
