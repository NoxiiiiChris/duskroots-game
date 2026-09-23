# Duskroot animation production: session audit

Audit date: 2026-09-10. This is a historical evidence audit, not a fresh visual approval or permission to replace runtime assets.

## Sources and coverage

The sources are local Codex JSONL records. [session-sources.json](session-sources.json) records exact paths, SHA-256, byte/line counts, snapshot times and a read-after-hash stability check. [session-event-index.jsonl](session-event-index.jsonl) provides a chronological, content-free index of 2,033 message/tool/compaction records. [session-steps.json](session-steps.json) records classified production steps and precise source line ranges.

| Short source | Local session ID | Scope |
|---|---|---|
| W | `01a077d4-5f9a-7fd1-aa61-dcf0c2500b7e` | 6 September: original directional Walk import and rendering corrections, all 1,434 lines |
| P | `01a07c31-792d-7bd2-85c2-6c1c84b9f0bb` | 7 September: animation staging, failed approaches, generated pose references, all 1,226 lines |
| PS | `01a07d39-53d6-7170-8b16-e4fcec2fa484` | Related Sit/Sleep staging task, all 407 lines |
| PU | `01a07d39-9ddb-7e10-9156-3b091793d2e5` | Related upright staging task, all 336 lines |
| E | `01a0866f-afb8-75c3-b3be-44bb60331c87` | 9 September: corrected Idle capture and original editor Jump, all 545 lines |
| R | `01a0876a-355c-79e2-8349-fc1f8cf5dfba` | 9–10 September: prepared parts, accepted Breathing Idle, six animation families and v2–v5 corrections, all 3,686 lines |

The two original R task attachments (body-part restoration and Breathing Idle) were also read in full and hashed. Session identification used the actual Farming cwd, rigging assets, Desktop outputs and task text. All selected files were traversed chronologically from beginning to captured end, including user corrections; this audit does not rely only on search hits or final messages. Every user/assistant message and the complete tool-call sequence were reviewed. Large source/diagnostic outputs were inspected for the relevant implementation and failure evidence; embedded binary images were indexed, not all re-rendered or visually re-approved here. The present task's separate visual checks must identify the images actually viewed.

Important access limits: some historical subagent dispatch/message payloads in P are encrypted strings, so their plaintext is unavailable from these files. Related child records PS/PU supply part of that work directly. P ends while production work is still in progress; it contains no final consolidated acceptance. Other historical child sessions may contain additional asset-generation details. Their absence here is not presented as proof that no work occurred. A complete export with readable child messages and original generated-image provenance would be needed to remove that boundary. No unrelated private chat, raw transcript or credentials have been copied into this repository.

Snapshot discipline: files were captured into memory once, hashed and indexed from those bytes; the source file was then rehashed to detect a concurrent write. The private raw snapshot was not put in the repository. The source registry preserves the captured scope even if a live session later grows. Script hashes are current snapshot hashes and must not be mistaken for historical per-execution hashes unless reconstructed below. Active game assets were not modified by this audit.

## Evidence classes

- **A — direct evidence:** a user message, executed tool call/output, or presently hashed file. A statement made by an assistant is direct evidence *of that statement*, not proof that the visual result was accepted.
- **B — technical inference:** engineering conclusions drawn from A, explicitly marked as such.
- **C — new proposal:** safeguards introduced for the new skill system, never attributed to a historic session.

## Chronological production and corrections (A)

