# jvishnefske.github.io

Consolidated GitHub Pages hub serving all public `jvishnefske` web sites, apps, and documentation from a single repository at `https://jvishnefske.github.io/<name>/`.

## Published Sites

| Path | Source Repository | Branch / Source | Build Method |
|---|---|---|---|
| `/` | [`jvishnefske.github.io`](https://github.com/jvishnefske/jvishnefske.github.io) | `main` (`index.html`) | Hub index page (static) |
| `/SoftwareDefinedRadio/` | [`SoftwareDefinedRadio`](https://github.com/jvishnefske/SoftwareDefinedRadio) | `main` | Rust (`cargo doc` for `firmware` + `sdr_frontend`) |
| `/aludaModelBasedDevelopment/` | [`aludaModelBasedDevelopment`](https://github.com/jvishnefske/aludaModelBasedDevelopment) (+ sibling `middleware`) | `main` | Rust `1.95.0` + Trunk `v0.21.14` (`--public-url /aludaModelBasedDevelopment/`) |
| `/webCAM/` | [`webCAM`](https://github.com/jvishnefske/webCAM) | `main` | Rust `stable` + Trunk `v0.22.2` (`--public-url /webCAM/`) |
| `/mobileLlm/` (+ `/mobileLlm/dev/`) | [`mobileLlm`](https://github.com/jvishnefske/mobileLlm) | `main` (+ `dev` if present) | Node 22 + Vite (`BASE_PATH=/mobileLlm/`, `/mobileLlm/dev/`) + Playwright verify |
| `/middleware/` | [`middleware`](https://github.com/jvishnefske/middleware) | `main` + `esp-base-v*` releases | Rust (`wasm-pack` + `mwctl` `wasm32-wasip1`) + Node 24 + Vite (`base: "./"`) + release asset mirror |
| `/cam/` | [`cam`](https://github.com/jvishnefske/cam) | `gh-pages` (root) | Static copy as-is (prebuilt Trunk WASM output + preserved sub-apps) |
| `/guitar/` | [`guitar`](https://github.com/jvishnefske/guitar) | `main` (`docs/`) | Static copy (Parametric Stratocaster CAD generator) |
| `/starhold/` | [`starhold`](https://github.com/jvishnefske/starhold) | `main` (`docs/`) | Static copy (offline-capable PWA) |

Private repositories and forks are intentionally excluded.

### Notes on specific sites

- **`cam` and `webCAM`**: Historically, `webCAM`'s CI pushed `hil/combined-frontend` into `cam`'s `gh-pages` branch (with `keep_files: true`, preserving older sub-apps such as `animal-survival/` and `dag/`). The hub serves a fresh build of `webCAM` at `/webCAM/` and copies `cam`'s `gh-pages` tree as-is to `/cam/` without committing its large build artifacts into this repository.
- **`guitar`**: `jvishnefske/guitar`'s GitHub Pages configuration serves `docs/` on `main` (the Parametric Stratocaster CAD generator), so `/guitar/` mirrors `docs/` to preserve the existing live URL.
- **`middleware`**: Mirrors `esp-base-v*` release assets into `/middleware/firmware/` so browsers can fetch firmware binaries and `manifest.json` same-origin with CORS headers.

## How It Works

[`.github/workflows/pages.yml`](.github/workflows/pages.yml) runs on pushes to `main`, pull requests (build + assemble only), a nightly schedule (`06:00 UTC`), `workflow_dispatch`, and `repository_dispatch` (`rebuild-pages`):

1. Five parallel build jobs check out each built source repository and invoke [`scripts/assemble.sh`](scripts/assemble.sh) to build that site with its exact upstream commands and base path (`/<name>/`).
2. The `assemble` job downloads the built artifacts into `site/<name>/`, checks out the static sites (`cam`, `guitar`, `starhold`), runs `scripts/assemble.sh` to copy them plus the hub `index.html` and `.nojekyll`, verifies every `index.html`, and uploads the Pages artifact.
3. The `deploy` job deploys `site/` via `actions/deploy-pages`.

## Testing Locally

[`scripts/assemble.sh`](scripts/assemble.sh) performs the exact same builds and copies locally. Source repositories are cloned outside this repository (by default into `~/.hermes/cache/scratch/pages-src`), and assembled output is written to `./site` (gitignored):

```bash
# Assemble only the hub index and static sites (fast, no toolchains required)
./scripts/assemble.sh --static-only

# Assemble specific sites
./scripts/assemble.sh --sites hub,SoftwareDefinedRadio,mobileLlm,cam,guitar,starhold

# Try all sites, continuing past any that lack a local toolchain (e.g., trunk or wasm-pack)
./scripts/assemble.sh --best-effort

# Reuse existing checkouts without fetching from GitHub
./scripts/assemble.sh --no-fetch --static-only

# Preview the assembled site locally
python3 -m http.server 8000 --directory site
```

## Adding a New Site

To add a public repository `jvishnefske/<name>` served at `https://jvishnefske.github.io/<name>/`:

1. **Ensure base paths work under `/<name>/`** (relative paths `./`, Vite `BASE_PATH=/<name>/`, Trunk `--public-url /<name>/`, etc.).
2. **Add an `assemble_<name>()` function** in [`scripts/assemble.sh`](scripts/assemble.sh), register `<name>` in `ALL_SITES` (and `STATIC_SITES` if static), and add a case in `run_site()`.
3. **Wire it into [`.github/workflows/pages.yml`](.github/workflows/pages.yml)**:
   - *Static site*: add an `actions/checkout` step in the `assemble` job and include `<name>` in the `hub/scripts/assemble.sh ... --sites ...` call and the verification loop.
   - *Built site*: add a `build-<short>` job that installs its required toolchains (with actions pinned by commit SHA), runs `hub/scripts/assemble.sh --no-fetch --src-dir src --out-dir out --sites <name>`, and uploads `site-<name>`. Add the job to `assemble.needs`, download `site-<name>` into `site/<name>`, and add `<name>` to the verification loop.
4. **Add a card** in [`index.html`](index.html) linking to `./<name>/` and the source repository, and add a row to the table in this `README.md`.
5. **Test and lint**:
   ```bash
   shellcheck scripts/assemble.sh
   ./scripts/assemble.sh --sites hub,<name>
   ```
6. **Cutover**: Once the hub PR is merged and `https://jvishnefske.github.io/<name>/` is verified live, disable GitHub Pages on the individual source repository so GitHub routes `/<name>/` to the hub.
