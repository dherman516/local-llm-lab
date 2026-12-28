# Hardware

Machine measured 2026-12-28 (Windows 11 Pro, build 26300).
Applies to **both setups**: Strata's native inference engine (setup 1) and
Ollama's vision models (setup 2).

## Verdict

**Comfortable:** 1B–4B models fully in memory at good speed; 7B models at
Q4 quantization; 7B vision models for occasional image work.
**Tight:** 7B reasoning models — will work but slowly on CPU today.
**The real target:** small-activation MoE models. Qwen4-35B-A3B has ~3B
active parameters per token, which is why the 35B-class model is the
practical daily driver on this machine despite being far larger than 7B.

## CPU — AMD Ryzen 7 5700X

- 8 cores / 16 threads, 3.4 GHz base (boosts higher)
- This is the main workhorse today: all inference runs on CPU
- Good single-thread speed, decent AVX2 support
- Memory bandwidth is the binding constraint for CPU inference — quantization
  and KV-cache size matter more than raw core count
- **Threads:** 8 physical cores usually beats 16 logical threads for
  llama.cpp-family engines (SMT contention). Being swept in issue #3.

## GPU — AMD Radeon RX 6650 XT

- 8 GB GDDR6 (WMI under-reports it as ~4 GB)
- **The catch:** ROCm does not officially support gfx1032, so Ollama's
  Windows build falls back to CPU. Strata's engine likewise has no GPU path
  on this card today.
- Two possible unlocks, both tracked in issue #2:
  - ROCm override (`HSA_OVERRIDE_GFX_VERSION=10.3.0`, since gfx1030 is supported)
  - Vulkan backend, if the engine exposes one
- 8 GB VRAM is enough for the hot layers of the compact Qwen config with
  CPU offload of the rest — worth pursuing as the single biggest win.
- No NVIDIA card / no CUDA path available.

## Memory — 32 GB RAM

- 7B models at Q4/Q5 need ~4–6 GB; 13B Q4 needs ~8 GB
- Full model residency in RAM is achievable, so no disk-swap penalty
- Both engines can be resident at once (Qwen4-35B-A3B + a 7B vision model
  fits with headroom), but leave room for the OS and Strata itself

## Disk

- ~640 GB free of 930 GB — enough for a large model library
- Ollama models: `%USERPROFILE%\.ollama\models`
- Strata run configs: `%USERPROFILE%\.strata\models`

## What this means for model choice

| Class | Runs? | Notes |
|-------|-------|-------|
| Small-activation MoE (Qwen4-35B-A3B, ~3B active) | Yes | **Daily driver for setup 1** — size on disk is large, compute per token is small |
| Llama 3.2 3B, Qwen3 4B | Yes, fast | Best raw CPU speed candidates; good speculative-decoding drafts (issue #6) |
| 7B Q4_K_M (Llama, Qwen, DeepSeek-R1 distills) | Yes | ~10–20 tok/s on CPU today |
| 7B vision (qwen2.5vl:7b, llama3.2-vision) | Yes | Setup 2 — slow-ish but usable for image QA; prefill cost scales with image tokens (issue #8) |
| 13–14B Q4 | Tight | Fits RAM, slow |
| 30B+ dense MoE with many active params | Borderline | Fits in RAM but crawls without GPU acceleration |

## Quantization ladder (setup 1 configs)

| Config | Character |
|--------|-----------|
| `qwen4-35b-a3b-gsq-rco-iq3_xxs` | Compact, fastest — current daily config |
| `qwen4-35b-a3b-balanced` | Higher quality, slower |

Which one to keep as default is a measured decision, not an assumption —
`strata bench` runs on both in the harness (issue #1).