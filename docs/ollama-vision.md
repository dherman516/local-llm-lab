# Ollama with Image-Based (Vision) LLMs — Setup 2

**Setup 2** of this project: Strata handles text/reasoning with its native
Qwen engine (setup 1, see setup-strata.md); image-based work is routed to
Ollama's vision models through an OpenAI-compatible provider.

## How the two setups connect

Strata's provider config (`%USERPROFILE%\.strata\data\model-providers.json`)
registers Ollama as a custom provider:

- `baseUrl`: `http://localhost:11434/v1` (Ollama's OpenAI-compatible endpoint)
- `protocol`: `openai-chat`
- model: `qwen2.5vl:7b`, flagged `vision: true`

So any Strata tool/session that can pick a model can send image tasks to the
local vision model while keeping reasoning on the native engine. Both engines
can run at once — just watch RAM (32 GB total; Qwen4-35B-A3B + a 7B vision
model together is fine, but leave headroom).

## Using Ollama directly (outside Strata)

## Installed vision models

| Model | Size | Notes |
|-------|------|-------|
| `qwen2.5vl:7b` | 6.0 GB | Strong OCR + image QA, pulled 11 days ago |
| `llama3.2-vision:latest` | 6f2f975 (7.8 GB) | Llama 3.2 11B vision, pulled 11 days ago |

Pull more with:

```powershell
ollama pull qwen2.5vl:7b
ollama pull llama3.2-vision
```

## Basic usage

Single image question:

```powershell
ollama run qwen2.5vl:7b "Describe this image" "C:\path\to\photo.png"
```

Or via the API (recommended for scripts):

```powershell
$b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\to\photo.png"))
$body = @{
  model    = "qwen2.5vl:7b"
  prompt   = "What is in this screenshot? List any error messages."
  images   = @($b64)
  stream   = $false
} | ConvertTo-Json -Depth 5
Invoke-RestMethod -Uri http://localhost:11434/api/generate -Method Post -Body $body
```

The `images` field takes base64-encoded PNG/JPEG. Multiple images are
allowed (array of base64 strings).

## Practical tips for this hardware

- **Vision models are slower** than text-only ones: the image encoder adds
  prefill work. On CPU today, expect a longer first-token delay.
- **Downscale images before sending.** A 4000px photo wastes tokens; resize
  to ≤1280px on the long edge for most QA tasks (PowerShell + Windows
  Powershell Imaging, or any image tool).
- **OCR is the sweet spot** for `qwen2.5vl:7b` — screenshots, receipts,
  documents with text.
- **Prompt for structure** ("list errors", "answer as JSON") to keep output
  short — on CPU, output tokens dominate wall-clock time.

## API endpoint

Ollama serves at `http://localhost:11434` (same API shape as OpenAI's
`/v1/chat/completions` via `/api/chat`). Anything that speaks Ollama's API
can use these models locally.