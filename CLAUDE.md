# Instructions for Claude

## Git: commit and push are done by the human only

- **Never run `git commit` or `git push`** in this repository, and never amend, rebase, merge, tag or reset history. Also do not create pull requests.
- The repository owner is the human in the loop: they review every change and commit and push it themselves.
- You may edit files and use read-only git commands (`git status`, `git diff`, `git log`, `git show`).
- When a change is ready, say so and leave it uncommitted in the working tree. Do not ask whether to commit.

## This is a sensitive toolkit

These scripts back up, restore and change a whole machine: packages, apt sources and keys, `/etc`, desktop settings and the complete home folder (encrypted with restic). A mistake can mean lost data, a backup that cannot be restored, or a broken system. So:

- **When something is unclear, ask before acting.** Do not guess the intent, the target drive, paths, or what should be included in or left out of a backup.
- Never run the scripts, or commands from them that write, restore, delete or change things (`restic init/backup/restore/forget/prune`, `sudo`, `apt`, `dconf load`, `crontab`, ...), on the real system or the real backup drive. Test in a throwaway folder or a throwaway restic repository in the scratchpad, and tell the user what you tested.
- Never handle restic passwords: do not ask for them, store them, print them, or put them in files or commands.
- Keep changes small and explain them. Point out any change in what gets backed up or excluded, and anything that could break restoring existing backups (repository paths, folder layout, `restore-packages.sh`).
- Keep `README.md` in sync when a script's behaviour or options change.
- Check shell changes with `bash -n` and `shellcheck` before calling them done.
