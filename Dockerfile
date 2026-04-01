FROM rust:latest AS base

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    valgrind \
    perf-tools-unstable \
    linux-perf \
    elfutils \
    clang \
    llvm-dev \
    libclang-dev \
    gdb \
    lldb \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN rustup install nightly && rustup component add rustfmt clippy miri --toolchain nightly

WORKDIR /workspace
