# SOCIO Repository Structure hello

This repository is the **parent integration repo** for three independent projects:

- `socioapp` → mobile/web app project (submodule)
- `sociogated` → gated/visitor management project (submodule)
- `socioweb` → web + server project (submodule)

The parent repo does **not** duplicate child code history. It tracks each child repo by commit pointer using Git submodules.

---

## Why this setup is different

Unlike a monorepo, SOCIO keeps each project as its own repository while still giving one top-level workspace.

- Child repos keep independent commit history, issues, and release cadence.
- Parent repo tracks which exact commit of each child should be used together.
- Cross-project coordination happens in one place without merging codebases.

---

## Current layout

```text
SOCIO/
  .gitmodules            # submodule mapping and URLs
  .gitignore             # parent-level ignores only
  RepoStructure.md       # this file
  sync-submodules.ps1    # local pointer bump to each child's main
  .github/workflows/
    sync-submodules.yml  # automatic pointer bump on GitHub
  socioapp/              # submodule -> sociomobilev2
  sociogated/            # submodule -> universitygatedv2
  socioweb/              # submodule -> socio2026v2
```

---

## Initial clone and setup

Clone with submodules:

```bash
git clone --recurse-submodules https://github.com/thesachinyyadav/SOCIO.git
```

If already cloned without submodules:

```bash
git submodule update --init --recursive
```

---

## Submodules follow `main`

Each submodule has `branch = main` in `.gitmodules`. Git still saves one exact
commit per submodule in this repo, so after a submodule's `main` moves forward,
this repo has to record the new commit. `sync-submodules.ps1` does that:

```powershell
.\sync-submodules.ps1          # pull main in every submodule, commit the new pointers
.\sync-submodules.ps1 -Push    # same, then push SOCIO
```

---

## Automatic submodule sync (GitHub Actions)

`.github/workflows/sync-submodules.yml` does the same job on GitHub, so SOCIO
follows each child repo's `main` without anyone running the script.

It runs:

- every hour (schedule),
- by hand from the **Actions** tab (**Sync submodules → Run workflow**),
- when a child repo sends a `repository_dispatch` of type `submodule-updated`
  (see below), so pointers update within a minute of a push.

Each run checks out SOCIO's `main` with submodules, runs
`git submodule update --remote`, and if any pointer moved, commits as
`github-actions[bot]` with one line per submodule
(`socioweb -> a1b2c3d fix approval queue`) and pushes to `main`.
When nothing moved, it exits without a commit.

The workflow file must be on SOCIO's default branch (`main`) for the schedule
and `repository_dispatch` triggers to fire.

### Secrets

| Where | Secret | Needed when | What it needs |
|---|---|---|---|
| SOCIO | `SUBMODULE_SYNC_TOKEN` | any child repo is **private** | Fine-grained PAT: *Contents: read* on sociomobilev2, universitygatedv2, socio2026v2; *Contents: read and write* on SOCIO |
| each child repo | `SOCIO_DISPATCH_TOKEN` | you want instant sync on push | Fine-grained PAT on SOCIO: *Contents: read and write* (required to send `repository_dispatch`) |

Without `SUBMODULE_SYNC_TOKEN`, the workflow uses the built-in `GITHUB_TOKEN`
(`contents: write` on SOCIO), which can read only public child repos.
If branch protection on SOCIO's `main` blocks direct pushes, allow the token's
owner (or GitHub Actions) to bypass it, or the push step fails.

### Ping SOCIO from a child repo (optional)

Add this file to each child repo as `.github/workflows/notify-socio.yml`, and
add the `SOCIO_DISPATCH_TOKEN` secret to that repo:

```yaml
name: Notify SOCIO

on:
  push:
    branches: [main]

jobs:
  notify:
    runs-on: ubuntu-latest
    steps:
      - name: Send repository_dispatch to SOCIO
        env:
          GH_TOKEN: ${{ secrets.SOCIO_DISPATCH_TOKEN }}
        run: |
          gh api repos/thesachinyyadav/socio/dispatches \
            -f event_type=submodule-updated \
            -f "client_payload[repository]=${{ github.repository }}"
```

Without it, changes still reach SOCIO at the next hourly run.

---

## How updates flow (important)

When you change code in a child repo (example: `sociogated`), do this:

1. Commit and push in child repo:
   ```bash
   git -C sociogated add .
   git -C sociogated commit -m "<message>"
   git -C sociogated push
   ```
2. Commit updated pointer in parent repo:
   ```bash
   git add sociogated
   git commit -m "chore: bump sociogated submodule pointer"
   git push
   ```

If step 2 is skipped, SOCIO will still point to the old child commit.

---

## Team workflow rules

- Open feature branches in the child repo for code changes.
- Use parent repo commits only for:
  - submodule pointer bumps
  - parent documentation
  - integration-level files/scripts
- Keep `.gitmodules` URLs current if repos are renamed or transferred.

---

## Useful commands

Check tracked submodule commits:

```bash
git submodule status
```

Pull latest pointers from parent branch:

```bash
git pull
git submodule update --init --recursive
```

Update child repos to latest remote (manual flow):

```bash
git -C socioapp pull
git -C sociogated pull
git -C socioweb pull
```

Then commit any pointer updates in SOCIO if required.
