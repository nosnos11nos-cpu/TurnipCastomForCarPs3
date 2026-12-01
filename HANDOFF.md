# CAR Turnip handoff

Baseline 0.1: Actions run 46643321368 passed; import candidate and SHA in PROGRESS.md. Keep it as rollback. Exact KIMCHI R8 patches not recovered. No physical device results.

Stage 2: FrameGuard source patch for pinned Mesa base. Existing Actions workflow remains cloud-only; push triggers build. Download CAR-Turnip-FrameGuard artifact only after successful gates; inner CAR_Turnip_0.2_FrameGuard.zip is the import file, retain license/source artifacts. Check SHA-256 sidecar. Build logs and patched source archive record provenance.

A/B: emulator must set CAR_FRAMEGUARD=1 (or unset/0 for control) in its process before first pipeline creation; restart app for each setting. Do not expect shell environment to propagate to Android app. Filter logcat for CAR-FrameGuard; elapsed_ns is CPU wall time, not GPU duration or FPS. Logs limited to first 128 slow pipelines. Confirm app can enable flag; measure cold/warm runs on POCO F6. Next: queue/present/wait timing, then CacheFusion based on measurements. No performance claims before device tests.

Stage 3: see PROGRESS.md; all seven driver switches default off, restart process for A/B. RSX Direct header integration/car_rsx_direct.h must be included and invoked by CAR Mobile before Vulkan initialization; it is not yet integrated in that repository. ThermalBalance is startup-only; dynamic adaptation remains future work. ShaderDNA uses NIR passes before IR3, not a new machine-code optimizer. Run #5 is known-good static baseline. 0.3 build pending; never substitute for 0.2 before gates and device validation.

0.4 diagnostic candidate: FrameGuard default on with 25ms threshold, other switches remain off. Correctness fixes always enabled. Compare identical scene and settings against R8 and 0.3 cold/warm; capture CAR-FrameGuard logcat lines or emulator log if available. No root required. CI pending. Do not equate CPU sync wait duration with GPU frame time.