| Source lines | Production step and correction | Result and acceptance boundary |
|---|---|---|
| W:286–888 | Imported the supplied Idle directions and Walk sources. User specifically selected `Idle/animations/Walk/north/`; the other seven came from `Idle/animations/new generated` GIFs. Nine frames per direction. User then found playback too slow and figure too small; cadence and scale changed and transform breathing was added. | Source-preserving old Walk library, not the later eight-frame part-composed library. Historical test counts and render captures do not identify an explicit art acceptance for every direction. |
| W:895–1434 | Repeated user feedback about distortion, alignment and larger occlusion silhouette led to synchronized sprite/glow layers and unchanged base-sprite geometry. | Rendering defects must be distinguished from source-PNG defects. The former transform breathing is not the later accepted bitmap breathing workflow. |
| P:9–1020 | Multiple generated and deterministic Sit/Sleep pilots were rejected for identity drift, antialiasing, flattened or incoherent anatomy. Runtime gaps (showcase/reset/jump restart) were corrected. Existing nine-frame Walk remained unchanged. | Rejected staging remains negative evidence. The old 1,309 checks / 489 missing-asset failures are a historical state, not current project status. |
| P:1026–1226 | User changed the reasoning model; four batches actually invoked `image_gen__imagegen`. South Sit/Sleep concepts, remaining Sleep views, then remaining Sit views were made from actual direction images. | At P:1150 user accepted the Desktop images as **references**. This is pose/composition approval, not permission to import generated images without pixel QA. |
| PS:1–407; PU:1–336 | Separate deterministic staging: 128 Sit/Sleep frames and 192 upright frames. PU reports 885 technical checks, but rejects Run as accelerated Walk and Jump as midair walking/possible landing pop. | Technical success did not establish motion quality. PS's captured end still waits for independent visual feedback. |
| E:9–255 | Screenshot extraction initially covered only 0.0–0.7 seconds. User corrected the 2.5-second duration. A transparent Godot SubViewport subsequently exported **20 frames at 8 FPS**, shared 70×120 crop, full loop and endpoint check. | The first screenshot sheet is an incomplete timing example. The later export is a distinct corrected deliverable; eight FPS must not be confused with eight frames. |
| E:262–542 | Created `jump_south` in Godot editor: 0.6 seconds, non-looping, four poses at 0/.2/.4/.6, 21 tracks/84 keys. Body Y 2/−15/3/0 plus local part transforms; saved and previewed. | This is the designated movement reference. Its Body travel is not automatically appropriate inside PNGs when world physics already supplies travel. |
| R:9–197 | Registered Southwest/Southeast cutouts by exact matching pixel offsets. After user guidance, reduced reconstruction to torsi. Seven moderate compositing poses were checked. | Torso-only sufficiency applied only to those moderate poses. Two missing Southeast foot-edge pixels were explicitly left unchanged; this is not a full locomotion-ready limb certificate. |
| R:204–331 | Reconstructed Northwest/Northeast torsi, used North for ambiguous anatomy, removed a duplicated disconnected Northwest leg pixel; refined depth using existing palette. | Idle reconstructions matched references per historical tools; no live Smack Studio test. |
| R:338–367 | Consolidated 24 parts and metadata into `Duskroot_Rigging_Final`. Hash checks preceded user-authorized cleanup of separate exports and temporary folders. | Do not repeat the historical deletion instruction. |
| R:374–902 | Built five directions first, extended to eight by creating N/E/W masks from each original view. Corrected North hand/shoulder ownership, then West neck gap. Built frames independently; packed 8×1 sheets after reopening saved PNGs; browser single-view and synchronous loops. | At R:902 user explicitly says the Breathing Idle results meet their quality requirements. This is the strongest animation-quality reference in this history. |
| R:902–1879 | Seven independent clips (fight split left/right) yielded 448 frames. Godot reference was replayed in an isolated lab. Camera-far arms needed completion and continuous deformation. | User at R:1879 still rejects side textures, feet, North punch direction, rigid jump head and rear artifacts. Earlier assistant success statements cannot overrule this criticism. |
| R:1879–2320 | `quality_v2`: completed lower-body parts, continuous leg deformation with rigid foot texture, fixed static torso-owned leg pixels and raster holes; corrected North elbow path/occlusion and jump head follow. | Tools show corrections and checks; later user still reports bad side feet. V2 is not globally approved. |
| R:2330–2924 | Explicit integration/backup/attack authorization. `quality_v3` repaired heel cut planes, integrated existing state system, fixed unreachable click branch, loaded per-frame durations and delayed landing until ground contact; added single-click alternating punches. | Integration was authorized. User at R:2924 nevertheless says side Walk remains unclean; technical/render passes were insufficient. |
| R:2924–3208 | `quality_v4`: diagnosed a vertical source split that assigned portions of the same visible foot to both leg layers. Rebuilt near/far legs along actual occlusion boundary. Near soles 26 pixels wide in each side reference, no whole-foot scaling; added 970 focused checks. | More specific source repair than V3 heel filling. No subsequent explicit user approval for each side clip. |
| R:3208–3686 | User requests full Jump/Sprint-Jump rebuild and complete far limbs. `quality_v5`: rigid torso texture, parented joints, controlled head shift, fuller near/far limb material. Versioned backup/import and graphical captures. | Historical outputs support 2,192 geometry/texture checks (R:3444), 272 graphical checks (R:3590) and complete suite success; final assistant reports 5,438 Godot/9 Python. No later user acceptance exists in captured R. V5 remains a candidate for current visual review. |

