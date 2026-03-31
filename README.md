# Gitea on My Cloud EX2 Ultra (OS 5), without Docker

Operator docs and scripts to run [Gitea](https://gitea.io/) from the official **Linux ARM** binary on Western Digital **My Cloud OS 5** (typical **ARMv7** / `armv7l`, **~1 GB RAM**). No Docker. Builds use **`linux-arm-5`** / **`linux-arm-6`** from upstream releases.

## What you get

- Bitbucket-like UI: repos, browser, pull requests, issues, orgs  
- **Personal access tokens** under **Settings → Applications**  
- **SQLite** in the default path below (no separate DB server required)

## Table of contents

| Step | Section |
|------|---------|
| **Start here** | [Prerequisites](#prerequisites) (Entware + `git` first) |
| 1 | [Baseline the NAS](#1-baseline-the-nas-ssh) |
| 2 | [Remote WD vs Gitea URL](#2-remote-wd-access-vs-gitea-url) |
| 3 | [Download the Gitea binary](#3-download-the-gitea-binary) |
| 4 | [Layout on the NAS](#4-layout-on-the-nas) |
| 5 | [First start and web installer](#5-first-start-and-web-installer) |
| 6 | [`app.ini` essentials](#6-appini-essentials) |
| 7 | [Access models](#7-access-models) |
| 8 | [Startup without Docker](#8-startup-without-docker) |
| 9 | [Tokens and HTTPS Git](#9-tokens-and-git-over-https) |
| 10 | [Backup and restore](#10-backup-and-restore) |
| 11 | [Troubleshooting](#11-troubleshooting) |
| — | [Files in this repo](#files-in-this-repo) |

---

## Prerequisites

Complete these **in order**. Gitea’s installer **requires `git` on `PATH`**; OS 5 usually has **no** system `git`, so **install Entware and `git` first**.

### 1. Install Entware and `git` (do this first)

[Entware](https://github.com/Entware/Entware) is a community package feed (`opkg`). For **ARMv7 soft-float** and **kernel ≥ 3.2**, use the **`armv7sf-k3.2`** feed ([packages](https://bin.entware.net/armv7sf-k3.2/Packages.html)). EX2 Ultra devices typically show **kernel 4.14** and **`armv7l`** — compatible with that feed ([architecture table](https://github.com/Entware/Entware/wiki/Alternative-install-vs-standard)).

**Check CPU and kernel**

```sh
uname -m
uname -r
```

Expect **`armv7l`** (or similar) and kernel **≥ 3.2**.

**Ensure `/opt` is writable**

Entware lives under **`/opt`**. Check space and permissions:

```sh
df -h /opt
ls -ld /opt
```

If `/opt` is too small or read-only, put Entware on your data volume (example only — **do not** destroy an existing `/opt` tree):

```sh
mkdir -p /mnt/HD/HD_a2/entware-root
# Only if safe: ln -s /mnt/HD/HD_a2/entware-root /opt
```

If `/opt` is already in use, search **WD Community** / Entware threads before replacing symlinks.

**Run the generic installer**

```sh
wget -qO- https://bin.entware.net/armv7sf-k3.2/installer/generic.sh | /bin/sh
```

If `wget` is missing:

```sh
curl -fsSL https://bin.entware.net/armv7sf-k3.2/installer/generic.sh | /bin/sh
```

Or copy `generic.sh` to the NAS with **scp** and run `sh generic.sh`.

**Install `git`**

```sh
export PATH="/opt/bin:/opt/sbin:$PATH"
opkg update
opkg install git
git --version
```

**Use with Gitea** — keep Entware early in `PATH` whenever you start Gitea (and in **`gitea.env`**):

```sh
export PATH="/opt/bin:/opt/sbin:/usr/sbin:/usr/bin:/sbin:/bin"
```

See [`scripts/env.example`](scripts/env.example).

**Entware troubleshooting**

| Issue | What to try |
|--------|-------------|
| Installer fails (read-only / no space) | Free space on the volume backing `/opt`; symlink `/opt` to a directory on **`/mnt/HD/...`** with space. |
| No `wget` / `curl` | Copy `generic.sh` via **scp**, then `sh generic.sh`. |
| Wrong arch / `opkg` errors | Use **`armv7sf-k3.2`** only — not x86_64 or aarch64 on EX2 Ultra. |
| Library errors after install | `opkg update && opkg upgrade`; [Entware discussions](https://github.com/Entware/Entware/discussions) with `uname -a` and logs. |

### 2. Other requirements

- **SSH** access (often **root** only on WD).  
- **Disk:** ~1–2 GB free minimum for Gitea metadata; repos grow with use.  
- **Disclaimer:** WD does not support third-party stacks; **back up** first; firmware updates may change paths.

### 3. If you cannot use Entware (fallback)

You may temporarily prepend `PATH` with a **`git`** found under **`.../Nas_Prog/_docker/vfs/.../usr/bin`** (leftover Docker layers). Run `"$path/git" --version`; if it works on ARM, export that `usr/bin` first in `PATH`. **Fragile** (wrong arch, pruned layers). Details: [Git fallback (Docker vfs paths)](#git-fallback-docker-vfs-paths) under **First start**.

---

## 1. Baseline the NAS (SSH)

Copy [`scripts/check-nas.sh`](scripts/check-nas.sh) to the NAS and run:

```sh
sh check-nas.sh
```

Confirm **`uname -m`**, **`git --version`** (after Entware `PATH`), and free disk. Adjust paths: WD often uses **`/shares/Volume_1/`** — use your real volume names.

## 2. Remote WD access vs Gitea URL

`https://device-local-….remotewd.com:8543` is WD **remote web access** to the device, **not** the Gitea URL. Gitea is a separate HTTP service (e.g. port **3000**). From your LAN, use **`http://<NAS-IP>:3000`** unless you expose Gitea another way.

## 3. Download the Gitea binary

From this repo on a PC or on the NAS:

```sh
cd scripts
GITEA_VERSION=1.25.5 sh download-gitea.sh
```

Produces `scripts/dist/gitea-<ver>-linux-arm-6` (see [`download-gitea.sh`](scripts/download-gitea.sh) for `GITEA_ARM_VARIANT`). Copy the binary to the NAS (e.g. `/shares/Volume_1/gitea/gitea`), `chmod +x gitea`.

On the NAS, `download-gitea.sh` defaults **`DIST`** to `/shares/Volume_1/gitea/dist` when that volume exists (avoids tiny `/root` tmpfs). Override with `DIST=/path` if needed. If **`curl: (23)`**, pick a directory on a large volume.

## 4. Layout on the NAS

| Path | Purpose |
|------|---------|
| `/shares/Volume_1/gitea/gitea` | Binary |
| `/shares/Volume_1/gitea/data/` | `GITEA_WORK_DIR` |
| `/shares/Volume_1/gitea/gitea-start.sh` | From this repo |
| `/shares/Volume_1/gitea/gitea.env` | From [`scripts/env.example`](scripts/env.example) |

## 5. First start and web installer

```sh
export PATH="/opt/bin:/opt/sbin:/usr/sbin:/usr/bin:/sbin:/bin"
cd /shares/Volume_1/gitea
export GITEA_WORK_DIR="/shares/Volume_1/gitea/data"
mkdir -p "$GITEA_WORK_DIR"
chmod +x ./gitea
export GITEA_I_AM_BEING_UNSAFE_RUNNING_AS_ROOT=true
./gitea web
```

Drop **`GITEA_I_AM_BEING_UNSAFE_RUNNING_AS_ROOT`** if you run as a non-root user. Add both `export`s to **`gitea.env`** for [`scripts/gitea-start.sh`](scripts/gitea-start.sh).

**Permission denied on `./gitea`:** `chmod +x ./gitea`; if still denied, the share may be **`noexec`** — remount with **`exec`** or run from an `exec`-allowed filesystem (see earlier README versions or WD forums).

**`Listen: http://0.0.0.0:3000`** means “all interfaces” — browse from another PC as **`http://<NAS-LAN-IP>:3000`**, not `0.0.0.0`. Set **Gitea base URL** in the wizard to **`http://<NAS-LAN-IP>:3000/`** (not `localhost` unless the browser is on the NAS).

### Web installer — field cheat sheet

| Field | Suggestion |
|-------|------------|
| **Database** | **SQLite3** — path e.g. `/shares/Volume_1/gitea/data/gitea.db`. Avoid MySQL unless you already manage it; **Error 1045** → wrong MySQL password — use SQLite or fix DB credentials. |
| **Repository root** | e.g. `/shares/Volume_1/gitea/data/gitea-repositories` |
| **LFS** | Empty to disable |
| **Run as** | `root` if you use the unsafe flag; else your UNIX user |
| **Domain / Base URL** | Your NAS LAN IP and port — must match the browser |
| **SSH port in Gitea** | Empty = HTTPS + tokens only; or e.g. `2222` for Gitea SSH |

### Git fallback (Docker vfs paths)

If Entware is not available, search and test:

```sh
find /usr /opt /mnt -type f -name git 2>/dev/null | head -20
```

Use a path ending in **`.../usr/bin/git`** from **`_docker/vfs`** only if `"$path" --version` succeeds on ARM. Prepend that **`usr/bin`** directory to **`PATH`**, then start Gitea. Prefer Entware long-term.

Ignore installer text about **Docker** — you use the bare binary.

After install: **Settings →** disable open registration if desired.

## 6. `app.ini` essentials

Live config: `$GITEA_WORK_DIR/custom/conf/app.ini`. See [`config/app.ini.example`](config/app.ini.example). **`DOMAIN`** and **`ROOT_URL`** must match the browser URL exactly.

## 7. Access models

- **LAN:** `ROOT_URL` = `http://<nas-ip>:3000/`  
- **SSH tunnel:** bind Gitea to `127.0.0.1`, then `ssh -L 3000:127.0.0.1:3000 ...` — see [`scripts/ssh-tunnel.config.example`](scripts/ssh-tunnel.config.example)

## 8. Startup without Docker

Use **cron `@reboot`**, an **init** script, or [`scripts/gitea-start.sh`](scripts/gitea-start.sh) with **`gitea.env`**. Example cron: [`scripts/cron-reboot.example`](scripts/cron-reboot.example).

## 9. Tokens and Git over HTTPS

**Settings → Applications** → personal access token. Clone with HTTPS using your username and token as password. Use the same host/port as **`ROOT_URL`**.

## 10. Backup and restore

Back up the whole **`GITEA_WORK_DIR`**. Restore with Gitea stopped, then start again.

## 11. Troubleshooting

### Segmentation fault

Confirm ELF (`ls -l` ~100 MB; `printf '\177ELF'` + `cmp` — see [`scripts/verify-gitea-binary.sh`](scripts/verify-gitea-binary.sh)). Then try **`linux-arm-5`**, by editing **`GITEA_ARM_VARIANT="${GITEA_ARM_VARIANT:-5}"`** and redownload. if that still doesn't work then try an older Gitea versions (e.g. **1.22.6**, **1.21.11**) via `GITEA_ARM_VARIANT` / `GITEA_VERSION` in [`download-gitea.sh`](scripts/download-gitea.sh).

### MySQL `Access denied for user 'gitea'`

Use **SQLite3** in the wizard, not MySQL, unless you have created DB users yourself.

### Other

Wrong ELF / exec format → try **`arm-5`** build or another release. **Forgejo** ARM builds are an alternative. **Bare Git over SSH** works without Gitea but without this UI.

---

## Files in this repo

| Item | Role |
|------|------|
| `scripts/check-nas.sh` | Baseline checks |
| `scripts/verify-gitea-binary.sh` | ELF check without `file`/`od` |
| `scripts/download-gitea.sh` | Fetch Gitea **linux-arm-*** + SHA256 |
| `scripts/gitea-start.sh` | Start with `gitea.env` |
| `scripts/env.example` | `GITEA_WORK_DIR`, `PATH`, root override |
| `scripts/cron-reboot.example` | `@reboot` sample |
| `scripts/ssh-tunnel.config.example` | SSH `LocalForward` |
| `config/app.ini.example` | Reference `app.ini` |

## Disclaimer

Western Digital may not support manual installs. Use at your own risk; keep backups.
