# Initial integration pass: verified repairs and remaining gates

This is a working checkpoint of the first pass, not a zero-defect acceptance.
The three additional passes requested by Heinz begin after the complete candidate first passes its required gates.

## Changes integrated here

- Incorporates the inclusive WAV-loop endpoint repair from native audio revision b28667005e1db285c69b4142565b11c23b86ad12 and adds its actual native/packed mixer test to the audio gate.
- Tiefenrausch now uses different existing, licensed music masters outside and inside the cavern. The portal transition uses real blended lighting state with hysteresis and preserves musical position. Pause/focus gates also freeze an in-progress music crossfade.
- Replaces the oversized world-space shark warning with a compact two-line roadside board. Its complete panel and actual glyph geometry remain outside the driving deck. Shark timing, contact volumes and physical movement are unchanged.
- Brings the fleet brake-material authority correction forward while preserving the frame-time argument in the actual driver update. A mistaken argument at initial binding was caught by a fresh engine parse and corrected before this checkpoint.
- Incorporates the expanded record revisions and captured-session guards. The recovery summary explicitly distinguishes fresh observed results from raw files lost in the executor reset.
- Adds real selection assertions and two alternative kart/difficulty/seed replays to the existing reference-course job. Headless capture reports only screenshots actually saved.
- Preserves the original corrupt-save byte fixture using byte writes, avoiding a NUL escape being rewritten by the script parser.
- Incorporates workflow source-integrity evidence and the bounded, single-threaded lifecycle import correction.

## Fresh evidence

The actual Godot 4.6.3 production-audio fixture and its exported PCK both passed:

| Check | Observed result |
| --- | --- |
| Sample-file Python tests | 7 passed |
| Motor behavior | 302 checks passed |
| Music, all 20 race tracks and 3 adventure courses | 276 checks passed |
| Native WAV loops | 80 valid loops, 240 completed pitch runs, 720 observed wraps, 82,184 checks |
| Packed WAV loops | Same complete matrix passed |
| Source/import integrity | All 155 bound inputs unchanged |

Raw logs, exact engine version, source bindings and summary are in
`docs/quality_refresh/evidence/nullstand_audio_combined_20261129/`.
This proves the native mixer and resource packaging; it does not constitute Android-device or subjective listening approval.

The actual-world mesh/camera regression passed 66 checks. The Apex sign panel is
3.2 by 1.65 metres; its nearest edge is 8.40 metres from the centre of a 14-metre
road. Actual glyph bounds are at most 2.144 by 1.408 metres in the three measured
warning phases. All 39 existing mine-loop camera positions remain unobstructed.
This geometric result still requires the updated renderer capture to be inspected.

The restored initial full-race findings and the separately repeated 306 record
checks are documented with their evidence limits in
`docs/quality_refresh/evidence/nullstand_track_recovery_summary_20261129.json`.

## Still open

- Driver/body/tail clearance across the complete fleet: new derivative generators and stricter verifiers are candidates. No generated fleet asset is registered by this checkpoint.
- Complete native CI on this combined source, including the new alternate replays and visual inspection of its rendered shark warning.
- Final host pin, combined PCK/APK and Android emulator tour. The host checkpoint 57d98caeee6e7adfcd6554080929a9a4324ecd47 is preserved, with its 7 existing jobs and its explicit record of the interrupted Flutter compiler process.
- Three additional distinct sweeps after the first complete acceptance.

Production main is unchanged. Passing component checks do not close the remaining gates.

