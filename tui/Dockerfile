FROM rust:1-slim-bookworm

ARG UID=1000
ARG GID=1000

RUN apt-get update && apt-get install -y \
    pkg-config libssl-dev \
    && rm -rf /var/lib/apt/lists/*

RUN groupadd -g $GID reed && useradd -m -u $UID -g $GID reed && \
    mkdir -p /usr/local/cargo/registry && \
    chown -R reed:reed /usr/local/cargo

RUN rustup component add clippy rustfmt

USER reed
WORKDIR /workspace/tui
