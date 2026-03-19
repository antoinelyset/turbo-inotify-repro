# turbo watch inotify reproduction

Demonstrates that `turbo watch` fails on Linux when `node_modules` contains enough directories to exhaust the OS inotify watch limit.

## The problem

On Linux, turbo's file watcher registers one inotify watch per directory using recursive directory walking. In monorepos with large `node_modules`, this easily exceeds the OS limit (e.g. GKE default of 12,288), causing:

```
ERROR file watcher failed to start
```

macOS and Windows are unaffected — they use tree-level watchers (FSEvents / ReadDirectoryChanges) that don't have per-directory limits.

## Scenarios

### Bug: stock turbo exhausts inotify watches

```bash
docker compose run --build bug
```

Uses stock `turbo@2.8.19`. Creates 12,000+ fake directories in `node_modules` and sets a low inotify limit. **Expected**: turbo fails with `ERROR file watcher failed to start`.

### Fix: patched turbo skips gitignored directories

```bash
docker compose run --build with-fix
```

Builds turbo from a patched source tree that uses `ignore::WalkBuilder` instead of `walkdir::WalkDir` for inotify watch setup, so gitignored directories (like `node_modules`) are skipped. **Expected**: turbo starts successfully despite the low inotify limit.

> **Note**: The `with-fix` scenario builds turbo from source, which requires the patched turborepo source tree. By default, `docker-compose.yml` expects it at `../turborepo`. Update the `turbo-source` additional context path if your clone is elsewhere.

## How it works

- A pnpm monorepo with a single `packages/app` workspace
- 200 fake packages x 60 subdirs each = 12,000 extra directories in `node_modules`
- `sysctl -w fs.inotify.max_user_watches=$INOTIFY_LIMIT` constrains the watch limit
- Containers run with `--privileged` to allow sysctl writes
