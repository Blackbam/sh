# sh

A collection of useful Linux shell scripts for Ubuntu and Linux Mint.

| Script | What it does |
|---|---|
| [`update-all.sh`](#update-allsh) | Updates all apt, Snap and Flatpak packages in one go. |
| [`backup-ubuntu.sh`](#backup-ubuntush) | Backs up your system setup (package lists, apt sources, GNOME settings, crontab, optionally `/etc`) and your home folder (encrypted, with restic) to an external drive. |
| [`bootstrap-sdd.sh`](#bootstrap-sddsh) | Sets up a Spec-Driven Development (SDD) structure in a Git repository: templates, helper scripts, a CI gate and a Git hook. |

Contents:

- [update-all.sh](#update-allsh)
- [bootstrap-sdd.sh](#bootstrap-sddsh)
- [backup-ubuntu.sh](#backup-ubuntush)
  - [What gets backed up](#what-gets-backed-up)
  - [Usage](#usage)
  - [What is skipped in the home folder backup](#what-is-skipped-in-the-home-folder-backup)
  - [What is on the drive](#what-is-on-the-drive)
  - [Why the restic backup looks unreadable](#why-the-restic-backup-looks-unreadable)
  - [Step-by-step: restore a home folder from restic](#step-by-step-restore-a-home-folder-from-restic)
  - [Step-by-step: restore a whole machine](#step-by-step-restore-a-whole-machine)
  - [Maintenance](#maintenance)
  - [Troubleshooting](#troubleshooting)

---

## update-all.sh

Updates everything installed on the machine in one command.

```bash
./update-all.sh
```

Steps, in order:

1. **apt**: `apt update`, `apt upgrade -y`, `apt autoremove -y`, `apt clean`
2. **Snap**: `snap refresh`
3. **Flatpak**: `flatpak update -y`

It asks for your sudo password once. All upgrades are confirmed automatically (`-y`), so read the output if you want to know what changed. It does not stop when one step fails (for example when Flatpak is not installed), and the final message ("All updates completed successfully!") is printed either way.

---

## bootstrap-sdd.sh

Sets up a **Spec-Driven Development** workflow in a repository: features are first described in a spec (`SPEC.md`), then planned (`PLAN.md`), then split into tasks (`TASKS.md`) before code is written. Meant for teams that work with AI coding agents.

```bash
bash bootstrap-sdd.sh [target_dir] [--force]
```

- `target_dir`: the folder to set up (default: the current folder). It is created if it does not exist.
- `--force` / `-f`: overwrite files that already exist. Without it, existing files are left alone and reported as `[SKIP]`.
- `-h` / `--help`: show the help.

The script is not marked executable in the repository, so run it with `bash` (or `chmod +x bootstrap-sdd.sh` once).

What it creates:

| Path | Purpose |
|---|---|
| `CONSTITUTION.md` | Project rules that always apply: architecture rules, forbidden patterns (raw SQL, hard-coded secrets, ...), quality gates. Must not be changed by agents. |
| `AGENTS.md` | Instructions for AI agents: build/test commands, the mandatory SDD workflow, and when a change is small enough to skip SDD. |
| `specs/_template/SPEC.md`, `PLAN.md`, `TASKS.md` | Templates for a new feature. |
| `specs/active/`, `specs/baseline/` | Specs in progress, and specs of finished features. |
| `scripts/new-spec.sh <slug>` | Copies the templates to `specs/active/<slug>/` and fills in today's date. |
| `scripts/check-spec-sync.sh [base_ref]` | Gate: fails if source files (`src/`, `app/`, `lib/`, `pkg/`, `internal/`, `cmd/`) changed without a change under `specs/`, unless a commit message contains `[spec-exempt: <reason>]`. Also fails if `CONSTITUTION.md` changed without `[constitution-change: <reason>]`. |
| `.github/workflows/spec-gate.yml` | Runs the gate on every pull request to `main` / `master`. |
| `.github/PULL_REQUEST_TEMPLATE.md` | PR checklist for the SDD workflow. |
| `.githooks/pre-push` | Runs the gate before every `git push`. |

It also runs `git init` if the folder is not a Git repository yet, and sets `git config core.hooksPath .githooks` so the pre-push hook is active.

After running it: fill in your tech stack in `CONSTITUTION.md` and `AGENTS.md`, commit, and start a feature with `./scripts/new-spec.sh <feature-name>`.

---

## backup-ubuntu.sh

Backs up an Ubuntu / Mint machine to an external drive in two parts:

1. **The setup** (always): which packages are installed, where they come from, desktop settings. A few MB, takes seconds. Stored as plain, readable files, together with a script that reinstalls everything on a fresh system.
2. **The home folder** (with `--home`): all your files, backed up with [restic](https://restic.net/). Encrypted, compressed, deduplicated and incremental: the first run copies everything, later runs only copy what changed.

### What gets backed up

| Part | Content |
|---|---|
| apt | Manually installed packages (`apt-mark showmanual`), all package selections, all packages with versions, `/etc/apt/sources.list`, `sources.list.d/`, `preferences.d/`, `trusted.gpg.d/`, `keyrings/` |
| Flatpak | Installed apps (ID, branch, origin), remotes, user overrides |
| Snap | Installed snaps with channel and notes (e.g. `classic`) |
| Desktop | All GNOME / dconf settings (`dconf dump /`) |
| Crontab | Your user crontab (if you have one) |
| `/etc` | Optional with `--etc`: the whole `/etc` as `etc-backup.tar.gz` (needs sudo) |
| System info | Date, host name, Ubuntu version, kernel version |
| Home folder | Optional with `--home`: your whole home folder, encrypted with restic, minus caches and reinstallable dependencies (see below) |

### Usage

```bash
sudo apt install restic                      # needed for --home only

./backup-ubuntu.sh [options] /media/<you>/<DriveName>
```

| Option | Meaning |
|---|---|
| `-e`, `--etc` | Also save `/etc` as a `.tar.gz` (asks for your sudo password). |
| `-H`, `--home` | Also back up the home folder with restic. On the first run the restic repository `<drive>/restic-home` is created, and you choose its password. |
| `-h`, `--help` | Show the help (the comment block at the top of the script). |

Typical run, everything at once:

```bash
./backup-ubuntu.sh --etc --home /media/$USER/MyBackupDrive
```

What happens, in order:

1. Checks that the target folder exists and is writable. With `--home` it also checks that restic is installed and that the target is **not** inside your home folder.
2. Saves the setup to `<drive>/ubuntu-backup/<hostname>/setup-<YYYY-MM-DD_HH-MM-SS>/` and writes `restore-packages.sh` into the same folder.
3. Writes the exclude rules for the home backup to `~/.config/backup-ubuntu/restic-excludes.txt`. It searches your home folder for PHP projects (`composer.json` next to a `vendor/` folder) so their `vendor/` folders can be skipped.
4. With `--home`:
   - creates the restic repository `<drive>/restic-home` if it does not exist yet (`restic init`: **you choose the password here. Without it the backup can never be read.**)
   - asks for the password and runs `restic backup "$HOME" --one-file-system --exclude-caches --exclude-file ...`
   - keeps the computer from going to sleep while the backup runs (`systemd-inhibit`)
   - exit code 3 from restic (some files could not be read, e.g. locked or permission denied) is only a warning; the rest is backed up.
5. Without `--home`: prints the exact restic commands for your drive, so you can run them by hand.

Tip: to run without the password prompt, store the password in a file only you can read and tell restic about it:

```bash
printf '%s\n' 'your-password' > ~/.config/restic-pass && chmod 600 ~/.config/restic-pass
export RESTIC_PASSWORD_FILE=~/.config/restic-pass
```

(Keep a copy of the password somewhere other than this computer, for example in a password manager. If the computer dies, the file dies with it.)

### What is skipped in the home folder backup

Skipped because they can be downloaded or rebuilt again:

- `~/.cache`, `~/.local/share/Trash`, `~/snap/*/*/.cache`
- **every folder named `Cache` or `cache`, at any depth** (note: this also skips your own project folders called `cache`, e.g. `src/cache/`)
- package manager caches: `~/.npm`, `~/.yarn/berry/cache`, `~/.local/share/pnpm/store`, `~/.composer/cache`, `~/.config/composer/cache`
- project dependencies at any depth: `node_modules`, `bower_components`, `.pnpm-store`, `.yarn/cache`, `.yarn/unplugged`, `.yarn/install-state.gz`
- `vendor/` folders that have a `composer.json` next to them (other folders named `vendor` are kept)
- folders that contain a `CACHEDIR.TAG` file (`--exclude-caches`)
- other mounted file systems inside your home folder (`--one-file-system`), for example a network share mounted under `~/`

`~/.config/backup-ubuntu/restic-excludes.txt` is rewritten on every run. Put your own rules (restic patterns, one per line) into `~/.config/backup-ubuntu/exclude.txt`, for example:

```
/home/<you>/Downloads
/home/<you>/VirtualBox VMs
*.iso
```

After a restore, run `npm install` / `yarn` / `pnpm install` / `composer install` in your projects to bring the dependencies back.

### What is on the drive

```
<drive>/
├── ubuntu-backup/
│   └── <hostname>/
│       ├── setup-2026-12-01_18-30-12/      ← plain files, readable
│       │   ├── system-info.txt
│       │   ├── restore-packages.sh         ← reinstalls packages + settings
│       │   ├── apt/ flatpak/ snap/ desktop/
│       │   ├── crontab-user.txt
│       │   └── etc-backup.tar.gz           (with --etc)
│       └── setup-2026-12-08_19-02-44/
└── restic-home/                            ← encrypted home folder backups
    ├── config
    ├── data/  index/  keys/  locks/  snapshots/
```

### Why the restic backup looks unreadable

If you open `restic-home/` in a file manager you will only see folders like `data/3f/` with files named after long hex numbers. That is expected:

- restic **encrypts** everything (file contents, file names, folder structure, dates). Without the password nothing can be read, not even when each backup was made.
- restic does **not store one copy per backup**. It splits your files into chunks, stores every chunk only once and remembers which chunks make up which file. That is why the second backup takes minutes and almost no extra space.
- Each backup run is a **snapshot**. A snapshot is the full state of your home folder at that moment. Any snapshot can be restored completely, even if older snapshots were deleted.

You never restore by copying files out of `restic-home/`. You always ask restic, with the password. Then the dates, file names and contents all become visible again, as shown in the guide below.

### Step-by-step: restore a home folder from restic

You need: the backup drive, the repository password, and a Linux system with restic. All commands are run as your normal user (no `sudo`), unless noted.

**1. Install restic**

```bash
sudo apt install restic
restic version
```

On a fresh Ubuntu this comes from the Ubuntu archive. Any restic version can read a repository made by an older version. If the repository was made with a much newer restic than the one apt installs (an error about an unsupported repository version), download the current binary from <https://github.com/restic/restic/releases>.

**2. Plug in the drive and find its path**

```bash
ls /media/$USER/
```

Set two variables, so the commands below can be copied as they are. Replace `MyBackupDrive` with the name you saw:

```bash
export RESTIC_REPOSITORY=/media/$USER/MyBackupDrive/restic-home
ls "$RESTIC_REPOSITORY"            # must show: config data index keys locks snapshots
```

restic reads `RESTIC_REPOSITORY` automatically, so you do not need `-r ...` on every command. (Alternatively write `restic -r /media/<you>/<Drive>/restic-home ...` each time.)

**3. Give restic the password**

Either type it each time restic asks (simplest), or enter it once for this terminal without it being shown or saved in your shell history:

```bash
read -rs RESTIC_PASSWORD && export RESTIC_PASSWORD
```

If you have several backup drives with different passwords, a wrong password ends with `Fatal: wrong password or no key found`. Just try the next one; nothing is changed or locked by a wrong attempt.

**4. List the snapshots: this is where you see the dates**

```bash
restic snapshots
```

Example output:

```
ID        Time                 Host        Tags        Paths
---------------------------------------------------------------------------
a1b2c3d4  2026-11-24 20:15:03  laptop                  /home/alex
9f8e7d6c  2026-12-01 18:31:40  laptop                  /home/alex
5e6f7a8b  2026-12-08 19:03:12  laptop                  /home/alex
---------------------------------------------------------------------------
3 snapshots
```

- **ID**: the name of the snapshot. You use it (or the word `latest`) in the next commands.
- **Time**: when the backup was made.
- **Host**: which computer was backed up. If several computers back up into the same repository, add `--host <name>` to the commands below, otherwise `latest` means "newest of any computer".
- **Paths**: the folder that was backed up. Note it, you need it in step 6.

**5. Look inside a snapshot before you restore (optional, but recommended)**

List files:

```bash
restic ls latest /home/alex/Documents         # one folder of the newest snapshot
restic ls 9f8e7d6c --long | less                # everything, with sizes and dates
```

Find a file you are missing, across all snapshots:

```bash
restic find '*.odt'
restic find 'thesis*'
```

See what changed between two snapshots:

```bash
restic diff 9f8e7d6c 5e6f7a8b
```

Or browse all snapshots like a normal folder, sorted by date (needs FUSE: `sudo apt install fuse3` if it is missing):

```bash
mkdir -p ~/restic-mount
restic mount ~/restic-mount             # keeps running; open a second terminal
# second terminal:
ls ~/restic-mount/snapshots/            # one folder per backup, named by date
cp ~/restic-mount/snapshots/latest/home/alex/Documents/file.txt ~/
# when done: press Ctrl+C in the first terminal
```

This is the easiest way to get back a few files.

**6. Restore**

Choose one of the following. The examples use `/home/alex` as the backed-up folder; replace it with the path from the **Paths** column in step 4.

*a) Restore into a separate folder first (safest)*. Nothing in your current home folder is touched; you look at the result and copy what you need:

```bash
restic restore latest:/home/alex --target ~/restored-home
ls ~/restored-home
```

`latest:/home/alex` means "the contents of `/home/alex` in the newest snapshot", so the files land directly in `~/restored-home/Documents`, `~/restored-home/.config`, ... (not in `~/restored-home/home/alex/...`). Use a snapshot ID instead of `latest` for an older backup. You need enough free space for a second copy; if your disk is too small, use b) or c).

Then copy everything into your home folder. This overwrites files with the same name; add `--ignore-existing` to rsync to keep the files you already have instead:

```bash
rsync -a ~/restored-home/ ~/
rm -rf ~/restored-home
```

*b) Restore only some folders or files* directly to their original place:

```bash
restic restore latest --target / --include /home/alex/Documents --include /home/alex/Pictures
```

With `--target /` restic writes every file back to the full path it came from (`/home/alex/Documents/...`). Existing files with the same name are overwritten.

*c) Restore the whole home folder directly to its original place* (for a fresh install, or when the home folder is lost):

```bash
restic restore latest --target /
```

This only works as-is if your user name is the same as in the backup (the files go back to `/home/alex`). If the new user name is different, restore into the new home folder instead:

```bash
restic restore latest:/home/alex --target "$HOME"
```

> Do the full restore (c) **while not logged in to the desktop**: programs that run (GNOME, browser, mail) keep their settings in memory and overwrite the restored files when they exit. On the login screen press **Ctrl+Alt+F3**, log in on the text console with your user name and password, run the restore there, then `sudo reboot`. Or log in to the desktop, but close every program and log out and in again directly after the restore.

**7. Check the result**

Add `--verify` to any restore command above to make restic read every restored file again and compare it with the backup. Then look around:

```bash
ls -la ~
du -sh ~
```

restic restores file permissions and dates. It sets the file owner only when run as root; as a normal user every restored file belongs to you, which is what you want for a home folder.

**8. Afterwards**

- Reinstall project dependencies (`npm install`, `composer install`, ...). They were not in the backup.
- Caches (`~/.cache`, browser caches, ...) were not backed up. Programs rebuild them automatically.
- Forget the password in this terminal: `unset RESTIC_PASSWORD`, or close the terminal.

### Step-by-step: restore a whole machine

For a new or reinstalled computer:

1. **Install Ubuntu** and create your user. Use the **same user name** as before; this makes paths, settings and the restic restore simplest.
2. **Plug in the backup drive.**
3. **Reinstall packages and settings** from the newest setup folder:
   ```bash
   ls /media/$USER/MyBackupDrive/ubuntu-backup/<hostname>/
   bash /media/$USER/MyBackupDrive/ubuntu-backup/<hostname>/setup-<newest-date>/restore-packages.sh
   ```
   It restores the apt sources and keys, runs `apt-get update`, installs all manually installed apt packages that still exist, adds Flatpak remotes and installs the Flatpak apps, installs the snaps with their channels, and asks whether to load the GNOME settings. Answer **N** to that question if you are going to restore the home folder next, because the home folder backup already contains these settings (`~/.config/dconf/user`).

   If the backup is from an **older Ubuntu release** than the one you just installed, the copied apt sources (PPAs, third-party repos) may point to the old release and `apt-get update` may show errors. Fix or remove those files in `/etc/apt/sources.list.d/` and run the script again.
4. **Restore the home folder** with [the guide above](#step-by-step-restore-a-home-folder-from-restic), option c), from the text console (Ctrl+Alt+F3).
5. **Crontab** (if you had one): `crontab /media/$USER/MyBackupDrive/ubuntu-backup/<hostname>/setup-<date>/crontab-user.txt`
6. **`/etc`** (if saved with `--etc`): never extract it over `/`. Extract it to a temporary folder and copy back single files you need:
   ```bash
   mkdir ~/etc-old && tar -xzf .../setup-<date>/etc-backup.tar.gz -C ~/etc-old
   sudo cp ~/etc-old/etc/hosts /etc/hosts        # example
   ```
7. **Reboot.**

### Maintenance

```bash
export RESTIC_REPOSITORY=/media/$USER/MyBackupDrive/restic-home

restic snapshots                        # list backups
restic forget --keep-last 5 --prune     # keep the newest 5, free the space of the rest
restic check                            # verify the repository structure
restic check --read-data-subset=10%     # also read and verify 10% of the stored data
restic stats                            # repository size
restic key add                          # add a second password (e.g. a recovery password)
restic key list                         # list the passwords (keys) of the repository
restic unlock                           # remove a stale lock after an interrupted run
```

Old `setup-*` folders in `ubuntu-backup/<hostname>/` are never deleted automatically. Remove old ones by hand when you like; each one is complete on its own.

**Test your restore once in a while** (for example with `restic mount` or option a) above). A backup that was never restored is only a hope.

### Troubleshooting

| Problem | Solution |
|---|---|
| `Fatal: wrong password or no key found` | Wrong password for this repository. Check the drive (each drive has its own repository and password). Typing it is case-sensitive; check the keyboard layout on the text console. |
| `Fatal: unable to open config file ... no such file or directory` | `RESTIC_REPOSITORY` points to the wrong folder. It must be the folder that contains `config`, `data`, `keys`, ... |
| `unable to create lock ... repository is already locked` | An earlier run was interrupted. Make sure no other restic is running, then `restic unlock`. |
| `restic mount` fails with a FUSE error | `sudo apt install fuse3`, or use `restic restore` instead. |
| Backup is slow | Check the drive runs at USB 3 speed (`lsusb -t` shows `5000M` or more), use a USB 3 port and cable. ext4 or exFAT is much faster than NTFS. An external SSD is several times faster than a hard disk. Exclude large folders (VMs, Steam, Downloads) in `~/.config/backup-ubuntu/exclude.txt`. |
| `--home` says the target is inside the home folder | The drive is mounted somewhere below `~`. Use the mount point under `/media/<you>/`. |
| Exit code 3 / "some files could not be read" | Files that were locked or not readable (permission denied) were skipped; everything else is backed up. The list is printed above the warning. |

A no-install alternative (one full `tar.zst` archive per run, no incremental backups, no encryption) is described in the comment block at the top of `backup-ubuntu.sh`.

## License

MIT, see [LICENSE](LICENSE).
