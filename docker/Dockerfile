FROM docker.io/library/ubuntu:26.04

ENV DEBIAN_FRONTEND=noninteractive
ENV APT_INSTALL="apt-get install \
      -y \
      -o dpkg::options::=--force-confdef \
      -o dpkg::options::=--force-confold"

RUN \
  --mount=type=cache,id=var-lib-apt-lists,target=/var/lib/apt/lists \
  --mount=type=cache,id=var-cache-apt,target=/var/cache/apt \
  apt-get update && \
  yes '' | $APT_INSTALL \
    autoconf \
    automake \
    curl \
    git \
    make \
    strace \
    unzip \
    upx \
    xz-utils \
  && \
  apt-get clean && \
  rm -rf /etc/ssh/ssh_host_* \
  rm -rf /var/lib/apt/lists/*
