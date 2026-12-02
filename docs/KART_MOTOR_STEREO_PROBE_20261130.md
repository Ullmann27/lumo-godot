# Rival stereo regression: complete the controller startup

The old probe created a fresh rival voice, advanced it once by 1/60 s, and then collected native PCM while feeding zero simulation time. The motor correctly preserved that startup state. The left sample therefore retained fade 0.233333/load 0.075; the right sample received the second positive step and retained fade 0.466667/load 0.15. These were different controller gains.

This test-only correction advances both positions through 60 positive controller steps, requires a completed startup fade and identical settled controller state, and explicitly checks zero-step invariance for the fresh voice and during both PCM windows. Playback positions continue naturally in the native mixer. Runtime gains, fades, gearbox behavior, the zero-step guard and every existing RMS, panning and headroom threshold are unchanged. The existing state regression already tests zero and negative delta in `kart_sample_motor_regression.gd`; the new snapshot includes those controller fields plus attack/clutch state.

Three real serial runs used the same immutable Godot 4.6.3 PCK from commit `bd7f66bcf20ebe05fcdadf5e751acaf7a90785cf`, SHA256 `a155e1b96061db709e8ec14d89d1129b23244b7084675eb3e881e311ffed52d4`:

| External probe | Engine exit | Left RMS | Right RMS | Result |
| --- | ---: | ---: | ---: | --- |
| Original behavior, added read-only metrics |1|0.000530265|0.001146082|Original stereo assertion fails |
| Exact correction in this commit |0|0.004309474|0.003762943|All original assertions and new state checks pass |
| Only settle-loop STEP replaced by 0.0 |1|0.000530733|0.000757104|Both complete-fade checks and original stereo assertion fail |

Each run used a fresh empty working directory and profile, Dummy audio, 60 FPS pacing and a 120 s timeout. Each admitted run had over 4.08 GB MemAvailable. No run timed out or leaked resources. An earlier blocked preflight executed no engine and is retained separately.

The [separate evidence branch](https://github.com/Ullmann27/lumo-godot/tree/checkpoint/lumo-motor-audio-evidence-20261130/docs/evidence/kart-motor-audio-20261130) preserves original logs, exact probes, results and losslessly compressed WAV files. These runs validate this test correction against the unchanged packed runtime; they are not a PCK export from the new source commit, Android acceptance, visual approval or complete dual-provider release.
