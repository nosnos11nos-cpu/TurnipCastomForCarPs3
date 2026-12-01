# CAR Turnip 0.1 — Stage 1 CI

Target: POCO F6 / Adreno 735 / Android 14 ARM64 / CAR Mobile.

Baseline uses Mesa 5ac41be6777ce7106645d83c08a3f65b54e43d16; compare with e9a83d530cce5505c605d906477753021ef4a368. NDK r29, API 34, 3 build jobs, ccache. No GPU parameter, IR3, GMEM, synchronization or feature-flag changes. Exact KIMCHI R8 patches not recovered. Original R8 ZIP is retained locally, not redistributed here.

- Build and static packaging scripts: committed.
- GitHub Actions compilation: run #1 failed at missing glslangValidator (fixed in 7ead58b); run #2 reached native Turnip C++ compilation but failed on Clang list-initialization narrowing. Run #3 uses -Wno-error=c++11-narrowing (34f1eb2), preserving warnings and source field widths. This is a build compatibility workaround, not a GPU optimization; narrowing warnings need review and runtime testing. No successful driver yet.
- Run #3: 888/888 Ninja targets compiled and linked; package gate rejected the build-tree ELF RUNPATH. Run #4 uses Meson staged installation and verifies NEEDED entries did not change; the original strict packaging gates remain active (4b718cb). Run #3 did not produce an importable driver.
- Run #4: SUCCESS. All 888 Ninja tasks, Meson install, strict ELF gates and ZIP packaging passed. Build commit 4b718cb5bf059d5f342033ebd21230a238e8fbe0. Driver ZIP SHA-256: 43a7608dd6855d3bda66962ce595c7015632220ed06dd3ed7e0bce033025c6bc. Artifact: https://github.com/nosnos11nos-cpu/TurnipCastomForCarPs3/actions/runs/46643321368/artifacts/15487425235
- Runtime Vulkan capabilities, CTS and POCO F6 benchmarks: NOT RUN.
- Diagnostic integration: deferred until a successful baseline.
- No FPS or stability improvement claimed.

After a successful Actions run, download the CAR-Turnip-Baseline artifact and extract CAR_Turnip_0.1_Baseline.zip. Keep the original R8 for rollback. Static gates do not establish device compatibility.

Build command: bash tools/build.sh
Output: ~/car-turnip-work/out/

## Stage 2 — FrameGuard pipeline timing (0.2)

- Source patch applies to pinned Mesa base only; instruments individual graphics and compute pipeline creation. `CAR_FRAMEGUARD=1` before the first pipeline call enables monotonic CPU timing. Default off; log only calls >=8 ms, at most 128 messages per loaded driver instance, shared across threads and pipeline types.
- No changes to Vulkan results, feature bits, synchronization, shader generation or GMEM. This is diagnostic work, not a stall fix or measured optimization.
- CI will verify patch application, compile ARM64 and retain original packaging gates plus a diagnostic marker, patched source tree/archive and license notices. CI and physical tests pending at commit time.
- CacheFusion, TileSense, StateZero, MemoryFlow, ShaderDNA, ThermalBalance, RSX Direct: not implemented in this repository yet.

- Stage 2 run #5 SUCCESS: SHA-256 4114d9b4c52a2fe658e9e859b7140766f6b902234ac8c3e12a310931695edc97. https://github.com/nosnos11nos-cpu/TurnipCastomForCarPs3/actions/runs/46647065408

## Stage 3 — Adaptive experimental 0.3

FrameGuard: bounded CPU queue submission timing. CacheFusion: shared RAM cache fallback and bounded promotion using Mesa cache keys. TileSense: GMEM margin on high draw-count passes with history. StateZero: exact repeated vertex binding address/range skip; stride update retained. MemoryFlow: bounded adaptive internal pipeline slab. ShaderDNA: CSE/DCE before IR3 with separate physical cache UUID. ThermalBalance: startup disk cache worker budget based on caller-supplied thermal state, not continuous monitoring. RSX Direct: optional emulator-side header only; CAR Mobile integration not yet performed. All switches default off. No runtime tests, no FPS claims. CI pending.

Run #6 SUCCESS: 0.3 SHA-256 721c7e40036d09210bc5ae89a7bc3e09bf8284467fae4d34feebff10219f2326; artifact https://github.com/nosnos11nos-cpu/TurnipCastomForCarPs3/actions/runs/46648391516/artifacts/15488167607

## 0.4 Stability
User reports frequent freezes/stutter; game, version and trace not yet identified. Fix queue submit mutex leaks on error paths, return OOM on failed submit allocation, avoid KGSL infinite timeout overflow and out-of-bounds sync iterator access. Default enable bounded FrameGuard slow-call diagnostic (25ms, max 64 records per pipeline/queue/KGSL group); disable with CAR_FRAMEGUARD=0 before Vulkan. Other experiments remain off. CI pending. No claim these are the cause of observed freezes or that FPS improved.
