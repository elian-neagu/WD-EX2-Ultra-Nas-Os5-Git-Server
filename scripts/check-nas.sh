#!/usr/bin/env sh
# Run on the My Cloud NAS over SSH. Collects baseline facts for Gitea (Linux ARM).
# Usage: sh check-nas.sh

set -e

echo "=== OS / kernel ==="
uname -a 2>/dev/null || true
echo "machine: $(uname -m 2>/dev/null || echo unknown)"

echo ""
echo "=== Git (required by Gitea) ==="
if command -v git >/dev/null 2>&1; then
  git --version
else
  echo "GIT_NOT_FOUND: install or expose git before running Gitea."
fi

echo ""
echo "=== Memory ==="
if command -v free >/dev/null 2>&1; then
  free
elif [ -r /proc/meminfo ]; then
  head -n 5 /proc/meminfo
else
  echo "Could not read memory info."
fi

echo ""
echo "=== Disk (writable shares) ==="
df -h 2>/dev/null || df 2>/dev/null || true

echo ""
echo "=== Firmware / OS hints (if present) ==="
for f in /etc/os-release /etc/fw_ver /etc/version; do
  if [ -r "$f" ]; then
    echo "--- $f ---"
    cat "$f"
  fi
done

echo ""
echo "=== Init / cron (hints) ==="
if [ -d /etc/init.d ]; then
  echo "init.d entries (sample):"
  ls -la /etc/init.d 2>/dev/null | head -n 20 || true
fi
if command -v crontab >/dev/null 2>&1; then
  echo "crontab -l (current user):"
  crontab -l 2>/dev/null || echo "(none or no permission)"
fi

echo ""
echo "=== Shell ==="
echo "SHELL=${SHELL:-unknown}"
echo "Done."
