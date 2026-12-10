FROM debian:bullseye

ADD assets/dpkg_nodoc /etc/dpkg/dpkg.cfg.d/90_nodoc
ADD assets/dpkg_nolocale /etc/dpkg/dpkg.cfg.d/90_nolocale
ADD assets/apt_nocache /etc/apt/apt.conf.d/90_nocache
ADD assets/apt_mindeps /etc/apt/apt.conf.d/90_mindeps

ARG DEBIAN_FRONTEND=noninteractive

# Bullseye is EOL; use the snapshot mirrors embedded in the official Docker
# image if available and disable the expired Valid-Until check so builds keep
# working after the release leaves the live mirrors.
RUN set -e \
    && mkdir -p /etc/apt/apt.conf.d \
    && printf 'Acquire::Check-Valid-Until "false";\nAcquire::Retries "3";\n' > /etc/apt/apt.conf.d/90snapshot \
    && if grep -q '^# deb http://snapshot.debian.org' /etc/apt/sources.list; then \
         sed -i 's/^# deb http:\/\/snapshot.debian.org/deb http:\/\/snapshot.debian.org/' /etc/apt/sources.list \
         && sed -i '/^deb http:\/\/deb.debian.org/d' /etc/apt/sources.list; \
       else \
         printf '%s\n' \
           'deb http://snapshot.debian.org/archive/debian/20260824T000000Z bullseye main' \
           'deb http://snapshot.debian.org/archive/debian-security/20260824T000000Z bullseye-security main' \
           'deb http://snapshot.debian.org/archive/debian/20260824T000000Z bullseye-updates main' > /etc/apt/sources.list; \
       fi \
    && echo 'deb [check-valid-until=no] http://archive.debian.org/debian bullseye-backports main' > /etc/apt/sources.list.d/bullseye-backports.list \
    && apt-get update \
    && apt-get -y install appstream automake autopoint build-essential cmake git libass-dev libbz2-dev libfontconfig1-dev libfreetype6-dev \
        libfribidi-dev libharfbuzz-dev libjansson-dev liblzma-dev libmp3lame-dev libnuma-dev libogg-dev libopus-dev libsamplerate-dev libspeex-dev \
        libtheora-dev libtool libtool-bin libturbojpeg0-dev libvorbis-dev libx264-dev libxml2-dev libvpx-dev m4 make nasm ninja-build patch pkg-config \
        python3 python-is-python3 tar zlib1g-dev libmp3lame-dev libnuma-dev libopus-dev libspeex-dev libvpx-dev libva-dev libdrm-dev libxml2-dev \
        libjansson-dev git debhelper-compat yasm coreutils distcc ccache wget libmfx-dev clang curl libssl-dev libcurl4-openssl-dev \
        ca-certificates \
    && apt-get -y -t bullseye-backports install meson \
    && rm -rf /var/lib/apt/lists/* \
    && rm -rf /tmp/* /var/tmp/* /var/log/*

# HandBrake 1.11.2+ requires autoconf 2.71; bullseye only has 2.69.
# Install the package directly from a Debian snapshot. Local .deb files
# get no repository signature verification from apt, so pin the sha256.
ARG AUTOCONF_SHA256=7d798ed8c21fc7387127de1dfdb4640003d8ba033ae5a1ff29559610cbd0c323
RUN set -e \
    && apt-get update \
    && apt-get -y install wget ca-certificates \
    && cd /tmp \
    && wget https://snapshot.debian.org/archive/debian/20230114T205500Z/pool/main/a/autoconf/autoconf_2.71-3_all.deb \
    && echo "${AUTOCONF_SHA256}  autoconf_2.71-3_all.deb" | sha256sum -c - \
    && apt-get install -y ./autoconf_2.71-3_all.deb \
    && rm -f autoconf_2.71-3_all.deb \
    && rm -rf /var/lib/apt/lists/* \
    && rm -rf /tmp/* /var/tmp/* /var/log/*

# gtk stuff removed (gtk4 not supported in bullseye)

# Get Rust
# Get Rust via pinned, checksum-verified rustup installer
ARG RUSTUP_VERSION=1.29.1
ARG RUSTUP_SHA256=dda7234360b7f578ca8b0ddcb80145646fa61a67c1720a5abc7051b35c9fcb71
RUN curl -fsSL -o /tmp/rustup-init "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/x86_64-unknown-linux-gnu/rustup-init" \
    && echo "${RUSTUP_SHA256}  /tmp/rustup-init" | sha256sum -c - \
    && chmod +x /tmp/rustup-init \
    && /tmp/rustup-init -y \
    && rm -f /tmp/rustup-init
ENV PATH="/root/.cargo/bin:${PATH}"

# set default
# Install pinned cargo-c (rustup default toolchain is already stable)
RUN cargo install cargo-c --locked --version '=0.10.28+cargo-0.101.0'

ADD bin/cargo-wrapper /root/.cargo/bin/cargo-wrapper
RUN mkdir -p /root/.cargo/bin/orig && \
    mv /root/.cargo/bin/cargo /root/.cargo/bin/orig/cargo && \
    chmod +x /root/.cargo/bin/cargo-wrapper && \
    ln -s /root/.cargo/bin/cargo-wrapper /root/.cargo/bin/cargo

ENTRYPOINT ["sleep", "infinity"]