## Actual tools and settings (A)

**Part restoration and accepted Breathing Idle:** Python/Pillow, integer pixel operations, `ImageDraw` local polygons, inverse nearest-neighbour torso mapping, alpha compositing and independently constructed frames. No `image_gen__imagegen` invocation occurs in R's tool-call sequence. “GPT 2.0 Image” appears in task wording; it is not an identified model used by this pipeline. Smack Studio was a target rigging use case, not an executed validation application.

Breathing settings are directly recoverable: 256×256 RGBA, binary alpha, ground anchor `[128,192]`, last contact row 191, fixed rows `y >= 172`, eight frames at 300 ms (2.4 seconds), torso lift `[0,1,2,2,3,2,2,1]`, local expansion `[0,0,0,1,1,1,0,0]`, head lift `[0,0,0,1,1,1,0,0]`; camera-far diagonal arm follows differently. Five unique raster poses are legitimate within eight time samples. These dimensions and amplitudes are specific to this character, not universal tolerances.

The final historic builder is recovered in [recovered/build_breathing.historical.py](recovered/build_breathing.historical.py). Initial code R:433 and string revisions R:447/526/568/706 were reconstructed by an allowlisted AST interpreter supporting only literal strings, replacement, index and slices. **No historical shell command or generator was executed.** The accompanying [provenance.json](recovered/provenance.json) hashes every reconstruction stage. [recover_south_alignment.historical.py](recovered/recover_south_alignment.historical.py) preserves the initial R:411 alignment procedure. Both retain original hardcoded paths and are reference sources; a safe portable wrapper must control input/output before use. Syntax parsing is the only validation of these archival scripts in this audit.

**Later motion:** Pillow plus NumPy, `complete_arms.py`, `arm_mesh.py`, `leg_skin.py`, local reconstruction scripts, `build_motion.py`, `composition.json`, per-frame poses and saved isolated layers. V4 adds `rebuild_side_gait.py`/`verify_side_gait.py`; V5 adds `complete_far_limbs.py`, `jump_rebuild.py`, `verify_far_limbs_and_jumps.py`. All 82 currently preserved versioned Python files are hashed in the source registry. These hashes identify today's source snapshots, not immutable historical commits. No Git revision was available.

**Earlier pose generation:** P:1054/1078/1101/1163 call exactly `image_gen__imagegen({prompt, referenced_image_paths})`. Each invocation references actual direction PNGs and either the permitted Alex pose sheet or approved South Sit concept. Parameters contain no seed, model, quality, output-size or mask field. The 256×256/pivot/binary-alpha requirements are prompt text, not guaranteed tool settings. User selecting “GPT-6 Astra” does not identify the backend image model. Preserve generated concepts as pose references; generative reruns are not pixel-reproducible.

