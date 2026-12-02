# Actual Cinema material contract proof with feedback schema 2

The unchanged candidate test helper and unchanged runner/probe were actually executed with the exact Godot 4.6.3 binary. The final run passed all 24 real production designs, all 14 Meshy families and 42 installed Meshy shells. The previous blanket StandardMaterial assertion was reproduced as the expected RED case. All 11 targeted incorrect-material cases were rejected at their exact intended assertions. Product sources and imported buffers remained unchanged.

The first run used the existing deliberately limited 14-family fixture. Its 14 Meshy families completed, but the positive test then stopped at the missing kupferpfeil GLB. That run remains a failure and is preserved in the evidence archive. Ten additional unchanged authored GLBs and their import profiles were fetched from the exact 72cd124f37d7bca04bcb4d772718176cf0baacc2 commit, with all 20 Git blob IDs verified locally. They were added only to a separate temporary copy. Its actual import exited zero, had no engine errors, and preserved all 303 source files without additions or modifications. The exact same runner then completed successfully.

See actual-summary.json for the source and binary bindings, counters, individual rejection assertions and every archived file digest. actual-cinema-contract-evidence.zip contains the unmodified engine logs, both complete runner reports, executed probes, before/after source snapshots and fixture import evidence. Its ZIP CRC was checked locally. The scripts are already committed under the parent cinema_material_contract directory.

This is an actual focused material/runtime proof. It does not substitute for the full native workflows, new real-renderer images, exported PCK checks or Android APK acceptance.
