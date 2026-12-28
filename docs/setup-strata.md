# Strata Setup & Install

How Strata was installed and configured on this machine (Windows 11 Pro).

## Install

- Installed from the official Strata installer for Windows.
- Lives at `C:\Users\dherm\AppData\Local\Strata`
- CLI on PATH: `C:\Users\dherm\AppData\Local\Strata\terminal\current\bin\strata.cmd`
- Version at setup time: **strata 0.2.41** (build 0.1.93)

## Components

| Component | Path |
|-----------|------|
| Terminal / CLI | `%LOCALAPPDATA%\Strata\terminal\current` |
| Bundled Python (3.12.15) | `%LOCALAPPDATA%\Strata\components\control\0.1.93\python\python.exe` |
| Agent data / skills | `%USERPROFILE%\.strata\data\agent\skills-live` |
| Workspace | `C:\Users\dherm\Documents\Strata\Workspace` |

## Configuration notes

- **Approval policy:** set to `never` (user directive, 2026-12-28) — the
  agent runs commands without asking for confirmation each time. Use this
  only on a trusted machine; consider `ask` when experimenting with
  destructive operations.
- Workspace is the working directory for agent sessions; project notes go
  in `project.md` at the workspace root and are never committed to git.
- Skills available: `hardware-report`, `code-review`, `commit-messages`.

## Working with Strata in this project

1. Open a session in the workspace folder.
2. The agent has PowerShell access (`pwsh` tool), browser, and memory tools.
3. Per-ticket git workflow is used on this repo: branch → build/test →
   commit → PR → self-merge → close issue → next ticket.

## Verified

- `strata --version` → 0.2.41
- `gh auth status` → logged in as **dherman516** (keyring, HTTPS)
- Workspace and memory tools operational