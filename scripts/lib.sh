# Shared helpers (sourced).
sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'; else shasum -a 256 "$1" | awk '{print $1}'; fi
}
nproc_() { getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2; }
