# Strata Setup & Install

How Strata was installed and configured on this machine (Windows 11 Pro).
Strata is used in **two setups** on this box:

1. **Strata native inference** — Strata's own engine serving Qwen4-35B-A3B
2. **Strata + Ollama** — Ollama serving vision models for image work

## Install

- Installed from the official Strata installer for Windows.
- Lives at `C:\Users\dherm\AppData\Local\Strata`
- CLI on PATH: `C:\Users\dherm\AppData\Local\Strata\terminal\current\bin\strata.cmd`
- Version: **strata 0.2.47** (build 0.1.99) — updated 2026-12-30 from 0.2.41 (build 0.1.93)
- Engine packages present: `0.1.94-windows-x86_64-hip`, `0.1.99-windows-x86_64-hip`
  (the older `0.1.83-hip-rdna2` package that broke the compact config is gone)

## Components

| Component | Path |
|-----------|------|
| Terminal / CLI | `%LOCALAPPDATA%\Strata\terminal\current` |
| Bundled Python (3.12.15) | `%LOCALAPPDATA%\Strata\components\control\0.1.99\python\python.exe` |
| Engine components | `%LOCALAPPDATA%\Strata\components` (control, shapes) |
| Agent data / skills | `%USERPROFILE%\.strata\data\agent` |
| Local model configs | `%USERPROFILE%\.strata\models` |
| Workspace | `C:\Users\dherm\Documents\Strata\Workspace` |

## Setup 1 — Strata native inference (Qwen)

Strata runs Qwen4-35B-A3B with its own inference engine (`strata serve` /
`strata launch`), no Ollama involved.

Installed run configs (`strata models list`):

| Config | State |
|--------|-------|
| `qwen4-35b-a3b-gsq-rco-iq3_xxs` | present — the compact/quantized build used for daily agent work |
| `qwen4-35b-a3b-balanced` | present — higher-quality alternative config |

Useful Strata subcommands for this setup:

```powershell
strata doctor          # read-only check of engine components
strata models list     # installed local model run configs
strata models inspect  # inspect a run config and its components
strata bench           # explicit serving benchmark with JSON evidence
strata engine          # engine tuning and component actions
strata tune            # tuning presets
strata topo            # measured GPU topology (PCIe, peer-to-peer)
```

The Qwen4-35B-A3B model is a mixture-of-experts (~3B active parameters),
which is why it is practical on this CPU-only machine — see hardware.md.

## Setup 2 — Strata + Ollama for vision work

Ollama runs the vision models; Strata consumes them through an
OpenAI-compatible provider entry (`%USERPROFILE%\.strata\data\model-providers.json`):

```json
{
  "kind": "custom",
  "name": "qwen2.5vl 7b",
  "baseUrl": "http://localhost:11434/v1",
  "protocol": "openai-chat",
  "models": [{ "id": "qwen2.5vl:7b", "vision": true }]
}
```

So in a Strata session, image-based tasks can be routed to the local vision
model while text/reasoning stays on the native Qwen engine. Details and usage
patterns live in [ollama-vision.md](ollama-vision.md).

## Configuration notes

- **Approval policy:** `never` (user directive, 2026-12-28) — the agent runs
  commands without confirmation prompts. On a trusted machine only.
- Workspace is the working directory for agent sessions; project notes go in
  `project.md` at the workspace root and are never committed to git.
- Skills available: `hardware-report`, `code-review`, `commit-messages`.

## Verified

- `strata --version` → 0.2.47 (build 0.1.99); `strata doctor` → components ok
- Saved profiles: `app-1`, `launch-balanced-128k`, `launch-gsq-rco-iq3_xxs-128k`
  (bench uses the saved profiles, NOT the run-config names — exit 5 otherwise)
- `strata models list` → both Qwen4-35B-A3B configs present
- `gh auth status` → logged in as **dherman516** (scopes include delete_repo)
- Ollama 0.40.26 serving at localhost:11434 with qwen2.5vl:7b + llama3.2-vision