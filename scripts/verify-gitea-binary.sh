#!/usr/bin/env sh
# Verify the Gitea download without the `file` command (often missing on WD NAS).
# Usage: sh verify-gitea-binary.sh /path/to/gitea

BIN="${1:-./gitea}"

if [ ! -f "$BIN" ]; then
  echo "Not found: $BIN" >&2
  exit 1
fi

# Print first 4 bytes as hex (ELF magic 7f 45 4c 46). Tries od, busybox, python, perl.
print_elf_magic() {
  _b="$1"
  if command -v od >/dev/null 2>&1; then
    head -c 4 "$_b" | od -An -tx1
    return 0
  fi
  for bb in busybox /bin/busybox /sbin/busybox; do
    if [ -x "$bb" ]; then
      if head -c 4 "$_b" | "$bb" od -An -tx1 2>/dev/null; then
        return 0
      fi
    fi
  done
  if command -v hexdump >/dev/null 2>&1; then
    head -c 4 "$_b" | hexdump -C
    return 0
  fi
  if command -v python3 >/dev/null 2>&1; then
    python3 -c "import sys; d=open(sys.argv[1],'rb').read(4); print(' '.join('%02x'%x for x in d))" "$_b"
    return 0
  fi
  if command -v python >/dev/null 2>&1; then
    python -c "import sys; d=open(sys.argv[1],'rb').read(4); print(' '.join('%02x'%x for x in d))" "$_b"
    return 0
  fi
  if command -v perl >/dev/null 2>&1; then
    perl -e 'open F,shift @ARGV; read F,$d,4; print join(" ", map{sprintf "%02x",$_} unpack "C*",$d),"\n"' "$_b"
    return 0
  fi
  # No od/hexdump on many WD NAS (busybox built without od applet). Use cmp + printf.
  if command -v cmp >/dev/null 2>&1 && command -v printf >/dev/null 2>&1; then
    _ref="/tmp/gitea_elf_ref.$$"
    _got="/tmp/gitea_elf_first.$$"
    if printf '\177ELF' > "$_ref" 2>/dev/null && head -c 4 "$_b" > "$_got" 2>/dev/null; then
      if cmp -s "$_ref" "$_got" 2>/dev/null; then
        echo "7f 45 4c 46  (ELF header OK — verified with cmp, no od required)"
        rm -f "$_ref" "$_got"
        return 0
      fi
      echo "First 4 bytes are NOT the ELF magic (expected 7f 45 4c 46)." >&2
      rm -f "$_ref" "$_got"
      return 1
    fi
    rm -f "$_ref" "$_got"
  fi
  echo "Could not verify ELF header (need od, hexdump, python, perl, or cmp+printf)." >&2
  echo "Byte count (expect ~100MB):" >&2
  wc -c "$_b"
  return 1
}

echo "=== size (expect ~100MB for recent Gitea) ==="
ls -l "$BIN"

echo ""
echo "=== first 4 bytes (ELF magic should be 7f 45 4c 46) ==="
print_elf_magic "$BIN" || true

echo ""
echo "=== strings sample (should mention gitea / go) ==="
if command -v strings >/dev/null 2>&1; then
  strings "$BIN" 2>/dev/null | head -n 5
else
  echo "strings not available; skip"
fi

echo ""
echo "=== readelf (optional) ==="
if command -v readelf >/dev/null 2>&1; then
  readelf -h "$BIN" 2>/dev/null | head -n 20 || true
else
  echo "readelf not installed (normal on NAS)"
fi
