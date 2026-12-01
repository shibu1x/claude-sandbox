FROM ubuntu:26.04

# Fail the build if any command in a pipe fails (e.g. `curl | bash`),
# instead of silently swallowing it and reporting success.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# When set, use an apt proxy (e.g. apt-cacher-ng) during the build for plain
# HTTP requests only; HTTPS goes DIRECT since apt-cacher-ng can't cache
# encrypted traffic anyway.
ARG APT_PROXY_HOST
RUN if [ -n "$APT_PROXY_HOST" ]; then \
      { \
        echo "Acquire::http::Proxy \"http://${APT_PROXY_HOST}:3142\";"; \
        echo "Acquire::https::Proxy \"DIRECT\";"; \
      } > /etc/apt/apt.conf.d/01proxy; \
    fi

# Install base tools commonly needed inside the sandbox
RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    curl \
    ca-certificates \
    build-essential \
    less \
    procps \
    sudo \
    python3 \
    python3-pip \
    python3-venv \
    python3-requests \
    sqlite3 \
    bsdextrautils \
    openssh-client \
    && rm -rf /var/lib/apt/lists/*

# Install Node.js (needed for the Claude Code CLI) by copying it from the
# official node image instead of running the NodeSource setup script.
COPY --from=node:24-slim /usr/local/ /usr/local/

# Install Claude Code CLI
RUN npm install -g @anthropic-ai/claude-code

# The CLI is installed globally as root, so it can't self-update as the
# non-root user; updates happen by rebuilding the image instead.
ENV DISABLE_AUTOUPDATER=1

# Ubuntu ships a default non-root "ubuntu" user (uid/gid 1000); reuse it
ARG USERNAME=ubuntu

# - passwordless sudo for the user
# - ~/.claude is where Claude Code config/auth persists (mounted as a volume)
# - /workspace is the default project dir (bind-mounted by compose)
RUN echo "$USERNAME ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers.d/$USERNAME \
    && chmod 0440 /etc/sudoers.d/$USERNAME \
    && mkdir -p /home/$USERNAME/.claude /workspace \
    && chown -R $USERNAME:$USERNAME /home/$USERNAME /workspace

WORKDIR /workspace

USER $USERNAME

ENTRYPOINT ["claude", "--dangerously-skip-permissions"]
