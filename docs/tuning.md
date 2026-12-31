# Tuning

Runtime tuning notes for both setups on this machine. Entries are added as
experiments land; each links to the issue that produced it.

- **Setup 1 (Strata native Qwen4-35B-A3B):** tune with `strata engine`,
  `strata tune`, `strata bench` (bench writes local JSON evidence).
- **Setup 2 (Ollama vision):** tune via Ollama env vars / model options
  (`num_thread`, `num_ctx`, KV cache, quantization).

## Baseline (measured 2026-12-30, run `bench/results/20261230-172958`, Strata 0.2.41)

**Setup 1 — Strata native, `launch-balanced-128k` (Qwen4-35B-A3B, standard-v1):**

| Metric | Median | Range (n=3) |
|--------|--------|-------------|
| decode_tps (short prompts) | 14.8 | 13.7–14.9 |
| decode_tps (4k prompts) | 15.7 | 13.8–16.1 |
| decode_tps (16k prompts) | 15.3 | 14.7–17.8 |
| prompt_tps (4k prompts) | 117.7 | 116.9–117.7 |
| prompt_tps (16k prompts) | 105.1 | 105.0–105.3 |
| decode_tps (sanity, ≤2048 tok) | 14.7–19.2 | — |

Quality gates: 10/12 passed (instruction 3/4, retrieval 3/4, tool_call 4/4).
Evidence: `bench-launch-balanced-128k.txt` and
`bench/results/2026-12-30-standard-rx-6650-xt-9f0fae06/results.json`.

**Setup 1 — `launch-gsq-rco-iq3_xxs-128k`: was BROKEN** on 0.2.41 — engine
component `strata-vision.exe` missing from the `0.1.83-hip-rdna2` package.
The 2026-12-30 Strata update (0.2.47 / build 0.1.99) replaced it with
`0.1.94-hip` and `0.1.99-hip` packages; re-benchmark after model downloads
finish to see if the compact config is restored.

**Setup 2 — Ollama 0.40.26, qwen2.5vl:7b (512 tokens × 3 repeats):**

| Threads | Mean tok/s | Spread | Placement |
|---------|-----------|--------|-----------|
| default | **54.89** | 0.0% | 100% GPU |
| t4 | 54.29 | 3.1% | 100% GPU |
| t8 | 54.28 | 3.2% | 100% GPU |
| t12 | 54.29 | 3.3% | 100% GPU |
| t16 | 54.28 | 3.3% | 100% GPU |

`ollama ps` reports **100% GPU** — the RX 6650 XT IS used by Ollama
(overturning the earlier "CPU-only" assumption). The 5.3 GB model fits the
8 GB card. llama3.2-vision still fails to load (issue #12).

## Principles for this machine

1. **Threads = physical cores (8), not logical (16).** On Ryzen 5700X,
   `num_thread=8` usually beats 16 for llama.cpp-family engines (SMT
   contention). To be validated by benchmark.
2. **MoE active parameters matter more than total size.** Qwen4-35B-A3B has
   ~3B active params per token — that's why it is practical here; tuning
   should respect the expert routing, not just layer counts.
3. **Keep the model fully in RAM.** 32 GB RAM fits these models; avoid
   disk-swap penalties.
4. **Quantization is the speed lever.** The iq3_xxs/gsq compact build trades
   quality for speed; the balanced config trades speed for quality. Measure
   both against the same prompts before picking a daily default.
5. **Context size costs memory and speed.** Use the smallest `num_ctx` that
   fits the task.

## Experiment log

| Date | Setup | Change | Model | Result | Verdict |
|------|-------|--------|-------|--------|---------|
| 2026-12-30 | 2 | baseline + thread sweep 0/4/8/12/16 | qwen2.5vl:7b | default 54.89 tok/s, flat across threads, 100% GPU | default threads win; sweep moot on GPU |
| 2026-12-30 | 1 | standard-v1 baseline | Qwen4-35B-A3B balanced | decode ~14.8–15.7 tok/s, prompt up to 117.7 | CPU baseline, ~3.5× below 50–60 target |
| 2026-12-30 | 1 | standard-v1 baseline | gsq-rco-iq3_xxs | engine component missing (strata-vision.exe) | blocked on 0.2.41; retest on 0.2.47 |
| 2026-12-30 | 2 | load test | llama3.2-vision | "unknown model architecture: mllama" | broken — issue #12 |
| 2026-12-30 | — | Strata updated 0.2.41 → 0.2.47 (build 0.1.99); new hip engine packages 0.1.94 + 0.1.99 | — | model downloads in progress | re-benchmark when settled |
| 2026-12-30 | 1 | all-profile run 21:24 (run `20261230-212420`) | Qwen4-35B-A3B balanced | exit 6 after 1.5 min: **fatal GPU error "layer 1 never rang (unspecified launch failure)"**; user observed RAM → ~0 during the run (23 GB model + 10.7 GB PLE experts + 128k ctx + kv-grow on 32 GB) | likely memory exhaustion, not a kernel bug — issue filed with small-context retest plan |
| 2026-12-30 | 1 | all-profile run 21:24 | glimmer-gsq-rco-iq3_s | full 22-stage suite in 128 min: decode 4.23 tok/s, prompt 11.4–12.4, 16k TTFT ~917 s, quality 11/12, status nonconforming (prompt-4k excluded by cache-reuse rule) | runs end-to-end but ~3.5× slower than CPU balanced; GPU shape not winning |
| 2026-12-30 | 1 | all-profile run 21:24 | gsq-rco-iq3_xxs | exit 6 in 4 s: profile pinned to stale 0.1.83 engine, strata-vision.exe removed | confirms issue #16 on 0.2.47; needs model setup re-run |
| 2026-12-31 | 1 | all-profile run 21:24 (cont.) | inkling-2-mini-sq-20 | decode ~0.30–0.37 tok/s, prompt 1.1–12.4, TTFT 38 s–1122 s; 16k stage timed out 3×; killed at stage 17/22 after ~5.7 h | not stuck — pathologically slow (19.4 GB weights vs 8 GB graphics memory); perf issue filed |

## Next candidates

- Fix the gsq profile by re-running model setup on 0.2.47 (issue #16) — its
  config still points at the removed 0.1.83 engine.
- Diagnose the balanced crash under memory pressure (RAM → ~0 observed):
  retest with small context / expert-cache off before assuming a gfx1032
  kernel bug (issue filed with the retest plan).
- Inkling-2-mini: find why decode sits at ~0.33 tok/s (weights far exceed the
  8 GB of graphics memory — likely streaming); test its native vision path (#13).
- `strata tune auto` — Strata's own bounded sweep (~20 min, saves a preset);
  the natural follow-up for the setup 1 CPU baseline (issues #3/#5).
- Identify which GPU backend Ollama uses for the RX 6650 XT (issue #2).
- Bench harness now caps each profile at 180 min (`-BenchTimeoutMin`) and kills
  the engine tree on timeout, so one slow model can't consume a whole night.

## How we measure

- Setup 1: `strata bench` (JSON evidence) + `--verbose` eval rates
- Setup 2: `ollama run <model> --verbose` and `llama-bench` for controlled runs
- Each tuning change is recorded above with before/after tok/s

> This table only gets rows after a measured benchmark. No claims without
> numbers — that's the rule this project tracks in its issues.