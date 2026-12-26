#!/usr/bin/env bash
# Assemble the consolidated GitHub Pages site from source repositories.
#
# Used both by .github/workflows/pages.yml (one site per job or static batch)
# and locally for testing builds and site assembly.

set -euo pipefail

OWNER="${PAGES_OWNER:-jvishnefske}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HUB_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

SRC_DIR="${PAGES_SRC_DIR:-$HOME/.hermes/cache/scratch/pages-src}"
OUT_DIR="${PAGES_OUT_DIR:-$HUB_DIR/site}"
FETCH=1
VERIFY=0
BEST_EFFORT=0
SITES_ARG="all"

ALL_SITES=(
  hub
  SoftwareDefinedRadio
  aludaModelBasedDevelopment
  webCAM
  mobileLlm
  middleware
  cam
  guitar
  starhold
)

STATIC_SITES=(
  hub
  cam
  guitar
  starhold
)

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

Assemble the consolidated GitHub Pages site under OUT_DIR/<site>/.

Options:
  --src-dir DIR       Directory for source repo checkouts (default: \$PAGES_SRC_DIR or ~/.hermes/cache/scratch/pages-src)
  --out-dir DIR       Output site directory (default: \$PAGES_OUT_DIR or <repo>/site)
  --sites LIST        Comma-separated site names or 'all' (default: all)
                      Valid: ${ALL_SITES[*]}
  --static-only       Assemble only hub and static sites (${STATIC_SITES[*]})
  --no-fetch          Do not clone/fetch repos; use existing directories in --src-dir
  --verify            Run headless browser verification where supported (mobileLlm)
  --best-effort       Continue assembling remaining sites if a site fails or lacks tools
  -h, --help          Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --src-dir)
      SRC_DIR="$2"
      shift 2
      ;;
    --out-dir)
      OUT_DIR="$2"
      shift 2
      ;;
    --sites)
      SITES_ARG="$2"
      shift 2
      ;;
    --static-only)
      SITES_ARG="hub,cam,guitar,starhold"
      shift
      ;;
    --no-fetch)
      FETCH=0
      shift
      ;;
    --verify)
      VERIFY=1
      shift
      ;;
    --best-effort)
      BEST_EFFORT=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
if [[ "$FETCH" -eq 1 ]]; then
  mkdir -p "$SRC_DIR"
fi
if [[ -d "$SRC_DIR" ]]; then
  SRC_DIR="$(cd "$SRC_DIR" && pwd)"
fi

log() {
  printf '[assemble] %s\n' "$*"
}

warn() {
  printf '[assemble] WARN: %s\n' "$*" >&2
}

die() {
  printf '[assemble] ERROR: %s\n' "$*" >&2
  return 1
}

require_cmd() {
  local cmd="$1"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    die "required command not found on PATH: $cmd"
  fi
}

require_rust_target() {
  local target="$1"
  if command -v rustup >/dev/null 2>&1 \
    && ! grep -qx "$target" < <(rustup target list --installed 2>/dev/null); then
    die "Rust target ${target} is not installed (run: rustup target add ${target})"
  fi
}

require_wasm_target() {
  require_rust_target "wasm32-unknown-unknown"
}

fetch_repo() {
  local repo="$1"
  local branch="$2"
  local dest="$3"

  if [[ "$FETCH" -eq 0 ]]; then
    [[ -d "$dest" ]] || die "source directory missing (and --no-fetch set): $dest"
    return 0
  fi

  local url="https://github.com/${OWNER}/${repo}.git"
  if [[ -d "$dest/.git" ]]; then
    log "Updating ${OWNER}/${repo} (${branch}) in $dest"
    git -C "$dest" fetch --depth 1 origin "$branch"
    git -C "$dest" checkout -B "$branch" FETCH_HEAD
  else
    log "Cloning ${OWNER}/${repo} (${branch}) into $dest"
    git clone --depth 1 --branch "$branch" "$url" "$dest"
  fi
}

