#!/usr/bin/env sh
# Download Gitea Linux ARM binary and checksum from GitHub releases.
# Run on any machine with curl; copy the binary to the NAS afterward.
#
# Gitea names builds linux-arm-5 and linux-arm-6 (Go GOARM). My Cloud EX2 Ultra
# is armv7l; use the default arm-6 build unless a release note says otherwise.
#
# Usage:
#   GITEA_VERSION=1.25.5 sh download-gitea.sh
#   GITEA_ARM_VARIANT=6 GITEA_VERSION=1.25.5 sh download-gitea.sh
#
# On My Cloud NAS: root $HOME is often a small tmpfs. The binary is ~100MB+.
# If DIST is unset and /shares/Volume_1 exists, we default to:
#   /shares/Volume_1/gitea/dist
# Override anytime:
#   DIST=/shares/Volume_1/Public/gitea-dist sh download-gitea.sh
#
# Output: $DIST/gitea-<ver>-linux-arm-<variant> and .sha256 file

set -e

GITEA_VERSION="${GITEA_VERSION:-1.25.5}"
GITEA_ARM_VARIANT="${GITEA_ARM_VARIANT:-6}"
TAG="v${GITEA_VERSION}"
NAME="gitea-${GITEA_VERSION}-linux-arm-${GITEA_ARM_VARIANT}"
BASE="https://github.com/go-gitea/gitea/releases/download/${TAG}"

# Default download directory: on WD OS 5, prefer a real data volume (not ~/dist on tiny rootfs).
if [ -z "$DIST" ]; then
  if [ -d /shares/Volume_1 ]; then
    DIST="/shares/Volume_1/gitea/dist"
  else
    DIST="./dist"
  fi
fi

mkdir -p "$DIST" || {
  echo "Cannot create DIST=$DIST — set DIST to a writable path on a volume, e.g. /shares/Volume_1/gitea/dist" >&2
  exit 1
}

# Writable check (some NAS layouts have tiny /root or /tmp)
if ! ( umask 022 && : >"$DIST/.gitea_write_test" ) 2>/dev/null; then
  echo "Cannot write to DIST=$DIST — use a share directory, e.g. DIST=/shares/Volume_1/gitea/dist" >&2
  exit 1
fi
rm -f "$DIST/.gitea_write_test"

cd "$DIST" || exit 1

echo "Using DIST=$(pwd)"
df -h . 2>/dev/null || df -k . 2>/dev/null | tail -1 || true

echo "Downloading ${NAME} (${TAG}) to $(pwd) ..."
if ! curl -fsSL --connect-timeout 30 --retry 3 -o "${NAME}" "${BASE}/${NAME}"; then
  echo "curl failed writing ${NAME} (exit 23 = write error: disk full, read-only FS, or tiny partition)." >&2
  echo "Fix: cd to a share or set DIST, e.g.  DIST=/shares/Volume_1/Public/gitea-dist sh /path/to/download-gitea.sh" >&2
  rm -f "${NAME}" 2>/dev/null
  exit 1
fi
if ! curl -fsSL --connect-timeout 30 --retry 3 -o "${NAME}.sha256" "${BASE}/${NAME}.sha256"; then
  echo "curl failed writing ${NAME}.sha256 — same fix as above (use DIST= on a large volume)." >&2
  rm -f "${NAME}" "${NAME}.sha256" 2>/dev/null
  exit 1
fi

echo "Verifying checksum ..."
if command -v sha256sum >/dev/null 2>&1; then
  sha256sum -c "${NAME}.sha256"
elif command -v shasum >/dev/null 2>&1; then
  EXPECTED="$(awk '{print $1}' "${NAME}.sha256")"
  ACTUAL="$(shasum -a 256 "${NAME}" | awk '{print $1}')"
  if [ "$EXPECTED" != "$ACTUAL" ]; then
    echo "Checksum mismatch: expected $EXPECTED got $ACTUAL" >&2
    exit 1
  fi
  echo "OK (shasum)"
else
  echo "WARN: install sha256sum or shasum to verify; files saved under $DIST" >&2
fi

chmod +x "${NAME}"
echo "Binary ready: $(pwd)/${NAME}"
