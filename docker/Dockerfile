# syntax=docker/dockerfile:1
# Foundry RLM Floating License Server
#
# Requires Linux x86_64 binaries (rlm, foundry, rlmutil) in ./bin/
# Download from: https://www.foundry.com/licensing/tools
#   → "Linux Debian" or "Linux RPM" → extract the binaries from the package.
#
# Build:
#   docker build -t foundry-rlm ./docker
#
# Run (use docker-compose.yml instead – it sets the required mac_address):
#   docker compose -f docker/docker-compose.yml up -d

FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive

# Minimal runtime deps for the RLM ELF binaries
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
        libstdc++6 \
        libgcc-s1 \
        ca-certificates \
 && rm -rf /var/lib/apt/lists/*

# ── Binaries ─────────────────────────────────────────────────────────────────
# Copy the three Linux x86_64 binaries you extracted from the Foundry
# Licensing Utility (FLU) package. See docker/bin/README.md for instructions.
COPY bin/rlm     /opt/foundry-rlm/rlm
COPY bin/foundry /opt/foundry-rlm/foundry
# rlmutil is optional but useful for debugging
COPY bin/rlmutil /opt/foundry-rlm/rlmutil

RUN chmod +x /opt/foundry-rlm/rlm \
               /opt/foundry-rlm/foundry \
               /opt/foundry-rlm/rlmutil

# ── Runtime directories ───────────────────────────────────────────────────────
RUN mkdir -p /licenses /logs

WORKDIR /opt/foundry-rlm

# ── Ports ─────────────────────────────────────────────────────────────────────
# 5053 = main RLM daemon
# 4101 = Foundry ISV daemon
EXPOSE 5053/tcp
EXPOSE 4101/tcp

# ── Healthcheck ───────────────────────────────────────────────────────────────
# rlmutil returns 0 if the server is up and serving licenses
HEALTHCHECK --interval=30s --timeout=10s --start-period=15s --retries=3 \
    CMD /opt/foundry-rlm/rlmutil rlmstat -a -c 5053@localhost > /dev/null 2>&1 || exit 1

# ── Entrypoint ────────────────────────────────────────────────────────────────
# -c   : path to the floating license file (mounted volume)
# -dlog: debug log path             (mounted volume)
# -nows: disable the built-in web status server (optional; remove to enable on :5054)
# -o   : options file               (mounted volume, optional)
CMD ["/opt/foundry-rlm/rlm", \
     "-c",    "/licenses/foundry.lic", \
     "-dlog", "+/logs/rlm-debug.log", \
     "-nows"]
