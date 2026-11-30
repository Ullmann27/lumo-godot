# Learning scene: deferred layout after exit

Status: implemented and source-reviewed; execution of the repaired candidate is pending CI.

## Observed failure

Native commit 9b6aa0a68200891326888cd5f17ea4dcf855e4f9 failed the existing Mobile Safe Area regression in workflow run 46310676466, job 141496118459. Godot 4.6.3 reported a null get_visible_rect call in learning_world_next.gd, _update_director_view, reached from _layout. The runner detected the engine error, terminated the process, and correctly rejected the missing completion marker. This is a real failing execution, not a guessed lifecycle issue.

The test keeps the actual learning scene object alive after remove_child so already deferred layout work can execute. The base learning layout clears its pending flag and returns when outside the SceneTree. Calling that base method does not automatically return from the NextGen override. The override continued into its director update, whose child-instance checks still passed although get_viewport() was now null.

## Repair

The NextGen layout still calls its base first, preserving retirement of the base pending flag. It then checks scene-tree membership and the required camera/header/footer before performing any additional layout. The independently callable director-view update also rejects a detached scene or missing camera.

Task rules, learning state, audio ownership, director behavior, scene routes, input callbacks and Safe Area geometry are unchanged. The change prevents departed scenes from running viewport-dependent layout.

## Regression

The existing production-scene test now confirms the active director has the real lesson camera and measured free screen region. It queues layout through the production _queue_layout path while attached and verifies that work is pending before removal. After actual remove_child it checks that the retained object has no Viewport and that its real size_changed subscription was disconnected. It then allows the original deferred layout, queue callback, an explicit deferred director update and the existing Safe Area signal to run.

After those callbacks, the base pending flag must be cleared and the retired camera/view must remain unchanged. Seven assertions and one evidence event were added. Every existing Safe Area control, cutout, teardown and Kart minimap assertion remains in place.

The executor was unavailable when this repair was prepared, so no successful post-patch Godot run is claimed. The existing CI Mobile Safe Area gate must execute this exact remote candidate before acceptance.
