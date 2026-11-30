# Original Root channels and integration review for 0281237f

This is a read-only source/channel supplement to the actual matched Root regression. The production correction is commit `0281237fa0a025ab855e4ccf6c465c582f9727ee`; its adapter bytes are unchanged from the successful 63-check run. This supplement changes no animation, model, test threshold or production source.

## Actual complete channel inspection

The stdlib reader was actually executed, exit 0, against the single preserved original `Lumo-Facial-Mobile.glb` file. Its 8,408,740 bytes matched SHA256 `e14aea79eb9918f5184c8ded64e8c1343bf71f553772a4f59298ada6862d9524` before decoding. No engine, Blender, checkout, source modification or replacement asset was involved.

The full recorded JSON has SHA256 `0415be4be7ca4e5deabcc164a0eb50bdc7b5d241901ebc15ec5b3c0ac83d7124`. The reader has SHA256 `f8ef53a81cd86b837bc273eb8f658009f3fb147760fca830371eab71dfc929f9`.

| Original clip | Root translation |
| --- | --- |
| kart_seated | STEP; two identical values |
| kart_jump | STEP; two identical values, exactly the same as kart_seated |
| kart_steer_left, kart_steer_right | STEP; two identical values, exactly the same as kart_seated |
| agree_nod, greeting_wave, point_portal | STEP; two identical values, exactly the same as kart_seated |
| celebrate | LINEAR; 61 keys; Y range 0.6541014313697815 to 0.6915388107299805 m |
| idle | LINEAR; 91 keys; Y range 0.6501234173774719 to 0.6580795645713806 m |

All seven constant channels have exactly `[0.0033203091006726027, 0.6541014313697815, 0.12285153567790985]`.

The correction also applies while airborne. This actual channel evidence establishes that the shipped `kart_jump` contains no animated Root translation to suppress. It does not establish the rest of the jump or body-clearance behavior; those remain full-runtime/geometry gates.

## Source, lifecycle and IK review

The production adapter diff adds 29 lines and removes one. It stores the actual initial seated Root pose translation, writes only that local translation after sampling and clears its two new cached fields at rebuild release. It does not change the original actor, animation resources, visual scale, physics, race completion signal, controller state, mesh, mechanical anchors or strict verifier.

The unchanged actor's animation-finished callback emits `behavior_finished` synchronously. The kart handler changes `current_behavior` to `kart_seated`, so the actor's subsequent generic idle fallback does not override that transition. On the same visual tick, the new restore follows `AnimationPlayer.advance` and precedes the existing leg and hand constraints. The existing `already_advanced` check remains unchanged; no extra clip advancement is added.

The cached value is a bone-local pose position, not a world coordinate or a new rest transform. The existing 1.15 uniform actor scale and the production seat's moving parent transform still apply normally. No additional scaling factor is introduced. The existing body-follow transform, foot constraints, supporting-hand solve and upper-body motion remain their original code paths.

Rebuild retains the existing detach/queued-free ownership sequence and clears the new cached bone index/position. If an actor lacks Root, binding fails; the actual vehicle caller frees the unsuccessful candidate. Existing pause and Reduced Motion state guards are unchanged.

The independent CI reviewer read the final test and adapter/actor lifecycle paths, then independently read the complete channel JSON. That review found no remaining critical source issue in this narrow Root-translation correction, including finish callback ordering, rest transition, IK ordering, rebuild ownership and scaling. This is a source review, not a new engine run or visual acceptance. The author separately checked the same source relationships.

## Remaining limits

The actual existing fixture proves Root anchoring, unchanged standalone original celebration, retained upper-body movement and supporting-hand contact. It does not measure upholstery contact, full pedal/skin geometry, tail/carbody clearance, all designs, raster appearance or both provider gates.

The kart pose output changes by removing the standalone Root lift. Earlier pose-derived geometric candidates must be recaptured and rechecked against the unchanged strict geometry/contact/visual criteria. No previously rejected seat model becomes acceptable because of this adapter correction. Future model/clip changes require renewed channel and runtime validation; the fixture currently pins the actual original model bytes.
