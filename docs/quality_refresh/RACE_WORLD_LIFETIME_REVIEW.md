# Synchronous race-world replacement candidate

Base: `0648f414ea09ab36f0c028231a1edee4a6698cf2`. The sole product delta is in `kart_island.gd`, against the exact `ac861f036bef22d82da6973b327f19edfd7bce66` source. This is a separate review candidate, not a PR or release promotion.

## Observed boundary

The existing `_build_world` removes the old `ActiveRace`, queues its deletion, and immediately builds its replacement in the same synchronous call. Its production callers are `_begin_race`, `_resume_saved_race`, and `_rebuild_graphics`. The last caller immediately restores actual transforms, item state and recording state into the returned world. Introducing an uncoordinated `await` inside that boundary would break this contract.

The existing `_show_garage` already frees the race subtree synchronously after unbinding its external world owners. The garage's start signal is a different lifetime: it is emitted by `kart_spatial_menu._next`. Its existing `queue_free` path remains unchanged so the signal-emitting UI is not synchronously destroyed on its own stack.

## Narrow change

Before allocating a new `ActiveRace`, the candidate unbinds the darkride, audio ambience and HUD camera, stops the previous motors, removes the old race subtree from the tree and frees that subtree synchronously. Player and camera references remain valid during exit-tree callbacks. Existing DriveFx cleanup can therefore release claimed exhaust anchors and restore camera offsets. The owner then clears its old scene references before creating the replacement. Existing array resets, world construction, physics, rendering quality and synchronous state restoration retain their previous behavior.

The intended effect is to avoid retaining the entire previous race subtree during construction of the next one. The source change alone does not demonstrate a lower process RSS peak, a fixed memory leak, a successful long session or any device performance result. Rendering resources can be reclaimed on different boundaries than the scene nodes.

## Required actual regression

`scripts/tests/kart_race_world_lifetime_regression.gd` instantiates the real island scene with its real autoloads and assets. It creates an initial Apex world, invokes the actual restart owner, then invokes the actual graphics rebuild with a different explicit application/world profile. Physics ticking is disabled to isolate scene lifetime; this is not a complete driven race.

The test observes the new root's real tree-entry signal and requires the old root, player and camera to have been freed by then. It independently observes DriveFx exit-tree and requires the old camera/player to still be valid during cleanup, with external world bindings already cleared. It also checks the real new scene ownership, selected course, one attached ActiveRace, the original queued garage release, and the existing graphics-state restoration contract.

Node, orphan-node, resource and static-memory counters are recorded before replacement, at new-root entry, on synchronous return, after each of two process-frame boundaries and after final game release. On Linux, the original `/proc/self/status` RSS and process high-water mark are included. These are observations, not an invented memory acceptance threshold.

Use the existing strict probe wrapper, a fresh evidence/userdata directory, the exact verified 4.6.3 editor, and the fully imported candidate project:

```sh
XDG_DATA_HOME=/tmp/lumo-race-lifetime-proof/userdata \
python3 tools/run_godot_probe.py \
  --timeout 300 --required '[KartRaceLifetime] PASS' \
  --log /tmp/lumo-race-lifetime-proof/lifetime.log -- \
  /tmp/lumo-native-tools/Godot_v4.6.3-stable_linux.x86_64 \
  --headless --audio-driver Dummy --path /tmp/lumo-native-review \
  --script res://scripts/tests/kart_race_world_lifetime_regression.gd -- \
  --track=apex_lagune --graphics-profile=high --replacement-profile=medium \
  --output=/tmp/lumo-race-lifetime-proof/lifetime.json
```

The exact project SHA and source hashes must accompany the original log and JSON. On an unmodified base checkout, the same probe is expected to reject the queued old-root lifetime; do not relabel that as a candidate pass. A baseline/candidate memory comparison requires the same probe, engine, profiles and process conditions. Existing capture evidence is not such a controlled comparison.

## Current verification

The new test has passed a parser-only check under the exact official 4.6.3 executable in a tiny empty project. That check does not load or execute the island or its worlds. The actual candidate restart/graphics run remains pending. The original native `6c79b01` aggregate was interrupted with signal 9; its retained images and its actual Medium application / High world profile are historical partial evidence, not a result for this candidate.

## First actual run and focused follow-up

The original native run of `e774d531c406440caca6149e1e9be8f3831bfa50` completed with exit 1, 44 checks and one failed transform comparison. Its original report, wrapper summary and complete engine log are retained unchanged. The log SHA256 is `6a41b668af875528642f42ed901bad2311a3c839591ec336162c138c9d27afbe`. The run had no engine errors, took 9.243288148998545 seconds and reported peak RSS 624,592 KiB. All old-root/exit-callback ordering checks passed, with zero orphan nodes and 23 nodes after final game release. This is still a failed regression result.

The first test invoked `_rebuild_graphics` while the initial grid preview remained active because physics ticking had deliberately been disabled. The existing rebuild ends by calling `_pause`; an active preview makes that owner call `_end_preview` and `_roll_grid(1.0)`, intentionally placing the vehicles on the starting grid. The real graphics button is already inside the pause menu. The follow-up therefore invokes that same `_pause` owner before saving the graphics-rebuild comparison. It records both sides of the pause transition, local/global player matrices, grid target, gameplay pose and visual tilt fields. The unchanged transform-equality assertion still applies to the subsequent rebuild; no numeric tolerance or product transform code is changed. The actual follow-up run remains pending.

The first report's `process_memory.available=true` carried no numeric RSS fields. A separate tiny exact-4.6.3 API probe reproduced the reason: `get_file_as_string('/proc/self/status')` returned an empty string for procfs's zero-length stat, whereas streamed `get_line()` returned the real VmRSS and VmHWM lines. The follow-up uses that observed stream-reading path and marks availability only when both numeric measurements were actually read. The original incomplete counters are not rewritten.
