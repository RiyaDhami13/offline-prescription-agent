# Sudur Sathi — Offline Prescription Validation Agent

**Sudur Sathi** (*सुदूर साथी*) is an offline-first clinical prescription validation agent built in pure **Ruby 3.3** and powered by local **Ollama** models (`qwen2.5:3b`). Designed for low-connectivity clinics and pharmacies in Sudurpashchim Province, Nepal, it cross-references raw clinic notes against a local essential-medicine formulary, flags missing dosage or frequency instructions, and generates clear bilingual (**English + Nepali**) patient medication guides with zero cloud dependencies.

---

## Why Hybrid Deterministic + LLM Architecture?

Small local language models (1B–3B parameters) run reliably on consumer Windows/Linux laptops without GPUs, but relying purely on LLM text generation for medical instructions risks hallucinations, dropped Nepali Devanagari text, or guessed frequencies.

Sudur Sathi solves this by separating **agentic orchestration** from **deterministic clinical logic**:

```text
┌──────────────────────┐      Tool Call       ┌───────────────────────────────────┐
│  Ollama (qwen2.5:3b) │ ───────────────────► │  validate_prescription (Ruby)     │
│  Agent Loop & Skills │                      │  • Regex frequency/duration audit │
│  (steps/06_loop.rb)  │ ◄─────────────────── │  • Local formulary.json lookup    │
└──────────────────────┘   Verified Markdown  │  • Bilingual guide generator      │
                                              └─────────────────┬─────────────────┘
                                                                │
                                                                ▼
                                               workspace/patient_guide.md

                                               offline-prescription-agent/
├── steps/
│   ├── 01_ask.rb          # Local OpenAI-compatible HTTP client targeting Ollama
│   ├── 02_tools.rb        # Sandboxed workspace tools + validate_prescription engine
│   ├── 03_describe.rb     # System prompt & JSON Schema tool definitions
│   ├── 04_act.rb          # Tool dispatcher allowlist
│   ├── 05_guardrails.rb   # Workspace path sandboxing & shell command filters
│   ├── 06_loop.rb         # Bounded multi-step agent loop
│   └── 07_skills.rb       # Entry point loading clinical skill instructions
└── workspace/             # Auto-generated sandboxed runtime directory
    ├── data/formulary.json
    ├── prescription_raw.txt
    ├── skills/sudur-sathi-guide/SKILL.md
    └── patient_guide.md