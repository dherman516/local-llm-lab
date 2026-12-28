# Hardware

Machine measured 2026-12-28 (Windows 11 Pro, build 26300).

## Verdict

**Comfortable:** 1B–4B models fully in memory at good speed; 7B models at
Q4 quantization; 7B vision models for occasional image work.
**Tight:** 7B reasoning models — will work but slowly on CPU today.
**Will not fit well:** 13B+ dense models at usable speed; large mixture-of-
experts models will fit in 32 GB RAM but crawl without GPU acceleration.

## CPU — AMD Ryzen 7 5700X

- 8 cores / 16 threads, 3.4 GHz base (boosts higher)
- This is the main workhorse today: all inference runs on CPU
- Good single-thread speed, decent AVX2 support

## GPU — AMD Radeon RX 6650 XT

- 8 GB graphics memory (reported as ~4 GB by WMI; the card has 8 GB GDDR6)
- **The catch:** ROCm (AMD's GPU compute stack) does not officially support
  this card (gfx1032). Ollama's Windows build currently falls back to CPU.
  This is the single biggest speed bottleneck — GPU acceleration is the top
  issue in the tracker.
- No NVIDIA card / no CUDA path available.

## Memory — 32 GB RAM

- Plenty for 7B models at Q4/Q5 (~4–6 GB), and even 13B Q4 (~8 GB)
- Full model residency in RAM is achievable; no disk-swap penalty

## Disk

- ~640 GB free of 930 GB — enough for a large model library
- Models live in `%USERPROFILE%\.ollama\models`

## What this means for model choice

| Class | Runs? | Notes |
|-------|-------|-------|
| Llama 3.2 3B, Qwen3 4B | Yes, fast | Best CPU-only speed candidates |
| 7B Q4_K_M (Llama, Qwen, DeepSeek-R1 distills) | Yes | ~10–20 tok/s on CPU today |
| 7B vision (qwen2.5vl, llama3.2-vision) | Yes | Slow-ish but usable for image QA |
| 13–14B Q4 | Tight | Fits RAM, slow |
| 30B+ MoE (Qwen3-30B-A3B style) | Borderline | Fits in RAM but MoE CPU speed is poor without tuning |