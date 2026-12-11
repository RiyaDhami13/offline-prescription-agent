

```markdown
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

```

* **Zero Cloud Egress:** All inference, formulary lookups, and file writes stay 100% local on disk.
* **Single-Turn Determinism:** `validate_prescription` parses prescription lines, checks frequency/duration rules, retrieves verified Nepali counseling notes from `data/formulary.json`, and writes `patient_guide.md` in one tool call—eliminating multi-turn RAM spikes on 8 GB laptops.
* **Human-in-the-Loop Safety:** Missing frequencies (e.g., an antibiotic prescribed without daily intervals) are explicitly flagged for pharmacist or clinician verification rather than inferred by the model.

---

## Repository Structure

```text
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

```

---

## Quickstart

### 1. Prerequisites

* **Ruby 3.3+** (standard library only—no external gems required)
* **Ollama** running locally with `qwen2.5:3b`:
```bash
ollama pull qwen2.5:3b
ollama serve

```



### 2. Run the Agent

```bash
git clone [https://github.com/RiyaDhami13/offline-prescription-agent.git](https://github.com/RiyaDhami13/offline-prescription-agent.git)
cd offline-prescription-agent

# Optional: override the default local model (defaults to qwen2.5:3b)
export LLM_MODEL="qwen2.5:3b"

ruby steps/07_skills.rb

```

### 3. Inspect the Output

```bash
cat workspace/patient_guide.md

```

*(Tip: Run `ollama stop qwen2.5:3b` after execution to immediately free ~2 GB of RAM on low-memory machines.)*

---

## Sample Input & Output

### Input (`workspace/prescription_raw.txt`)

```text
Patient: Hari Prasad (Age 48)
Rx:
1. Tab Paracetamol 500mg - SOS for fever
2. Cap Amox 500mg - 3 days
3. Jeevan Jal - as needed

```

### Generated Output (`workspace/patient_guide.md`)

```markdown
# Sudur Sathi — Patient Medication Guide

## Verified Medicines & Guidance
- **Paracetamol** (`Tab Paracetamol 500mg - SOS for fever`): Typical dose 500 mg. After food if stomach discomfort occurs. *Note:* Do not exceed 4000 mg in 24 hours; confirm exact interval with a clinician.
- **Amoxicillin** (`Cap Amox 500mg - 3 days`): Typical dose 500 mg. Can be taken with or without food. *Note:* Antibiotic course requires explicit frequency and duration from a prescriber.
- **ORS (Oral Rehydration Salts)** (`Jeevan Jal - as needed`): Typical dose 1 packet in 1 liter clean boiled & cooled water. Discard unused solution after 24 hours. *Note:* Sip frequently during loose stools/dehydration.

## Missing Details / Pharmacist Check Required
- **`Cap Amox 500mg - 3 days`** — Missing: **frequency/times per day** (Verify with pharmacist/doctor before taking).

## बिरामीको लागि नेपाली निर्देशन (Nepali Instructions)
- **Paracetamol**: दुखाइ वा ज्वरो कम गर्न प्रयोग हुने औषधि। मात्रा र समयबारे स्वास्थ्यकर्मीको सल्लाह लिनुहोस्।
- **Amoxicillin**: एन्टिबायोटिक औषधि। चिकित्सकले तोकेको समय र अवधि पूरा नगरी बीचमै नछोड्नुहोस्।
- **ORS (Oral Rehydration Salts)**: पखाला वा पानीको कमी हुँदा उमालेर सेलाएको सफा पानीमा घोलेर बिस्तारै पिउनुहोस्।

---
*Generated offline by Sudur Sathi Local Agent.*

```

---

## Clinical Safety Guardrails

| Risk Vector | Mitigation Strategy | Implementation |
| --- | --- | --- |
| **Guessed Dosing / Frequency** | Regex audit flags missing daily intervals or duration instead of letting the LLM infer them | `validate_prescription` (`steps/02_tools.rb`) |
| **Nepali Script Corruption** | Counseling instructions are stored in validated UTF-8 JSON and injected deterministically | `workspace/data/formulary.json` |
| **Unknown Medications** | Any drug not matched by generic name or alias is explicitly marked for pharmacist review | Formulary lookup fallback |
| **Filesystem / Shell Escape** | Tool execution is restricted to an allowlist inside `workspace/` with blocked destructive commands | `steps/04_act.rb`, `steps/05_guardrails.rb` |

---

## Hardware & Offline Footprint

* **RAM Usage:** ~2.0–2.5 GB active inference (`qwen2.5:3b` quantized), runnable on standard 8 GB RAM Windows/Linux laptops with no dedicated GPU.
* **Latency & Efficiency:** Single-tool-call execution eliminates multi-turn context bloat and prevents `write_file` truncation on small models.
* **Zero External Dependencies:** Uses only Ruby 3.3 standard library (`net/http`, `json`, `open3`, `fileutils`) and local Ollama HTTP endpoints (`localhost:11434`).

---

## Extending the Formulary

To add new essential medicines or local brand aliases, append an entry to `medicines` in `steps/02_tools.rb` (inside `reset_workspace`):

```json
{
  "name": "Cetirizine",
  "aliases": ["tab cetirizine", "cetrizine", "cetzine"],
  "typical_adult_dose": "10 mg",
  "max_daily_note": "Once daily; may cause mild drowsiness.",
  "food_guidance": "Can be taken with or without food",
  "nepali_note": "एलर्जी वा रुघाखोकी कम गर्न प्रयोग हुने औषधि। दिनको १ चक्की वा स्वास्थ्यकर्मीको सल्लाह अनुसार खानुहोस्।"
}

```

---

## Roadmap

* [ ] **Expanded Essential Formulary:** Add 15+ core medications from Nepal's National List of Essential Medicines (Cetirizine, Pantoprazole, Azithromycin, Albendazole, Ibuprofen).
* [ ] **Pediatric Safety Rules:** Parse patient age from prescription headers and flag weight-based dosing checks for patients under 12 years.
* [ ] **Automated Edge-Case Tests:** Add a Ruby test script validating multi-drug prescriptions, missing durations, and unrecognized entries.
* [ ] **Frontend Bridge:** Connect local validation output with the bilingual **Sudur Sathi** Next.js patient portal.

---

## Safety Disclaimer

Sudur Sathi is an educational and clinical decision-support prototype designed to detect incomplete prescription instructions and improve patient comprehension. It is **not** a substitute for licensed medical diagnosis or pharmacist dispensing review.

```

```

