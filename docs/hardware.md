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
- Main workhorse for setup 1 (Strata native): ~15 tok/s decode measured
- Good single-thread speed, decent AVX2 support
- Memory bandwidth is the binding constraint for CPU inference — quantization
  and KV-cache size matter more than raw core count
- **Threads:** 8 physical cores usually beats 16 logical threads for
  llama.cpp-family engines (SMT contention). Being swept in issue #3.

## GPU — AMD Radeon RX 6650 XT

- 8 GB GDDR6 (WMI under-reports it as ~4 GB)
- **Measured 2026-12-30: Ollama runs qwen2.5vl:7b at 100% GPU** (`ollama ps`
  confirms placement; 54.9 tok/s, 5.3 GB resident). The earlier "CPU-only"
  assumption was wrong — the backend Ollama uses for gfx1032 is unidentified
  (issue #2 tracks confirming it and whether it can be pushed further).
- Strata's engine ships **hip** packages (`0.1.94`, `0.1.99`), i.e. a ROCm/HIP
  build exists for RDNA2 — whether it actually uses this card is open (issue #2).
- 8 GB VRAM fits 7B-class models whole; 35B MoE would need layer offload.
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
| 7B vision (qwen2.5vl:7b, llama3.2-vision) | Yes | Setup 2 — qwen2.5vl:7b measured **54.9 tok/s at 100% GPU**; llama3.2-vision broken (issue #12); prefill scales with image tokens (issue #8) |
| 13–14B Q4 | Tight | Fits RAM, slow |
| 30B+ dense MoE with many active params | Borderline | Fits in RAM but crawls without GPU acceleration |

## Quantization ladder (setup 1 configs)

| Config | Character |
|--------|-----------|
| `qwen4-35b-a3b-gsq-rco-iq3_xxs` | Compact, fastest — current daily config |
| `qwen4-35b-a3b-balanced` | Higher quality, slower |

Which one to keep as default is a measured decision, not an assumption —
`strata bench` runs on both in the harness (issue #1).