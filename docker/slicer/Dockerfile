FROM debian:bookworm-slim

RUN apt-get update \
    && apt-get install --no-install-recommends --yes prusa-slicer \
    && rm -rf /var/lib/apt/lists/*

RUN mkdir -p /data/input /data/output /profiles

WORKDIR /data
