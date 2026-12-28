# Local LLM Lab

Personal project for running and tuning local LLMs on my desktop with two
complementary setups, both driven through **Strata**:

| # | Setup | Engine | Use |
|---|-------|--------|-----|
| 1 | **Strata native inference** | Strata's own engine serving Qwen4-35B-A3B | Main agent/text/reasoning work |
| 2 | **Strata + Ollama vision** | Ollama serving qwen2.5vl:7b via OpenAI-compatible API | Image-based work (screenshots, OCR, image QA) |

## Documents

| Doc | Contents |
|-----|----------|
| [docs/hardware.md](docs/hardware.md) | My machine: CPU, GPU, RAM, disk — and what it can run |
| [docs/setup-strata.md](docs/setup-strata.md) | Strata install, both setups, and how they connect |
| [docs/tuning.md](docs/tuning.md) | Runtime tuning: engine settings, threads, memory |
| [docs/ollama-vision.md](docs/ollama-vision.md) | Setup 2 in detail: Ollama vision models and API usage |

## Goal

Get reasoning ("thinking") output to a comfortable **>50–60 tokens/sec**.
Every speed-up idea is tracked as a GitHub issue with a concrete validation
metric — see the [open issues](../../issues) for the experiment queue.

## Workflow

Each issue: branch → work → benchmark with the issue's metric → commit with
results in the commit message → PR → self-merge → close issue → next.