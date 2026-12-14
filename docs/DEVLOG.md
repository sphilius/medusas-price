# Medusa's Price devlog

The record of truth for design choices, newest first. Statuses: Made / Changed / Removed / Revisited / Parked / Archived / Proposed.

## At a glance

| ID | Date | Choice | Status |
|---|---|---|---|
| D-020 | 2026-12-13 | Fair fight (step B): readable archers that respect cover, checkpoint braziers, a gentler level 1, statue gates with gate keepers, hints follow touch or keys | Made |
| D-019 | 2026-12-13 | Phone layout (step A6): keep_height stretch, ScreenFit autoload, safe areas, bigger touch buttons and closer camera on phones; Android preset at 2.0.0 | Made |
| D-018 | 2026-12-11 | Title menu (Continue, New Game, Settings) and ending back-to-title (step A5) | Made |
| D-017 | 2026-11-28 | Save and resume (step A4): one slot saved at each level start, ledger included; pause on focus loss; new runs reset the portrait | Made |
| D-016 | 2026-11-28 | Settings (step A3): hold or toggle gaze, two rebindable keys per action, music and effects volume, saved to user://settings.cfg | Made |
| D-015 | 2026-11-28 | v2 web build on GitHub Pages (gh-pages branch, tools/deploy_pages.ps1) | Made |
| D-014 | 2026-11-13 | Fonts: Caesar Dressing for short words, Alegreya Sans for long text and key-caps | Made |
| D-013 | 2026-11-12 | v2: words on screen. String table, UiText, worded hints, pause legend from live bindings, text audit, screenshot tool | Made |
| D-012 | 2026-11-12 | v2: aimed gaze (tilt up 55, down 30), Controls autoload, Z/X and gamepad bindings, touch drag-aim | Made |
| D-011 | 2026-11-12 | v2.0 is a separate release: text allowed, narrative prologue, Android first, AI voice, upgrades stay; webcam and live vase cut from Android | Made |
| D-010 | 2026-11-05 | One single-use pool per level; readable Perseus fight | Made |
| D-009 | 2026-11-05 | Whip kills (4-6 lashes), parry and snake finisher | Made |
| D-008 | 2026-11-05 | Full platformer kit and all three levels rebuilt as teach/test/twist rooms | Made |
| D-007 | 2026-11-05 | Terrain drawn as one grounded mass (texkit surface, edges, depth), camera zoom 1.5 | Made |
| D-006 | 2026-11-05 | Levels 2 and 3 built in the generator: statue-climb cliff, archers, mirror-bearers, plate door | Made |
| D-005 | 2026-11-05 | Run vase: full AI route + fallback; empty-reply bug fixed, live vases now pass | Made |
| D-004 | 2026-11-05 | One painted background layer per level (the `_px` paintings are opaque) | Proposed |
| D-003 | 2026-11-05 | Enemy sprites are scaled to fit their existing hitboxes | Made |
| D-002 | 2026-11-05 | Whip body uses 3 poses spread over the 8 whip frames | Made |
| D-001 | 2026-11-05 | Character art comes from `art/processed` (Nano Banana + art_cleanup), not SpriteCook | Made |

