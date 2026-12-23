# NOOP v13 — Raw Signal Lab module spec

Status: proposal, 24 Dec 2026. Target hardware: WHOOP 5.0 (no ECG/BP).
Base: NOOP v12.1.0 + Duo/iOS 27 patch.

## 1. Objective

Expose the physiology underneath NOOP's scores: raw and derived signal
quality, artefact handling, advanced HRV, and guided measurement protocols —
with every number traceable to the beats it came from. WHOOP's app shows
scores; Raw Signal Lab shows measurements and their trustworthiness.

Non-goals: medical diagnosis, AFib/ectopic classification claims, replacing
Charge/Effort/Rest scoring, cloud processing.

## 2. What already exists (build on, don't duplicate)

- `RhythmView` + Poincaré plot, `RhythmScreener`, `RhythmExport`
- `HRVAnalyzer` (RMSSD/SDNN/pNN50), `HRVFreqDomain` (Lomb-Scargle LF/HF,
  span-gated), `SpotHrvReading`, `ResonanceEngine`, `BreathPacer`
- `RawDataCollectorView`: bounded 100 Hz motion sessions, markers, export
- PPG waveform records decode (`PpgHr`, per-second HR + confidence)
- `CaptureCompleteness`, illness/circadian engines, LabBook

The Lab unifies these behind one screen and adds the missing layers:
signal quality, artefact annotation, nonlinear HRV, protocols, export.

## 3. Inputs and honesty gates

| Input | 5.0 status | Lab behaviour |
|---|---|---|
| Live HR + R-R intervals | Reliable | Full analytics |
| PPG waveform records | Partial (v26 records) | Waveform view + perfusion/quality where present; explicit "not recorded" gaps |
| Motion 100 Hz | Raw collector sessions | Artefact correlation, movement annotation |
| Skin temperature | Firmware-dependent | Show only when decoded; never interpolated silently |
| SpO2 / overnight respiration | Not yet recoverable | Module slot reserved; UI states unavailable, no placeholder numbers |

Every metric carries: value, unit, window, beat count, artefact %, quality
grade (A/B/C/reject), algorithm version. Below gate thresholds the metric
is nil with a stated reason — never a plausible-looking fabrication.

## 4. Analytics engines (StrandAnalytics, pure, Kotlin-mirrored)

New pure engines, each with golden tests:

1. `SignalQualityEngine` — per-window quality from R-R plausibility,
   PPG confidence, motion energy; outputs grade + reasons.
2. `ArtefactAnnotator` — ectopic-like beats, dropped beats, motion bursts;
   annotates, never deletes; all downstream metrics report with/without.
3. `NonlinearHRV` — DFA alpha1 (short-term), sample entropy, Poincaré
   SD1/SD2 (exists in view; move to engine), deceleration capacity.
4. `PerfusionEngine` — PPG AC/DC ratio, pulse amplitude variability,
   waveform morphology features where waveform records exist.
5. `ProtocolEngine` — guided session state machines (section 5) with
   phase markers written into the timeline.

Existing engines reused unchanged: HRVAnalyzer, HRVFreqDomain,
ResonanceEngine, RhythmScreener.

## 5. Guided protocols

| Protocol | Duration | Output |
|---|---|---|
| Resting baseline | 5 min seated | Task Force HRV set, quality grade, baseline comparison |
| Orthostatic | 2 min lying + 3 min standing | HR rise, 30:15 ratio, HRV suppression/recovery |
| Resonance breathing | 6 min paced sweep | Resonance frequency, LF power peak (extends ResonanceEngine) |
| Exercise DFA threshold | Ramp workout | DFA-alpha1 vs HR curve, estimated aerobic threshold crossing |
| Sleep onset | Passive, nightly | HR/HRV/temp descent curves, sleep latency estimate |

Haptic pacing via strap buzz where bonded; visual fallback otherwise.
Each protocol result is a dated, exportable record, not a transient screen.

## 6. UI

One Lab screen, three sections:

- **Signal** — live waveform/tachogram, quality grade, artefact markers,
  perfusion readout; Duo book pose: waveform one side, metrics the other.
- **Protocols** — run/review guided sessions, trend results over time.
- **Export** — session/window export (CSV + JSON manifest with algorithm
  versions, quality metadata); share sheet; no account, no cloud.

Design: existing StrandDesign tokens, ScreenScaffold, DuoAdaptiveLayout.
No new visual language.

## 7. Storage

WhoopStore additions (migration, additive only):

- `signal_sessions` (protocol, start/end, quality summary, algorithm ver)
- `signal_annotations` (session, timestamp, kind, confidence)
- Derived metrics cached with algorithm version; raw beats remain source
  of truth and are never mutated by annotation.

## 8. Validation

- Golden R-R datasets with known RMSSD/SDNN/LF/HF/DFA values; tolerance
  pinned in tests; Kotlin twin must match bit-for-bit on shared fixtures.
- Artefact annotator scored against hand-labelled sessions (precision/
  recall reported, not hidden).
- Quality gate test: synthetic motion-corrupted windows must grade C/reject.
- Device test matrix: resting, orthostatic, workout ramp, overnight.

## 9. Milestones

- M1: SignalQualityEngine + ArtefactAnnotator + Lab Signal section.
- M2: NonlinearHRV + resting/orthostatic protocols + export.
- M3: Perfusion/waveform view + DFA threshold protocol.
- M4 (decode-dependent): SpO2/respiration slot activation.

## 10. Risks

- PPG waveform coverage varies by firmware — UI must degrade honestly.
- Nonlinear HRV on short/artefact-heavy windows misleads — span/quality
  gates are mandatory, mirroring HRVFreqDomain's existing gates.
- Medical-adjacent claims: copy stays measurement-only, with the existing
  Rhythm disclaimer pattern.
