# Notes for Claude sessions in this repo

## Building

Test-build a host before anyone switches to it, without leaving an out-link:

```
nix build --no-link --print-out-paths .#nixosConfigurations.<host>.config.system.build.toplevel
```

- Always pass `--no-link`. Never leave `./result`, `result-*`, or `-o`/`--out-link` links (in the repo or in `/tmp`).
  Out-links are GC roots: a forgotten one pins an entire old system in the store for months. In Dec 2026,
  stale links held ~250 GB (uncompressed) on the desktop.
- If a link is genuinely needed (e.g. to inspect a build's files repeatedly), use the printed store path instead.
  If that won't do, create the link under `/tmp`, and delete it before the session ends.
- The switch itself (`nh os switch`, run by the user) reuses the paths the test build produced, so `--no-link` costs nothing.
- Don't switch, reboot, or commit unless asked.