## D-020 · Fair fight (step B) · Made
Deaths should feel like the player's fault. Changes:
- **Archers:** draw 0.5 -> 0.9 s with a gold glint that grows (0.5x to 2.2x) and shines fully for the last 0.2 s; arrows 700 -> 560 px/s; range 9 -> 8 BL; each draw picks an aim error of up to 0.35 BL from a seeded generator (repeatable, not perfect). Before loosing he traces the arc; if a wall or statue is on it he holds the draw instead, so a statue is real cover (arrows already stuck in statues; now he cannot lob over one).
- **Checkpoints:** a bronze brazier drawn from polygons (`scenes/props/checkpoint.tscn`). Touching it lights it and fires `Events.checkpoint_reached`: it becomes the death respawn (no heal) and enemies beaten before it stay beaten, like a pool. Level 1 has two (after the leaper's gap, top of the lift); levels 2 and 3 one each, about a third of the way in.
- **Level 1 ramp:** no archer before the pool (the column archer is gone, the shard is a calm climb), one leaper, the first archer stands behind a hoplite to petrify into cover and 9 BL from the pool, no archer at the top of the lift, and the mirror-bearer at the door is replaced by a statue gate.
- **Statue gates:** `Enemy.gate_keeper`. If a keeper is slain, his statue shattered or it falls into a pit (`Events.statue_fell`), the level brings him back after `GATE_KEEPER_RESPAWN_S` (4 s), and a checkpoint never makes him permanent, so a plate puzzle can never be lost. Level 1's door: plate at tile 190, a 7-tile gate at 199 (too far to hold, too tall to climb from a statue). Level 2's statue-climb hoplite and level 3's gate hoplite are keepers.
- **Hints:** `Controls.touch_mode` follows the last input (finger on, key or pad button off) and emits `touch_mode_changed`; key hints, the pause legend and the touch buttons all follow it, instead of deciding once at level load.
Checked in `sim_fair_fight` (29 checks) and `sim_archer_mirror` (fairness checks added).

## D-019 · Phone layout and Android preset (step A6) · Made
- **Stretch:** `display/window/stretch/aspect = keep_height`. The game is always 720 px tall; a phone wider than 16:9 shows more world to the sides (1560 px at 19.5:9) instead of black bars, and a 4:3 tablet keeps the full 1280 px with bands above and below. Level cameras already had side and bottom limits, and the backgrounds are screen-space, so no level changed.
- **ScreenFit autoload** (`autoload/screen_fit.gd`): `extra_width()`, `safe_margins()` (Android and iOS display safe area, in game px), `is_small_screen()` (a mobile screen under `SCREEN_SMALL_MAX_HEIGHT_IN` = 4 inches tall held sideways; browsers estimate from the pixel ratio), `touch_scale()`, `camera_zoom()` and a `changed` signal on window resize. Sims fake all of it through `force_size`, `force_margins`, `force_small`.
- **Follows the screen:** touch buttons pin to their bottom corners (the right cluster moves to the real right edge), step in past a notch, and grow by 1.25 on phones, spreading from their corner so they never overlap; the pause button hugs the real top-right corner and the pause menu centres; the portrait steps in past a left notch; title and ending cards centre the 1280 px painting with black bands; the vase centres. On phones the level camera zooms in a further 1.15x so sprites read bigger.
- **Android preset:** version 2.0.0 (code 2), arm64, landscape, immersive. No keystore in the repo: the release keystore path and passwords go in Godot's own `.godot/export_credentials.cfg` (git-ignored) when Sasha sets one up. A debug APK exports with the editor's debug keystore (58 MB).
- **Not done:** no launcher icon yet (Godot warns "No project icon specified"); the release keystore; the keyboard hint shown before the first touch on a phone (hints pick keyboard or touch words when the level loads).
- **Checks:** `sim_screen_fit` (16:9 positions, wide-screen shift, notch margins, phone-size growth with no overlap and nothing off screen, camera zoom, pause corner, centred title). The screenshot tool takes `--resolution` and `SHOT_TOUCH=1` for phone pictures.

## D-018 · Title menu and ending (step A5) · Made
- **Title card** (`scripts/flow_card.gd`, `title_menu` on `intro.tscn`): three worded buttons under the logo. **Continue** shows only when `SaveGame.has_save()`, sits on top and gets focus; it calls `GameFlow.continue_run()` (if the save turns out unreadable it falls back to New Game). **New Game** clears the save, then plays the story reel and level 1 as before. **Settings** opens the pause menu's settings screen over the title. "Press any key" is gone from the title; mouse, touch, arrows + Enter and a gamepad drive the buttons.
- **Ending card** (`ending` on `ending.tscn`): a "Back to title" button in the bottom-right corner, where the story reel's skip button sits; any press also goes back, and with no input it returns by itself after `Balance.ENDING_RETURN_S` (20 s). The end reel already had its skip button and the museum already moved on with any press.
- **UiText.menu_button()**: the settings screen's button look, shared so the title and ending match it. Layout numbers are `Balance.TITLE_*` and `ENDING_*`.
- **Checks:** `sim_title` (Continue only with a save and focused, Settings opens and closes, New Game clears the save and starts the reel once, ending button heads for the title, Continue restores portrait and ledger and heads for the saved level). The screenshot tool also saves `title.png`, `title_continue.png` and `ending.png`.

## D-017 · Save and resume (step A4) · Made
Two-term: **Prediction** a phone session that is interrupted resumes at the level the player was on, without replaying earlier levels. **Regularizer** a resume never lands in a state the level was not built for, and never hands out a free heal. **Heuristic (cut)** resuming mid-level at a pool.
- **SaveGame autoload** (`autoload/save_game.gd`, loads after PortraitState and RunLedger, before GameFlow): one slot in `user://save.cfg`, written by GameFlow on entering each of the four levels. It holds the level, the portrait as it was on entering (stage, cracks, ward rings) and the run ledger JSON with its clock, so the vase and the museum still show statues made before the break.
- **Resume** = `GameFlow.continue_run()`: restores portrait and ledger, then loads the saved level from its start. The title screen's Continue button calls it (step A5, D-018).
- **Why not save at pools:** the resume point is the level start, so a pool-time save would return a healed portrait with that level's pool unused again: a free heal for quitting.
- **Cleared** at the ending; the New Game button (A5) clears it too. A save from another format version, or a broken file, counts as no save.
- **Pause on focus loss:** the pause menu opens when the window or tab loses focus or the app goes to the background (`NOTIFICATION_APPLICATION_FOCUS_OUT`, `WM_WINDOW_FOCUS_OUT`, `APPLICATION_PAUSED`), inside the levels only.
- **v1 bug fixed:** `PortraitState.reset_run()` was never called, so quitting to the title (or finishing) and playing again started with the old cracks. The intro now resets the portrait along with the ledger.
- **Checks:** `sim_save` (round trip, clamping, bad files, GameFlow hooks, new-run reset, focus pause). Sims use a scratch file, never the player's save.

## D-016 · Settings (step A3) · Made
Opened from a new gear button in the pause menu (`scripts/settings_menu.gd`, built in code).
- **Settings autoload** (`autoload/settings.gd`, loads after Controls): `gaze_toggle`, `music_volume`, `sfx_volume`, and per action two keyboard keys. Saved to `user://settings.cfg` (IndexedDB on the web) half a second after the last change, and on closing the screen. Scenes under `res://tools/` (every sim) use the defaults and never read or write the file.
- **Toggle gaze:** `Controls.gaze_held()` replaces the raw input read in Player. In toggle mode one press starts the gaze and the next stops it; a lash, a hit, death, a new level or changing the setting ends it. On touch a tap toggles, but drag-aim still needs the thumb down. The webcam stare also toggles in this mode (each wide-eyed moment is a press).
- **Rebinding:** two slots per action (main and alternate) for the eight game actions. A key already in use swaps with the slot's old key; a change that would leave an action with no key is refused with a note; Esc and P stay reserved for pausing. Gamepad and touch bindings are fixed. Level hints and the pause legend follow the live keys. The key grid is hidden while the touch buttons are in use.
- **Volume:** a new `Sfx` bus carries every effect (Fx players and the statue grind); Settings creates `Music` and `Sfx` at start-up. The pause menu's music button still mutes on top of the slider.
- **Touch legend words:** pause legend entries use `_TOUCH` variants on touch screens ("Sprint: double-tap and hold", "Aim: drag the eye up or down").
- **Checks:** `sim_settings` (toggle gaze, rebinding with swap, refusals and reset, buses, save and load through a scratch file, the screen's key capture and Esc). The screenshot tool now also saves `settings.png`.
- Not done: the title screen does not open Settings yet (step A5). Slider and toggle styling is plain.

## D-015 · GitHub Pages · Made
Playable at https://sphilius.github.io/medusas-price/ (HTTPS, so phones load it with no Chrome flag).
- `tools/deploy_pages.ps1` exports the Web preset, stages `build/web` plus `.nojekyll` in a temp folder, commits it as one commit naming the source branch and commit, and force-pushes it to `gh-pages`. Pages serves that branch from `/`. Force-pushing one commit keeps 40 MB builds from piling up in the repo history.
- Works because the Web preset has `variant/thread_support=false`: no SharedArrayBuffer, so the cross-origin isolation headers Pages cannot send are not needed.
- Pages caches files for up to 10 minutes; hard-refresh after a deploy.
- The run vase's Worker only accepts `https://*.itch.zone` (ALLOWED_ORIGINS in worker/wrangler.toml), so on Pages the vase always falls back to the hand-made one. Adding `https://sphilius.github.io` there and redeploying the Worker would enable it.
- First deploy: v2 @ 490fb35, 2026-11-28.

## D-014 · Fonts · Made
Six candidates were rendered in the real pause menu (Marcellus, Cinzel, Caesar Dressing, Alegreya Sans, Forum, GFS Neohellenic). The thin inscription faces lost their strokes under the dark outline at hint size. Sasha approved the pairing on 2026-11-13:
- **Caesar Dressing** (`UiText.font()`): short words only. Heavy enough to survive the outline and it looks painted. Capitals only, with a Greek-style E.
- **Alegreya Sans** (`UiText.body_font()`): subtitles, long text, and key-cap letters (a cap must match the printed key).
- Both are SIL Open Font License; the licence texts are in `text/fonts/`. Credit both on the v2 store page.

## D-013 · Words on screen (step A2) · Made
- **Table:** `text/strings.csv` (columns `keys,en`), imported by Godot into `strings.en.translation` and registered in project.godot. The `.translation` file is git-ignored, so a fresh clone needs one editor open or `godot --headless --import` before the words show.
- **UiText** autoload hands out the font (the engine font until `text/font.ttf` exists) and house-style Labels.
- **Hints:** a KeyHint now shows a line of words under its caps, worked out from its first action (`HINT_GAZE` = "Hold to gaze"; `_TOUCH` variants win on touch). Arrow keys draw as triangles, Space and Shift carry their names. No level scene had to change.
- **Pause menu:** each round button is named; the legend is two rows built from `Controls.key_labels(action)`, so it always shows the real bindings (K and X, J and Z, W and Up...).
- **Tools:** `text_audit.gd` (missing keys, unused keys, text typed outside the table) replaces the no-text audit; `sim_text` checks the table, the live caps and the hint words; `tools/shot.tscn` saves level and pause screenshots for a visual check.
- **Test fix:** `sim_touch` removed its room's enemies only before the last test, so a hoplite could kill her earlier and her respawn landed inside the "walks right" check at random. They are removed at the start now.
- Not done: settings, title screen and subtitles (A3 to A5, step C).

## D-012 · Aimed gaze and the Controls autoload · Made
Jam feedback: the most repeated playtest request was looking up to petrify archers on ledges, and a rater called gaze on K "really mean".
- **Aim:** `Player.gaze_aim` (radians, up positive) eases toward `Controls.aim_axis()`; the Gaze cone rotates by it. Limits and speed in Balance (`GAZE_AIM_*`). The camera leans up 90 px or down 60 px while she stands or gazes.
- **Controls** (`autoload/controls.gd`) adds bindings in code on top of project.godot: `aim_up` (W, Up, d-pad up, stick up), Z whip and X gaze for arrow-key players, d-pad and left stick movement, B or right shoulder gaze, left shoulder sprint. A settings screen will rebind from here.
- **Touch:** a thumb that lands on the gaze button keeps gaze held wherever it slides; its travel up or down from where it landed is the aim (16 px dead zone, 110 px full tilt).
- **Checks added:** `sim_gaze` (level cone misses a dummy 45 degrees up, tilted cone petrifies it, tilt returns to level, down tilt) and `sim_touch` (drag-aim, no slide-off, lift clears). All 19 sims pass on Godot 4.7.2 (2026-11-12).
- Not done: no up-looking gaze sprite; she still cannot turn or walk while gazing (walking is part of the price rework).

## D-011 · v2.0 scope · Made
Jam result: 12th of 25 (Fun 11, AI 12, Theme 15, Polish 15). Review: https://claude.ai/artifact/FfupnwTS6Z3FKaiVicCZ1n. Sasha's decisions on 2026-11-12:
- v1 is frozen at tag `v1.0-jam`; v2 is a new release on branch `v2` with its own itch.io page linking back to v1 and the jam.
- Text is allowed. The tutorial becomes a playable prologue tied into the story.
- Android first (itch.io APK, Google Play later and not the priority; iOS maybe).
- AI voice may be used for narration, cutscene dialogue and grunts; nothing voiced until the text-only build passes a blind playtest (grunts excepted).
- Webcam stare and live vase generation are cut from Android v2.0 and stay in the web build.
- Upgrades stay in scope, after the higher-priority steps (a clear request from a trusted playtester).

## D-010 · Pools and the boss · Made
Playtest: pools refilled when you stepped out, so you could always heal to stage 1 (the Dorian Gray idea died); the boss took ~15 min because phase 2 was unclear, phase 3 went unnoticed and the echoes meant nothing.
- **Pools** heal once and never refill. One per level, about 2/3 through (temple ~70%, cliffs ~65%, cave ~62%); the boss arena keeps its one.
- **Perseus** shows a pulsing gaze-eye while his shield is down, six phase pips at the top of the screen, stone creeping over him for each lost phase (with a flash, shake and hit-stop), and a study beat that dims the world and beams gold from his shield to each echo of her gazes before they shatter.

## D-009 · Whip combat · Made
Playtest: the whip only pushed enemies back. Now each lash costs 1 hp (hoplite 5, leaper and archer 4, mirror-bearer and eye-shading 6); at 0 they collapse into dust. Whip kills cost no crack, petrifying costs one: slow and safe vs. fast and costly. A lash during a wind-up (hoplite thrust, archer draw, leaper mid-leap) is a parry: exposed for 1.5 s, the gaze petrifies almost at once, and the next lash is the snake finisher (the snakes latch on and strangle). `sim_combat` checks it.

## D-008 · Platformer kit, levels rebuilt · Made
Sasha: the levels were walk, hop, petrify; it should be a full platformer. Chose the full kit and a rebuild of all three levels (decision d4).
- **Kit:** moving platforms (lifts and ferries, AnimatableBody2D so riders are carried), crumbling marble ledges (0.5 s, back after 3 s), column ledges you jump up through, spear traps (a statue resting in one jams it, the statue-bridge puzzle), plate-operated gates, and shards that mend one crack. All tunables in Balance; `sim_kit` checks all six (14 checks).
- **Levels** (`tools/build_levels.gd`), each a chain of teach → test → twist rooms. Temple: steps, column climb to a shard, sprint gap with the leaper, spear trench, crumbling bridge, lift to the temple. Cliffs: statue climb, sea ferry, pillar archer, crumbling stair up to the high cliff. Cave: plate gate, spear trench, lift, column shard, crumbling gap, plate door.
- Column ledges step up 3 rows, not 4: a jump rises exactly 4 rows, so 4 would need a perfect jump.

## D-007 · Grounded terrain and zoom · Made
The terrain was a whole painting shrunk to 32 px per tile, floating over a background that had its own ground. Now: texkit `tile` makes a seamless surface drawn in world space; exposed edges get black outlines and a Greek-key lip; ground fills below the view and darkens with depth; the camera zooms 1.5x with limits; backgrounds keep their screen size and fade into a haze, so they read as distance. The cave reuses the cliff rock because texkit's cave result showed seams.

## D-006 · Levels 2 and 3 filled in · Made
The 7 PM browser playthrough found levels 2 and 3 were still the generator's starter rooms: a short floor and an exit 640 px away. Both are now laid out in `tools/build_levels.gd` (which now only rewrites the levels in its BUILD list, so level 1 and the hand-edited boss arena are safe).
- **Cliffs:** petrify a hoplite and push his statue to a 2.5 BL cliff (too high to jump, easy from a 1 BL statue), a clifftop archer, the leaper at a 3 BL gap, an archer on a pillar island, an eye-shading hoplite, two pools. A spare victim statue waits behind the spawn point. It first stood in front of Medusa, where it blocked her gaze at the hoplite.
- **Cave:** three mirror-bearers, a victim statue or an eye-shading hoplite to push up to the shelf, a gap, a pool, and an exit door that is open only while a statue rests on a floor plate 450 px away (`LevelBase.exit_needs_plate`, `lock_exit()`).
The cliff climb and the mirror-bearer were checked by hand in the web build; the plate door is checked in `sim_levels`.

## D-005 · Run vase: AI route + fallback · Made
Merged into `s17-art-shaders` and deployed on 2026-11-05 (Sasha's OK). Three live calls all ended in the fallback. Sasha chose to inspect a rejected vase: run locally with `wrangler dev --var DEBUG_REJECTS:1`, the rejected image had no writing at all. Cause: Claude Haiku 5.5 thinks by default, and thinking used up the tiny token budgets (5 for the YES/NO check, 120 for the frieze), so both replies came back empty. An empty YES/NO counts as "has letters", so every vase failed. Fix: `thinking: {type: "disabled"}` on these calls, plus a letter-check question that says Greek-key borders and other ornament are not writing. The next local vase passed, with a frieze matching the run and no writing. Deployed on 2026-11-05 at 6:57 PM ET (version b13aca74, Sasha's OK); the first live vase came back 200 with no writing.

## D-004 · One background layer per level · Proposed
The P11 `_px` paintings came out opaque, so they cannot sit behind the main paintings. Each level scrolls one painting at 0.3x, plus the meander bands (guidebook decision d2-parallax-px).

## D-003 · Enemies fit their hitboxes · Made
At Medusa's 0.5 scale the enemy art came out about 1.7x her height. Scaling each sprite to its collision height keeps every tuned distance and fight the same.

## D-002 · Whip body poses · Made
Sheet B has wind-up, strike and recovery. They map to whip frames [0,0,1,1,1,2,2,2] and follow the whip's own timeline (75/75/50/50/50/50/50 ms), so body and snakes never drift apart.

## D-001 · Art source · Made
No SpriteCook packages exist; all art comes from `art/processed/` through `tools/build_sprites.py`.
