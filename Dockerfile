# Hermes Agent v0.18.2 — Zeabur deployment
# Source: NousResearch/hermes-agent @ v2026.7.7.2 (built from local staging tarball)
# Replaces v0.12.0 which was locked in old Docker image

FROM ghcr.io/astral-sh/uv:0.11.6-python3.13-trixie AS uv_base
FROM debian:13.4 AS runtime

# Copy uv from uv_base
COPY --from=uv_base /usr/local/bin/uv /usr/local/bin/uvx /usr/local/bin/

# System dependencies (slimmed from upstream Dockerfile for faster build)
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl iputils-ping python3 python-is-python3 ripgrep ffmpeg \
    gcc g++ make cmake python3-dev python3-venv libffi-dev libolm-dev procps \
    git openssh-client tini && \
    rm -rf /var/lib/apt/lists/*

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PLAYWRIGHT_BROWSERS_PATH=/opt/hermes/.playwright \
    NODE_PATH=/opt/hermes/node_modules

# Non-root user
RUN useradd -u 10000 -m -d /opt/data hermes || true

# Copy Hermes source from staging (v0.18.2)
WORKDIR /opt/hermes
COPY --chown=hermes:hermes . /opt/hermes/

# Build venv with locked dependencies
RUN cd /opt/hermes && \
    uv venv .venv --python 3.13 && \
    .venv/bin/pip install --upgrade pip wheel && \
    .venv/bin/pip install -e . && \
    chown -R hermes:hermes /opt/hermes

# Playwright browser install (optional - can be skipped if not using browser tools)
# RUN /opt/hermes/.venv/bin/playwright install chromium

# Entrypoint: run as hermes user, launch gateway in foreground
USER hermes
WORKDIR /opt/data

# Use tini to reap zombie processes (PID 1 hygiene)
ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["/opt/hermes/.venv/bin/hermes", "gateway"]
