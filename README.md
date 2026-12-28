# Local LLM Lab

Personal project for running and tuning local LLMs on my desktop, using
**Strata** as the agent workspace and **Ollama** as the inference engine.

## What's here

| Doc | Contents |
|-----|----------|
| [docs/hardware.md](docs/hardware.md) | My machine: CPU, GPU, RAM, disk — and what it can run |
| [docs/setup-strata.md](docs/setup-strata.md) | How Strata was installed and configured on this box |
| [docs/tuning.md](docs/tuning.md) | Runtime tuning: threads, context, memory, what helped |
| [docs/ollama-vision.md](docs/ollama-vision.md) | Using Ollama with image-based (vision) LLMs |

## Goal

Get reasoning ("thinking") model output to a comfortable **>50–60 tokens/sec**
on this hardware. Every speed-up idea is tracked as a GitHub issue with a
concrete validation metric. See the [open issues](../../issues) for the
experiment queue.

## Current state (as of 2026-12-28)

- Ollama 0.40.26, vision models pulled: `qwen2.5vl:7b`, `llama3.2-vision`
- CPU-only inference today (AMD RX 6650 XT GPU acceleration not yet working — see issues)
- Next step: baseline benchmark, then work the issue queue one at a time

## Workflow

Each issue: branch → work → benchmark with the issue's metric → commit with
results in the commit message → PR → self-merge → close issue → next.