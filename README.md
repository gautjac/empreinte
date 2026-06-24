# Empreinte

**Un palais des mesures.** / *A memory palace for dimensions.*

Empreinte is a native iOS app that measures real distances in augmented reality
and — its signature — **pins those measurements in 3D space so they persist.**
Point your iPhone at a room, tap point A then point B, and Empreinte traces the
distance in centimetres and inches. Save the space. Walk back weeks later,
reopen it, and the app relocalizes against the room's saved `ARWorldMap`: every
past measurement floats exactly where you left it.

Killer for renos, moves, and fitting furniture.

---

## The signature: persistence + relocalization

This is the whole point of Empreinte and what separates it from a one-shot AR
ruler:

1. Each **space** (*Lieu* — "Cuisine", "Salon") owns a saved ARKit `ARWorldMap`
   plus the metadata for its measurements.
2. When you measure, every segment is bound to an `ARAnchor` so it lives inside
   the world map's coordinate frame.
3. On save, the world map is archived to disk (`NSKeyedArchiver`) next to the
   measurement index.
4. On reopening, Empreinte loads the map, sets it as the session's
   `initialWorldMap`, and runs relocalization. A calm status line walks you from
   **"Cherche tes repères…"** → **"Retrouvé!"**, then re-renders every saved
   measurement in place.

Everything is local. Nothing leaves the device.

## Features

- **Lieux (Spaces)** — create named spaces, see last-visited dates, a saved-map
  badge. List + create + rename + delete.
- **Measure in AR** — surveyor-style centre reticle; raycast taps land on
  detected planes (or estimated planes as a fallback). Blueprint line work:
  cyan cylinders, endpoint nodes, billboarded monospace distance chips.
- **Units** — cm/m ⇄ inches/feet toggle that re-labels live; storage is always
  metres, so toggling never mutates data.
- **Labels** — name any measurement ("écart frigo", "hauteur sous-plafond").
- **Manage** — per-space list of all measurements; tap to highlight in AR,
  rename, delete.
- **Export** — a space's relevé as Markdown or plain text, via the share sheet.
- **Onboarding** — light, skippable, FR-first, with the camera-permission
  rationale.
- **Design** — a surveyor's blueprint at night: near-black ink, cyan/indigo line
  work, monospace numerals, a fine grid motif. Respects Reduce Motion.

## Design identity

| Token | Value |
|-------|-------|
| Ink (base) | `#0B0E14` |
| Cyan (line work) | `#3ED5F3` |
| Indigo (accents) | `#737FFB` |
| Chalk (text) | `#ECF3FB` |
| Numerals | SF Mono |

## Architecture

```
Sources/
  EmpreinteApp.swift          App entry, onboarding gate, shared theme/store
  Design/Theme.swift          Blueprint palette, type ramp, grid + ink background
  Models/
    Loc.swift                 FR-first t(fr,en) helper
    Units.swift               MeasureUnit + DistanceFormatter (pure, tested)
    Models.swift              Measurement, Space, SIMD3<Float> Codable
    SpaceStore.swift          On-device JSON index + world-map file locations
    SpaceExport.swift         Markdown / plain-text relevé (pure, tested)
  AR/
    RelocalizationStatus.swift  Calm user-facing status states
    ARMeasureController.swift   ARKit session: raycast, render, anchor,
                                world-map save + relocalize (the signature)
  Views/
    OnboardingView.swift
    SpacesListView.swift
    SpaceDetailView.swift     Measurement management + export entry
    ARMeasureView.swift       Live AR screen + blueprint HUD
    ExportSheet.swift
    Components.swift          Blueprint UI atoms
Tests/EmpreinteTests.swift    Distance math, formatting, export, store round-trip
```

The `ARMeasureController` is the only ARKit-coupled type. It is written so the
project compiles on any SDK: where ARKit is unavailable it reports `.unavailable`
and the UI shows a graceful fallback, so the build stays green even on a
simulator that can't run world tracking.

## Build

Native house pattern — the Xcode project is generated from `project.yml` with
[XcodeGen](https://github.com/yonyz/XcodeGen) and is **not** checked in.

```bash
brew install xcodegen        # if needed
./gen.sh                     # generates Empreinte.xcodeproj
open Empreinte.xcodeproj     # then build/run on a device

# or from the CLI:
xcodebuild -project Empreinte.xcodeproj -scheme Empreinte \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build
xcodebuild -project Empreinte.xcodeproj -scheme Empreinte \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```

## Requirements

- iOS 17+, Swift 6
- An **ARKit-capable iPhone or iPad** to actually measure. ARKit world tracking
  cannot run in the simulator, so on the simulator the AR screen shows the
  "AR indisponible ici" fallback — by design. The rest of the app (spaces,
  management, export, onboarding) runs fully in the simulator.

---

*Part of Jac's Atelier. French-first, Québécois.*