**Inspection and runtime:** `tools.view_image`, CUA browser screenshot/playback controls, local `http.server`, Godot editor/graphical test process, `test_motion_integration.gd`, `test_sprite_contract.gd`, `tools/check.py`. Godot in R identifies local 4.5.2. Browser localhost URLs from history may be stale and are not evidence of a current running viewer.

## Failed attempts and lessons (A → B)

- R:35/1062: system Python lacked NumPy. R:1066/1073 loaded and used bundled runtime. A script must check dependencies before creating output, not silently switch interpretation.
- R:62: temporary `inspect.py` shadowed Python's standard module and broke Pillow import; renamed `analyze_parts.py` at R:64. Avoid standard-library module names.
- R:436: initial breathing palette assertion failed; R:447 mapped nonreference hidden colors to the original palette. Preserve visible original pixels; do not treat arbitrary palette replacement as universally valid.
- R:732: preview palette overflow occurred; R:736 disabled antialiased preview-font rendering. The historical packaging retry also used `dirs_exist_ok=True`; this permissive overwrite is **not** the safe new export policy.
- R:983: duplicated Godot `lib` variable caused lab parse failure; subsequent corrections and actual screenshots matter more than an attempted launch.
- R:1337: West Sleep had four unique poses rather than a test's assumed five. This illustrates that unique-frame thresholds require a motion-specific justification; “more different frames” is not quality.
- R:1991/2055/2124: detached West Sprint-Jump component, West torso hole and Southwest leg hole were detected and locally corrected. Isolated layers revealed flaws hidden by compositing.
- R:2401/2987: connected components passed while a foot was still anatomically split. A heel fill addressed a symptom; source ownership along the actual occlusion line addressed the deeper cause.
- R:2584/2600/2639: integration test parse failure and five failing input tests preceded passing results. Keep failed attempts separate from final validation.
- R:3329/3343/3417: `main.tscn` hash changed concurrently; old Body was hidden. Historical author retained the change and recorded unknown provenance. A hash change does not authorize erasing another session's edit.
- V5's 97–107% near/far width ratios and 11/13 material-color counts are observations under that script's measurements. They are neither a calibrated universal threshold nor proof of aesthetic quality. New QA must use local-axis, phase- and perspective-comparable measurements plus visual review.

## Reference and approval conclusions

**A:** R:902 explicitly accepts prior Breathing Idle quality; R:451/902 designates editor Idle/Jump as a movement-quality reference. P:1150 accepts Desktop images as pose references. W:340 selects a particular North Walk source. R:2330 authorizes later game integration conditionally on successful quality checks. These have different scopes.

**B:** the accepted Breathing Idle bytes should be linked through its historical `_qa/checks.json`/manifest frame hashes before they become positive fixtures. An active V5 resource is not automatically a positive fixture. V1–V3 side gait, early North Fighting and older Jump are negative/candidate references with individual defect provenance. V4/V5 have correction evidence, but require current direction-specific review. The present user's preference for earlier backed-up Walking is binding reference-selection input; no exact earlier per-file quality approval is present in R, so avoid inventing one.

**C:** bind approvals to exact file hashes; separate design, texture, motion and registration references; keep known-negative fixtures; block automatic failures and unresolved visual review. Store new sources, masks, poses, script versions and test evidence before any promotion. Use the new skill system's canonical QA and integration gates; do not reuse permissive historical status strings as authorization.

## Remaining boundaries

Current per-direction visual quality is established by the new task's actual inspections, not this historical audit. Exact locomotion stride calibration to world speed was explicitly still unconfirmed at R:3683. Combat hit detection and damage were not implemented by that historical work. Generated hidden surfaces lack complete original drawings. The original temporary Idle builder was recovered from code text, not proven byte-identical against its deleted filesystem copy; a bounded deterministic rerun against historical output hashes can establish that stronger claim. Some encrypted child messages and the missing consolidated end of P require an explicit readable session export if full internal reconstruction is needed.
