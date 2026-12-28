# Tuning

Runtime tuning notes for both setups on this machine. Entries are added as
experiments land; each links to the issue that produced it.

- **Setup 1 (Strata native Qwen4-35B-A3B):** tune with `strata engine`,
  `strata tune`, `strata bench` (bench writes local JSON evidence).
- **Setup 2 (Ollama vision):** tune via Ollama env vars / model options
  (`num_thread`, `num_ctx`, KV cache, quantization).

## Baseline (before tuning)

- Setup 1: Qwen4-35B-A3B, gsq-rco-iq3_xxs config, Strata engine defaults
- Setup 2: Ollama 0.40.26, qwen2.5vl:7b and llama3.2-vision on disk, defaults
- No `num_thread`, `num_ctx`, or quantization overrides applied yet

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
| — | — | pending first benchmark | — | — | — |

## How we measure

- Setup 1: `strata bench` (JSON evidence) + `--verbose` eval rates
- Setup 2: `ollama run <model> --verbose` and `llama-bench` for controlled runs
- Each tuning change is recorded above with before/after tok/s

> This table only gets rows after a measured benchmark. No claims without
> numbers — that's the rule this project tracks in its issues.