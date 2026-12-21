#!/bin/bash
set -e
set -o pipefail
set -x

# Normalize a tag-ish string: strip leading 'v', 'V', or 'Release/'.
# HandBrake tags look like "1.10.2", but users may type "v1.10.2" or
# "Release/1.10.2". Debian versions must not have a leading "v".
normalize_tag() {
    printf '%s' "$1" | sed -e 's/^[Rr][Ee][Ll][Ee][Aa][Ss][Ee]\///' \
                           -e 's/^v//' \
                           -e 's/^V//'
}

if [[ -z "${HB_TAG}" ]]; then
    echo "Parameter HB_TAG missing!"
    exit 1;
fi

HB_TAG=$(normalize_tag "${HB_TAG}")

if [[ -z "${DEB_FLAVOR}" ]]; then
    echo "Parameter DEB_FLAVOR missing!"
    exit 1;
fi

DEB_REVISION="${DEB_REVISION:-1}"
case "${DEB_REVISION}" in
    ''|*[!0-9]*)
        echo "DEB_REVISION must be a positive integer: ${DEB_REVISION}"
        exit 1
        ;;
esac
if [ "$((10#${DEB_REVISION}))" -lt 1 ]; then
    echo "DEB_REVISION must be a positive integer: ${DEB_REVISION}"
    exit 1
fi
PKG_VERSION="${HB_TAG}-${DEB_REVISION}~${DEB_FLAVOR}"

SCRIPT=$(readlink -f "$0")
SCRIPTDIR=$(dirname "${SCRIPT}")
WORKDIR="${PWD}"

git config --global advice.detachedHead false
mkdir -p "/root/.bin"

# Enable ccache
export PATH="/root/.cargo/bin:/usr/lib/ccache:${PATH}"
export CCACHE_DIR="${WORKDIR}/cache/ccache"

# Checkout handbreak
cd "${WORKDIR}"
if [[ -d HandBrake ]]; then
  cd HandBrake
  git clean -xdf
  git fetch -t
  git checkout master
  git pull --ff-only
  cd ..
else
  git clone --branch master https://github.com/HandBrake/HandBrake.git
fi

# If building from tag use a specific version of sources
cd HandBrake

echo "Checkout from tag: ${HB_TAG}"
git checkout "refs/tags/${HB_TAG}" || git checkout "${HB_TAG}"

if [ -d /deps ]; then
  mv /deps/* .
  export PATH="${PWD}/cmake-3.16.3-Linux-x86_64/bin:${PATH}"
fi

# Display tools version
cmake --version | head -n 1
chmod  +x configure

# shellcheck disable=SC1091
source "/root/.cargo/env"

# Use the toolchain supplied by the build image. Install the floating stable
# toolchain only as a fallback when running outside the prepared images.
if ! rustup which cargo >/dev/null 2>&1; then
  rustup default stable
fi

# Prefer the real toolchain cargo binary in PATH resolution
RUST_TOOLCHAIN_BIN_DIR="$(dirname "$(rustup which cargo)")"
export PATH="${RUST_TOOLCHAIN_BIN_DIR}:${PATH}"

# create original source tar file - just for dpkg-buildpackage compatibility
git archive "HEAD" | bzip2 > "../handbrake_${HB_TAG}.orig.tar.bz2"
cp -vr "${SCRIPTDIR}/${DEB_FLAVOR}" debian
(
  echo "handbrake (${PKG_VERSION}) unstable; urgency=high"
  echo ""
  echo "  * upstream release"
  echo ""
  echo " -- HandBrake Build <handbrake-deb@github.com>  $(date '+%a, %d %b %Y %H:%M:%S %z')"
  echo ""
) > debian/changelog


DEB_BUILD_OPTIONS="noautodbgsym nocheck nodocs" dpkg-buildpackage -j"$(nproc)" -d -us -b -rfakeroot
cd ..
rm -vf ./*dbgsym*.deb
