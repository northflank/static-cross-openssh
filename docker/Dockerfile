FROM docker.io/library/ubuntu:26.04

ENV DEBIAN_FRONTEND=noninteractive
ENV APT_INSTALL="apt-get install \
      -y \
      -o dpkg::options::=--force-confdef \
      -o dpkg::options::=--force-confold"

RUN \
  --mount=type=cache,id=var-lib-apt-lists,target=/var/lib/apt/lists,sharing=locked \
  --mount=type=cache,id=var-cache-apt,target=/var/cache/apt,sharing=locked \
  `: Cache management` && \
    rm -f /etc/apt/apt.conf.d/docker-clean && \
    echo 'Binary::apt::APT::Keep-Downloaded-Packages "true";' > /etc/apt/apt.conf.d/keep-cache && \
  `: Install stuff` && \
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
  `: Cleanup` && \
    rm -rf /etc/ssh/ssh_host_*
