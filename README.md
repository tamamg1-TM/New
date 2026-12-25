# Magic Notes
test
A SwiftUI notebook for handwriting, vector drawing, and voice — with Magic Summary, Q&A, translation, flashcards, tables, charts, and multi-destination save.

Open this folder in **Xcode 15+** on a Mac (iOS 17). The Windows machine cannot compile the iOS target; use the Cursor canvas prototype to explore the product interactively.

## Open in Xcode

1. Copy `MagicNotes/` to a Mac (or clone this folder).
2. Open `MagicNotes.xcodeproj`.
3. Select an iPad or iPhone simulator / device, then Run.
4. Apple Pencil: enable Scribble and PencilKit on a physical iPad.

## Capabilities

| Area | What ships | Notes |
| --- | --- | --- |
| Canvas | Blank / lined / grid / dotted paper, spacing + color, multi-page, PencilKit vectors, shape snap | Shape recognition runs on stroke lift |
| Magic | On-device Speech transcription, Magic Summary, Q&A, translation, flashcards | Heuristic Magic engine works offline; Speech needs a device |
| Export | PDF, plain text, flashcards as text | Share sheet |
| Data | Tables, 2D + 3D-style charts, CSV import/export, document scan | VisionKit on device; simulator uses a mock scan |
| Storage | Local files, iCloud Drive folder, Google Drive / OneDrive adapters | Cloud OAuth is stubbed pending client IDs |

## Permissions

Info.plist already declares microphone, speech recognition, and camera usage. Enable **iCloud Documents** on the App ID in the Developer portal before shipping iCloud sync.

## Architecture

- `AppModel` — notebooks, pages, paper, persistence (`Documents/MagicNotes`)
- `PencilCanvasView` — PencilKit + paper overlay
- `ShapeRecognizer` — circle, rectangle, line, arrow from stroke geometry
- `MagicEngine` — summary cards, extractive Q&A, glossary translation, flashcards
- `SpeechTranscriber` — `SFSpeechRecognizer` on device
- `StorageProvider` — Local, iCloud, Google Drive, OneDrive

You are building Magic Notes: a Swift note app whose magic understands writing, drawing, and recording on a freeform canvas. The machine is Windows, so ship a complete Swift/SwiftUI iOS project in the workspace PLUS an interactive Cursor Canvas prototype the user can open beside chat now.

## Workspace
- Project folder: c:\Users\user\Desktop\新增資料夾
- Existing files (inspect, do not blindly overwrite unless they are unused): add.htm, export default function App.md
- Canvas directory (write the .canvas.tsx HERE, not in the project): C:\Users\user\.cursor\projects\c-Users-user-Desktop\canvases\
- Canvas skill: C:\Users\user\.cursor\skills-cursor\canvas\SKILL.md
- Canvas SDK types: C:\Users\user\.cursor\skills-cursor\canvas\sdk\index.d.ts and sibling .d.ts files — READ THESE before writing the canvas. Import ONLY from `cursor/canvas`.

This task is internally parallelizable: you may split Swift app vs canvas prototype vs docs internally if useful, but you own the full end-to-end deliverable.

## Product: Magic Notes
Positioning: freeform canvas for brightest ideas; understands handwriting, drawing, and voice.

### Canvas and Layout
- Paper styles: blank, lined, grid, dotted
- Adjustable spacing and paper color
- Multi-page documents
- Vector graphics (strokes as vectors, not just raster)
- Shape recognition (Apple Pencil / stylus: circles, rectangles, arrows, lines)
- Freeform infinite-ish canvas with pan/zoom where it makes sense, plus page mode

### AI and Audio Transcription
- On-device voice transcription (Speech framework / SFSpeechRecognizer; mock gracefully when unavailable)
- Magic Summary cards
- Q&A over note content
- Multilingual translation
- Convert key points into flashcards
- Export as PDF or plain text

### Data and Collaboration
- Tables
- Dynamic / 3D charts
- CSV import/export
- Document scanning (VisionKit / VNDocumentCamera; mock on simulator/Windows docs)
- Sync: iCloud, local, Google Drive, OneDrive (architect real protocols; implement local + iCloud CloudKit stubs; Drive/OneDrive as provider adapters with clear TODOs for OAuth)

## Swift app requirements
Create a proper iOS SwiftUI project under the workspace, e.g. MagicNotes/ with:
- README with Xcode open instructions (iOS 17+, Apple Pencil notes)
- App entry, models, persistence (SwiftData or Codable + FileManager)
- Canvas engine: PencilKit + overlay for paper backgrounds; vector stroke model; shape recognition using PKDrawing analysis or a simple geometry recognizer
- Multi-page notebook model
- Paper settings UI (style, spacing, color)
- Recording + transcription service protocol with on-device implementation
- Magic Summary, Q&A, translation, flashcards as a Magic panel (use on-device NL if possible; otherwise a clean AIService protocol with a local heuristic fallback so the UI is fully usable without a backend)
- Tables, charts (Swift Charts + a 3D-ish SceneKit or Charts 3D-style visualization), CSV import/export
- Scanner flow
- Storage destinations: Local, iCloud, Google Drive, OneDrive
- Export PDF / TXT
- Polished, distinctive UI — not a default template. No gradients/emoji spam.
- Info.plist / entitlements comments for mic, speech, camera, iCloud
- Sample notebook so first launch is not empty

Do NOT create git commits unless asked.

## Cursor Canvas prototype (REQUIRED because user tagged @Canvas)
Write exactly one file:
C:\Users\user\.cursor\projects\c-Users-user-Desktop\canvases\magic-notes.canvas.tsx

Follow canvas skill strictly:
- Default-export one component
- Import only from cursor/canvas
- No fetch, no extra files
- No empty placeholder sections; seed with a rich demo notebook (handwriting-like notes, drawing, summary card, flashcards, table, chart, transcription)
- Interactive: paper style switcher (blank/lined/grid/dotted + spacing/color), multi-page, draw/write/record mock, Magic Summary / Q&A / translate / flashcards, table+chart, storage destination picker, export actions as UI
- Design: useHostTheme tokens only, no gradients, no emojis, no box-shadows, no rainbow cards
- After writing, treat Canvas TypeScript check in the write result as authoritative; fix type errors

## Return to parent
Summarize: files created, how to open the Swift project in Xcode, canvas path for linking, what is real vs stubbed (Drive/OneDrive OAuth, on-device Speech on Windows), and any limitations.
