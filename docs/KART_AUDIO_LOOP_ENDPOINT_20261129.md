# Kart motor loop endpoint correction — 29 November 2026

## Observed failure

Android candidate `0.15.22+2105`, host `c7018edbc5c005593c3bfb7c31ed6d242c5d4922`,
native pin `43b0bd36abb80928d12a45c4042250af324e6c53`, failed the first live
Sonnenhafen race in [run 46285443178](https://github.com/Ullmann27/lumo-lernen/actions/runs/46285443178).
The native process stopped before the race clock advanced. The remaining
backup and update probes did not run. Candidate 2105 is not accepted.

Original Android evidence is
[artifact 15322305113](https://github.com/Ullmann27/lumo-lernen/actions/runs/46285443178/artifacts/15322305113).
The audio thread received SIGSEGV while reading a 16-bit sample at the first
byte after a 63600-frame mono PCM buffer. The exact binary and instruction
evidence are from
[run 46291143141](https://github.com/Ullmann27/lumo-lernen/actions/runs/46291143141),
[artifact 15322117032](https://github.com/Ullmann27/lumo-lernen/actions/runs/46291143141/artifacts/15322117032).
Its ELF build ID exactly matches the Android crash:
`c5d5c651d938761259626a64eb6fab037ffaa82b`.

The source APK SHA-256 is
`624ad13c08c2b93ef33ce585cc42d37a615a167110cfb3fbf60e722598b438a8`;
the extracted x86_64 Godot library SHA-256 is
`10c34d99e5a0e5bfa90f54c42d71b65c841596c4f5b9c6163c3cf0d63a4e45f5`.
The faulting instruction at relative PC `0x2cc30eb` is
`movswl 0x0(%r13,%rsi,2),%esi`.
The recorded sample index is 63600; the last stored sample index is 63599.
The resulting address equals the recorded fault address exactly.
Stripped-symbol output naming a nearby exported WebP symbol does not identify
the crashed function and is not used as a symbolic stack diagnosis.

## Correction

The Godot 4.6.3 forward WAV mixer can read the configured loop endpoint itself.
Runtime sample copies and all 50 PCM import sidecars therefore use the last
stored frame (`frame_count - 1`) as their endpoint. Tuning and electric blends
preserve the sample count and inherit this valid endpoint. The offline sample
builder now emits the same safe import setting.

All 50 WAV files, five music tracks, existing resource UIDs and source licenses
remain byte-identical. This is a sample-boundary correction; the engine version
and game content are retained.

## Regression coverage

The existing 302 motor, 228 music, 8+8 workshop and 7 Python checks remain required.
The new `kart_motor_loop_bounds.gd` exercises the native decoder across repeated
loop boundaries for both layers of all 24 chassis, all 8 engine options and all 8
exhaust options at three pitch rates. It validates stored-data bounds before
mixing and checks actual mixed PCM, rather than only calling the control model.
It is required both in the source-bound native fixture and in the exported PCK;
the Android host also runs it against the PCK from the actual APK.

The corrected candidate still requires its own successful native, package and
Android integration results. This note does not claim a physical listening test.

## Primary engine reference

[Godot 4.6.3 audio_stream_wav.cpp](https://github.com/godotengine/godot/blob/4.6.3-stable/scene/resources/audio_stream_wav.cpp)
contains the endpoint limit and forward sample decoding. The correction uses
an in-range endpoint and does not depend on an unmerged engine patch.
