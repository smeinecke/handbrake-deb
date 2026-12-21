#!/bin/bash
set -e

if [ -z "${1:-}" ] || [ -z "${2:-}" ]; then
  echo "Usage: $0 <flavor> <handbrake-tag>"
  echo "Example: $0 bookworm 1.10.2"
  exit 1
fi

DEB_FLAVOR="$1"
HB_TAG="$2"

if [ ! -f "docker/build-${DEB_FLAVOR}.Dockerfile" ]; then
  echo "No Dockerfile for flavor '${DEB_FLAVOR}'"
  exit 1
fi

# Per-flavor image and per-invocation container names keep parallel builds
# for different flavors from removing each other's resources.
DOCKER_IMAGE_NAME="handbrake-build-${DEB_FLAVOR}"
DOCKER_CONTAINER_NAME="handbrake-build-${DEB_FLAVOR}-$$"

cleanup() {
  docker rm -f "$DOCKER_CONTAINER_NAME" >/dev/null 2>&1 || true
}
trap cleanup EXIT

TTY_FLAG=
if [ -t 0 ]; then
  TTY_FLAG="-t"
fi

set -x
docker build -t "$DOCKER_IMAGE_NAME" -f "docker/build-${DEB_FLAVOR}.Dockerfile" docker/

docker create --name "$DOCKER_CONTAINER_NAME" "$DOCKER_IMAGE_NAME"
docker cp scripts "$DOCKER_CONTAINER_NAME":/
docker start "$DOCKER_CONTAINER_NAME"

docker exec \
  -e "DEB_FLAVOR=$DEB_FLAVOR" \
  -e "HB_TAG=$HB_TAG" \
  -i ${TTY_FLAG} "$DOCKER_CONTAINER_NAME" \
  /scripts/build.sh

# docker cp does not expand container-side globs, so list and copy each
# .deb. Copying overwrites same-named files; unrelated packages in this
# directory are left untouched.
for pkg in $(docker exec "$DOCKER_CONTAINER_NAME" sh -c 'ls /*.deb 2>/dev/null'); do
  docker cp "$DOCKER_CONTAINER_NAME:${pkg}" .
done
