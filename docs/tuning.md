# Tuning

Runtime tuning notes for Ollama / llama.cpp on this machine. Entries are
added as experiments land; each links to the issue that produced it.

## Baseline (before tuning)

- Engine: Ollama 0.40.26 on CPU (GPU acceleration not working — see tracker)
- Models on disk: `qwen2.5vl:7b` (6.0 GB), `llama3.2-vision` (7.8 GB)
- No `num_thread`, `num_ctx`, or quantization overrides applied yet — all defaults

## Principles for this machine

1. **Threads = physical cores (8), not logical (16).** On Ryzen 5700X,
   `num_thread=8` usually beats 16 for llama.cpp-family engines (SMT
   contention). To be validated by benchmark.
2. **Keep the model fully in RAM.** 32 GB RAM fits any Q4 model here;
   avoid disk streaming entirely.
3. **Quantization is the speed lever.** Q4_K_M ≈ 1.5–2× faster than F16 at
   near-identical quality for most tasks.
4. **Context size costs memory and speed.** Long `num_ctx` grows the KV
   cache; use the smallest context that fits the task.

## Experiment log

| Date | Change | Model | Result | Verdict |
|------|--------|-------|--------|---------|
| — | pending first benchmark | — | — | — |

## How we measure

- `ollama run <model> --verbose` → reports eval rate (tokens/sec)
- `llama-bench` (bundled with Ollama's llama.cpp) for controlled runs
- Each tuning change is recorded above with before/after tok/s

> This table only gets rows after a measured benchmark. No claims without
> numbers — that's the rule this project tracks in its issues.