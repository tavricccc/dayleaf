# Dayleaf Repository Guidelines

Single-owner repository at `https://github.com/tavricccc/dayleaf` (Apache-2.0).

## Branches & Commits

- **`main` is the main line.** Work on task branches and merge locally into `main`.
- No issue-first ritual and no `dev` branch.
- **Never push to `DEEIX-AI`.**
- Use Conventional Commits in printable ASCII (`type: subject` or `type(scope): subject`). No AI attribution or `Co-authored-by` trailers.
- Keep commits clean and self-contained.

## Verification

Run the checks that match your changes:

```bash
cargo fmt --all --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace --no-fail-fast
RUSTDOCFLAGS="-D warnings" cargo doc --workspace --no-deps
node release/common/check-release.mjs
node --test release/common/release.test.mjs
```

## Conventions

- **Trilingual UI strings**: user-facing Fluent strings live in `crates/dayleaf-i18n/locales/en-US/`, `zh-CN/`, and `zh-TW/`. Keep all three in sync.
- **Web app**: lives in `cloud/dayleaf-sync-worker/public/`.
- **Single version source of truth**: release version lives in root `VERSION`.
- **Stable platform identifiers**: keep `io.github.tavricccc.dayleaf`, the iOS bundle ID, and the Windows MSI `UpgradeCode` unchanged.

## iOS Development from Windows

There is no Mac any more (`scripts/ios-mac.sh` needs one). GitHub builds, the simulator of this computer shows.

- **Build and test**: push the branch to `personal`, then `gh workflow run ios.yml -R tavricccc/dayleaf --ref <branch>` (`-f only=DayleafTests` for a part). A run is cancelled when no macOS runner comes free in 15 minutes; start it again.
- **Look at it**: the `x86sim` MCP server (WSL) runs an iPhone 17 Pro with iOS 27. It installs the unsigned IPA or the simulator app of a run as they are (`/mnt/c/...` paths). It needs no Xcode for that. Stop the device when done.

## Build Artifacts & Disk Footprint

- Keep `[profile.dev]` at `debug = false`, `incremental = false`, `strip = "symbols"` in `Cargo.toml`. Never commit `debug = true` or `line-tables-only`.
- Avoid extra `--target-dir` or profile trees; remove temporary target subdirectories when done.
- Keep local `target/` managed by `mbx` (`build_script_execution = false`, automatic GC enabled) and run `mbx gc` when local artifacts grow.
