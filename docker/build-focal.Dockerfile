FROM ubuntu:focal

ADD assets/dpkg_nodoc /etc/dpkg/dpkg.cfg.d/90_nodoc
ADD assets/dpkg_nolocale /etc/dpkg/dpkg.cfg.d/90_nolocale
ADD assets/apt_nocache /etc/apt/apt.conf.d/90_nocache
ADD assets/apt_mindeps /etc/apt/apt.conf.d/90_mindeps

ARG DEBIAN_FRONTEND=noninteractive

# default dependencies
RUN set -e \
    && apt-get update \
    && apt-get -y install appstream autoconf automake autopoint build-essential cmake git libass-dev libbz2-dev libfontconfig1-dev libfreetype6-dev \
        libfribidi-dev libharfbuzz-dev libjansson-dev liblzma-dev libmp3lame-dev libnuma-dev libogg-dev libopus-dev libsamplerate-dev libspeex-dev \
        libtheora-dev libtool libtool-bin libturbojpeg0-dev libvorbis-dev libx11-dev libx264-dev libxml2-dev libvpx-dev m4 make ninja-build patch pkg-config \
        python3 python-is-python3 tar zlib1g-dev libmp3lame-dev libnuma-dev libopus-dev libspeex-dev libvpx-dev libva-dev libdrm-dev libxml2-dev \
        libjansson-dev git debhelper-compat yasm distcc ccache wget libmfx-dev clang curl libssl-dev libcurl4-openssl-dev python3-pip \
    && printf '%s\n' 'meson==1.11.2 --hash=sha256:7e4f6e83fec83e3eaac928e058b073c7557b282c35b6a2024cea143a39926a39' > /tmp/meson-requirements.txt \
    && python3 -m pip install --no-cache-dir --require-hashes -r /tmp/meson-requirements.txt \
    && rm -rf /var/lib/apt/lists/* \
    && rm -rf /tmp/* /var/tmp/* /var/log/*

# HandBrake 1.11.2+ requires autoconf 2.71; focal only has 2.69
ARG AUTOCONF_SHA256=431075ad0bf529ef13cb41e9042c542381103e80015686222b8a9d4abef42a1c
RUN set -e \
    && apt-get update \
    && apt-get -y install wget ca-certificates \
    && cd /tmp \
    && wget https://ftp.gnu.org/gnu/autoconf/autoconf-2.71.tar.gz \
    && echo "${AUTOCONF_SHA256}  autoconf-2.71.tar.gz" | sha256sum -c - \
    && tar -xzf autoconf-2.71.tar.gz \
    && cd autoconf-2.71 \
    && ./configure --prefix=/usr \
    && make -j$(nproc) \
    && make install \
    && cd / \
    && rm -rf /tmp/autoconf-2.71* \
    && rm -rf /var/lib/apt/lists/* \
    && rm -rf /tmp/* /var/tmp/* /var/log/*

ARG NASM_VERSION=2.16.03
ARG NASM_SHA256=1412a1c760bbd05db026b6c0d1657affd6631cd0a63cddb6f73cc6d4aa616148
RUN set -e \
    && apt-get update \
    && apt-get -y install wget ca-certificates xz-utils \
    && cd /tmp \
    && wget "https://www.nasm.us/pub/nasm/releasebuilds/${NASM_VERSION}/nasm-${NASM_VERSION}.tar.xz" \
    && echo "${NASM_SHA256}  nasm-${NASM_VERSION}.tar.xz" | sha256sum -c - \
    && tar -xf "nasm-${NASM_VERSION}.tar.xz" \
    && cd "nasm-${NASM_VERSION}" \
    && ./configure --prefix=/usr/local \
    && make -j$(nproc) \
    && make install \
    && cd / \
    && rm -rf "/tmp/nasm-${NASM_VERSION}"* \
    && rm -rf /var/lib/apt/lists/* \
    && rm -rf /tmp/* /var/tmp/* /var/log/*

ARG CMAKE_SHA256=3e15dadfec8d54eda39c2f266fc1e571c1b88bf32f9d221c8a039b07234206fa
RUN set -e \
    && apt-get update \
    && apt-get -y install wget ca-certificates \
    && mkdir -p /deps \
    && wget -O /cmake-3.16.3-Linux-x86_64.tar.gz https://github.com/HandBrake/HandBrake-toolchains/releases/download/1.0/cmake-3.16.3-Linux-x86_64.tar.gz \
    && echo "${CMAKE_SHA256}  /cmake-3.16.3-Linux-x86_64.tar.gz" | sha256sum -c - \
    && tar -C /deps -xvf /cmake-3.16.3-Linux-x86_64.tar.gz \
    && rm -f /cmake-3.16.3-Linux-x86_64.tar.gz

# gtk stuff removed (gtk4 not supported in focal)

# Get Rust
# Get Rust via pinned, checksum-verified rustup installer
ARG RUSTUP_VERSION=1.29.1
ARG RUSTUP_SHA256=dda7234360b7f578ca8b0ddcb80145646fa61a67c1720a5abc7051b35c9fcb71
# Pin the toolchain so image rebuilds are reproducible. Bump it together
# with cargo-c below when a newer rustc is required.
ARG RUST_TOOLCHAIN=1.100.1
RUN curl -fsSL -o /tmp/rustup-init "https://static.rust-lang.org/rustup/archive/${RUSTUP_VERSION}/x86_64-unknown-linux-gnu/rustup-init" \
    && echo "${RUSTUP_SHA256}  /tmp/rustup-init" | sha256sum -c - \
    && chmod +x /tmp/rustup-init \
    && /tmp/rustup-init -y --default-toolchain "${RUST_TOOLCHAIN}" \
    && rm -f /tmp/rustup-init
ENV PATH="/root/.cargo/bin:${PATH}" \
    RUSTUP_TOOLCHAIN="${RUST_TOOLCHAIN}"

# Install pinned cargo-c
RUN cargo install cargo-c --locked --version '=0.10.28+cargo-0.101.0'

ENTRYPOINT ["sleep", "infinity"]
