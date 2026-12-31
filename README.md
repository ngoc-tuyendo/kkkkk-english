# Speaking

An offline-first SwiftUI app (iOS & macOS) for daily English speaking reflex, thinking in English, and academic presentation/Q&A fluency.

Built around **3-layer chunking** (Fixed, Semi-fixed, and Core chunks) and **6 high-frequency core verbs** (`GET`, `TAKE`, `MAKE`, `HAVE`, `GO`, `COME`).

## Features

- **Spectrum** — 163 everyday chunks organized into 18 semantic lanes (`scale`, `contrast`, `perspective`) with cross-verb examples, trap notes, Vietnamese meanings, and mastery tracking.
- **Nuance Axes** — 12 progressive nuance tracks comparing closely related chunks along a shared everyday scenario so boundaries are easy to remember.
- **Studio** — Active-recall reflex practice with 2-Stop cross-verb links and 24 3-Stop everyday story chains, plus shuffle and filters.
- **Academic** — Presentation & Q&A playbook, 3-slot sentence composer (`Opener + Core + Closer`), timed Q&A drill, slide sprints, and a pinned talk cheat sheet.
- **Offline Audio & Persistence** — Native `AVSpeechSynthesizer` TTS (adjustable speed & voice), local progress persistence, JSON backup/restore, and extensible content packs.

## Project Structure

```text
.
├── ios/                 # Swift Package & Xcode project (SwiftUI app + SpeakingCore + tests)
│   └── Speaking/Resources/seed_data.json
├── knowledge/           # Core verb lists, 80/20 principles, and 3-layer chunking notes
├── guide/               # App specs, UI/UX guidelines, and JSON schema
└── scripts/             # macOS launcher and seed dataset validator
```

## Quick Start

### Run on macOS (Debug — fast, does not overwrite installed app)
```bash
./scripts/build_mac_app.sh --debug --open
```

### Install on macOS (Release — single app in `/Applications/Speaking.app`)
```bash
./scripts/build_mac_app.sh --install --open
```

### Open in Xcode (iOS / macOS)
Open `ios/Speaking.xcodeproj` in Xcode and run the `Speaking` scheme.

### Validate Dataset
```bash
python3 scripts/validate_seed.py
```

### Run Tests
```bash
cd ios && swift test
```

## Requirements

- macOS 14+ / iOS 17+
- Swift 6 / Xcode 16+ (or Apple Command Line Tools)
- Python 3 (for `scripts/validate_seed.py`)
