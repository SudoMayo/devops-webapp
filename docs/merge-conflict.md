# Merge Conflict Resolution Log

## Cause
`feature/health-monitoring` and `feature/server-automation` were branched from the same commit on `main`. Both branches added an `## Operations` section to `README.md`. After PR #1 (`feature/health-monitoring`) was merged into `main`, PR #2 (`feature/server-automation`) conflicted on `README.md`.

## Conflict Output
Running `git merge origin/main` on `feature/server-automation` raised:
`CONFLICT (content): Merge conflict in README.md`

## Resolution
1. Reviewed the conflict markers (`<<<<<<<`, `=======`, `>>>>>>>`) in `README.md`.
2. Combined both documentation updates cleanly under `## Operations` and removed all markers.
3. Staged, committed, and pushed the resolution, then merged PR #2 cleanly into `main`.