copy_tree_no_git() {
  local src="$1"
  local dst="$2"
  rm -rf "$dst"
  mkdir -p "$dst"
  (cd "$src" && tar --exclude='.git' -cf - .) | (cd "$dst" && tar -xf -)
}

assemble_hub() {
  log "Assembling hub root -> $OUT_DIR"
  cp "$HUB_DIR/index.html" "$OUT_DIR/index.html"
  touch "$OUT_DIR/.nojekyll"
}

assemble_software_defined_radio() {
  require_cmd cargo
  local repo_dir="$SRC_DIR/SoftwareDefinedRadio"
  fetch_repo "SoftwareDefinedRadio" "main" "$repo_dir"

  log "Building SoftwareDefinedRadio rustdoc (firmware + sdr_frontend)"
  cargo doc --manifest-path "$repo_dir/firmware/Cargo.toml" --no-default-features --features std --no-deps
  cargo doc --manifest-path "$repo_dir/sdr_frontend/Cargo.toml" --no-deps

  local dst="$OUT_DIR/SoftwareDefinedRadio"
  rm -rf "$dst"
  mkdir -p "$dst/firmware" "$dst/frontend"
  cp -a "$repo_dir/firmware/target/doc/." "$dst/firmware/"
  cp -a "$repo_dir/sdr_frontend/target/doc/." "$dst/frontend/"

  cat > "$dst/index.html" <<'EOF'
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <title>SDR Transceiver Documentation</title>
  <style>
    body { font-family: system-ui; max-width: 800px; margin: 2rem auto; padding: 1rem; }
    a { color: #0066cc; }
    ul { line-height: 2; }
  </style>
</head>
<body>
  <h1>SDR Transceiver Documentation</h1>
  <h2>Firmware</h2>
  <ul>
    <li><a href="firmware/sdr_firmware/index.html">sdr_firmware</a> - Embedded firmware (STM32G474)</li>
  </ul>
  <h2>Frontend</h2>
  <ul>
    <li><a href="frontend/sdr_dsp_core/index.html">sdr_dsp_core</a> - DSP primitives (no_std)</li>
    <li><a href="frontend/sdr_dsp_wasm/index.html">sdr_dsp_wasm</a> - WASM AudioWorklet bindings</li>
    <li><a href="frontend/sdr_mode_psk31/index.html">sdr_mode_psk31</a> - PSK31 digital mode codec</li>
    <li><a href="frontend/sdr_ui/index.html">sdr_ui</a> - Leptos web UI</li>
  </ul>
</body>
</html>
EOF

  local page
  for page in \
    "$dst/index.html" \
    "$dst/firmware/sdr_firmware/index.html" \
    "$dst/frontend/sdr_dsp_core/index.html" \
    "$dst/frontend/sdr_dsp_wasm/index.html" \
    "$dst/frontend/sdr_mode_psk31/index.html" \
    "$dst/frontend/sdr_ui/index.html"; do
    [[ -f "$page" ]] || die "Missing staged doc: $page"
  done
}

assemble_aluda_model_based_development() {
  require_cmd cargo
  require_cmd trunk
  require_wasm_target

  # aluda lives in middleware at aluda/ (formerly its own repository,
  # aludaModelBasedDevelopment, whose page path is kept).
  local mw_dir="$SRC_DIR/middleware"
  local aluda_dir="$mw_dir/aluda"
  fetch_repo "middleware" "main" "$mw_dir"

  log "Building aludaModelBasedDevelopment (trunk --public-url /aludaModelBasedDevelopment/)"
  (
    cd "$aluda_dir/crates/aluda-app"
    trunk build --release --public-url "/aludaModelBasedDevelopment/"
  )

  local dst="$OUT_DIR/aludaModelBasedDevelopment"
  rm -rf "$dst"
  mkdir -p "$dst"
  cp -a "$aluda_dir/crates/aluda-app/dist/." "$dst/"
  cp "$dst/index.html" "$dst/404.html"
}

assemble_webcam() {
  require_cmd cargo
  require_cmd trunk
  require_wasm_target

  local repo_dir="$SRC_DIR/webCAM"
  fetch_repo "webCAM" "main" "$repo_dir"

  log "Building webCAM hil/combined-frontend (trunk --public-url /webCAM/)"
  (
    cd "$repo_dir/hil/combined-frontend"
    trunk build --release --public-url "/webCAM/"
  )

  local sha="unknown"
  if [[ -d "$repo_dir/.git" ]]; then
    sha="$(git -C "$repo_dir" rev-parse --short=8 HEAD)"
  fi
  local now
  now="$(date -u +%FT%TZ)"
  printf '{"sha":"%s","date":"%s","ref":"main"}\n' "$sha" "$now" \
    > "$repo_dir/hil/combined-frontend/dist/version.json"

  local dst="$OUT_DIR/webCAM"
  rm -rf "$dst"
  mkdir -p "$dst"
  cp -a "$repo_dir/hil/combined-frontend/dist/." "$dst/"
}

assemble_mobile_llm() {
  require_cmd node
  require_cmd npm

  local stable_dir="$SRC_DIR/mobileLlm"
  local dev_dir="$SRC_DIR/mobileLlm-dev"
  fetch_repo "mobileLlm" "main" "$stable_dir"

  if [[ "$FETCH" -eq 1 ]] \
    && git ls-remote --exit-code "https://github.com/${OWNER}/mobileLlm.git" refs/heads/dev >/dev/null 2>&1; then
    fetch_repo "mobileLlm" "dev" "$dev_dir"
  fi

  log "Building mobileLlm stable channel (BASE_PATH=/mobileLlm/)"
  (
    cd "$stable_dir"
    npm ci --ignore-scripts
    CHANNEL=stable BASE_PATH=/mobileLlm/ npm run build
    if [[ "$VERIFY" -eq 1 ]]; then
      CHANNEL=stable BASE_PATH=/mobileLlm/ npm run verify
    fi
  )

  local dst="$OUT_DIR/mobileLlm"
  rm -rf "$dst"
  mkdir -p "$dst"
  cp -a "$stable_dir/dist/." "$dst/"

  if [[ -d "$dev_dir" ]]; then
    log "Building mobileLlm dev channel (BASE_PATH=/mobileLlm/dev/)"
    (
      cd "$dev_dir"
      npm ci --ignore-scripts
      CHANNEL=dev BASE_PATH=/mobileLlm/dev/ npm run build
      if [[ "$VERIFY" -eq 1 ]]; then
        CHANNEL=dev BASE_PATH=/mobileLlm/dev/ npm run verify
      fi
    )
    mkdir -p "$dst/dev"
    cp -a "$dev_dir/dist/." "$dst/dev/"
  fi
}

assemble_middleware() {
  require_cmd cargo
  require_cmd wasm-pack
  require_cmd node
  require_cmd npm
  require_wasm_target
  require_rust_target "wasm32-wasip1"

  local repo_dir="$SRC_DIR/middleware"
  fetch_repo "middleware" "main" "$repo_dir"

  log "Building middleware web flasher (wasm-pack + mwctl wasm + vite)"
  (
    cd "$repo_dir/web"
    npm ci --ignore-scripts
    npm run build:wasm
    npm run build:mwctl
    npm run build
  )

  local dst="$OUT_DIR/middleware"
  rm -rf "$dst"
  mkdir -p "$dst"
  cp -a "$repo_dir/web/dist/." "$dst/"

  local fw="$dst/firmware"
  rm -rf "$fw"
  mkdir -p "$fw"

  if command -v gh >/dev/null 2>&1; then
    log "Mirroring esp-base-v* release assets from ${OWNER}/middleware"
    local tags latest tag version
    tags="$(gh release list -R "${OWNER}/middleware" --limit 100 --json tagName,createdAt \
      --jq '[.[] | select(.tagName | startswith("esp-base-v"))] | sort_by(.createdAt) | reverse | .[].tagName' || true)"
    latest=""
    for tag in $tags; do
      version="${tag#esp-base-v}"
      gh release download "$tag" -R "${OWNER}/middleware" --dir "$fw/$version" --pattern '*.bin' --pattern '*.json'
      if [[ ! -f "$fw/$version/manifest.json" ]]; then
        rm -rf "${fw:?}/$version"
        continue
      fi
      [[ -n "$latest" ]] || latest="$version"
    done
    if [[ -n "$latest" ]]; then
      cp -R "$fw/$latest" "$fw/latest"
      cp "$fw/$latest"/* "$fw/"
    fi
  else
    warn "gh CLI not found; skipping middleware esp-base-v* firmware release mirror"
  fi
}

assemble_cam() {
  local repo_dir="$SRC_DIR/cam"
  fetch_repo "cam" "gh-pages" "$repo_dir"

  log "Copying cam (gh-pages) as-is -> $OUT_DIR/cam"
  copy_tree_no_git "$repo_dir" "$OUT_DIR/cam"
}

assemble_guitar() {
  local repo_dir="$SRC_DIR/guitar"
  fetch_repo "guitar" "main" "$repo_dir"

  log "Copying guitar (main:docs/) -> $OUT_DIR/guitar"
  [[ -d "$repo_dir/docs" ]] || die "guitar/docs directory missing in $repo_dir"
  copy_tree_no_git "$repo_dir/docs" "$OUT_DIR/guitar"
}

assemble_starhold() {
  local repo_dir="$SRC_DIR/starhold"
  fetch_repo "starhold" "main" "$repo_dir"

  log "Copying starhold (main:docs/) -> $OUT_DIR/starhold"
  [[ -d "$repo_dir/docs" ]] || die "starhold/docs directory missing in $repo_dir"
  copy_tree_no_git "$repo_dir/docs" "$OUT_DIR/starhold"
}

run_site() {
  local site="$1"
  case "$site" in
    hub) assemble_hub ;;
    SoftwareDefinedRadio) assemble_software_defined_radio ;;
    aludaModelBasedDevelopment) assemble_aluda_model_based_development ;;
    webCAM) assemble_webcam ;;
    mobileLlm) assemble_mobile_llm ;;
    middleware) assemble_middleware ;;
    cam) assemble_cam ;;
    guitar) assemble_guitar ;;
    starhold) assemble_starhold ;;
    *)
      die "Unknown site: $site (valid: ${ALL_SITES[*]})"
      ;;
  esac
}

verify_site() {
  local site="$1"
  if [[ "$site" == "hub" ]]; then
    [[ -f "$OUT_DIR/index.html" ]] || die "Missing $OUT_DIR/index.html"
    [[ -f "$OUT_DIR/.nojekyll" ]] || die "Missing $OUT_DIR/.nojekyll"
  else
    [[ -f "$OUT_DIR/$site/index.html" ]] || die "Missing $OUT_DIR/$site/index.html"
  fi
}

SELECTED=()
if [[ "$SITES_ARG" == "all" ]]; then
  SELECTED=("${ALL_SITES[@]}")
else
  IFS=',' read -r -a SELECTED <<< "$SITES_ARG"
fi

SUCCEEDED=()
FAILED=()

for site in "${SELECTED[@]}"; do
  if [[ "$BEST_EFFORT" -eq 1 ]]; then
    if run_site "$site" && verify_site "$site"; then
      SUCCEEDED+=("$site")
    else
      warn "Site failed: $site"
      FAILED+=("$site")
    fi
  else
    run_site "$site"
    verify_site "$site"
    SUCCEEDED+=("$site")
  fi
done

printf '\n=== Assembly Summary (%s) ===\n' "$OUT_DIR"
printf 'Succeeded (%d): %s\n' "${#SUCCEEDED[@]}" "${SUCCEEDED[*]:-none}"
printf 'Failed    (%d): %s\n' "${#FAILED[@]}" "${FAILED[*]:-none}"

if [[ "${#FAILED[@]}" -gt 0 ]]; then
  exit 1
fi
