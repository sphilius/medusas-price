# Medusa's Price v2: work board (tagged)

Every remaining or planned v2 item, with one **category** and one **where** tag each.
Step letters match the v2 plan artifact (https://claude.ai/artifact/YbrZAv8v6PRw8DN9TuJHzo).
Last updated 2026-12-13. Steps 0 and A1 to A6 are done and not listed.

## Tags

**Category** (exactly one per item; together they cover everything left):

| Tag | Means | Test |
|---|---|---|
| `POLISH` | Judge polish: makes something a judge or player already sees feel, read or look better. No new rules. | Could you cut it and still have the same game, just rougher? |
| `FEATURE` | New mechanic or feature: a rule, system or screen the game does not have yet. | Does it change what the player can do or what the game does? |
| `CONTENT` | New authored material: story, script, level beats, art, voice. | Is it mostly writing, drawing or recording? |
| `RELEASE` | Platform and distribution: builds, signing, icons, store pages, deploys, invites. | Does a player never notice it, except that the game reaches them? |
| `QA` | Testing and tooling: playtests, device checks, CI, sims, repo upkeep. | Does it check or protect the game rather than change it? |
| `DECISION` | Your call. Blocks other items; nobody else can make it. | Is the output a choice, not a file? |

**Where** (exactly one per item):

| Tag | Means |
|---|---|
| `CLOUD` | Runs in a cloud session today. Verified 2026-12-13: Godot 4.7.2 headless downloads in seconds, imports the project, and the sims and text audit pass there. |
| `CLOUD+KEY` | PC-only today; moves to the cloud (GitHub Actions) once the key or setting in "Unlocks" below exists. |
| `PC` | Needs the PC itself. Reason given. |
| `YOU` | Needs your eyes, hands, accounts or a phone, not a particular computer. |

## Board

| ID | Item | Category | Where | Why / notes |
|---|---|---|---|---|
| B1 | Archer telegraph and accuracy | POLISH | CLOUD | In progress on the PC thread; stays there so two sessions never edit the same files. |
| B2 | Arrows stop at statues | FEATURE | CLOUD | Same: in flight on the PC thread. |
| B3 | Checkpoints | FEATURE | CLOUD | Same. |
| B4 | Level 1 ramp | POLISH | CLOUD | Same. |
| B5 | Statue gates | FEATURE | CLOUD | Same. |
| C0a | Who narrates (portrait, museum guide, Athena) | DECISION | YOU | Blocks C1 and G2. |
| C0b | Which origin (implied or shown) | DECISION | YOU | Sets tone and content rating. Blocks C1. |
| C1 | Prologue script and its strings in `text/strings.csv` | CONTENT | CLOUD | After C0a and C0b. |
| C2 | Five playable prologue beats | CONTENT | CLOUD | Level building plus sims. |
| C3 | Subtitle box | FEATURE | CLOUD | |
| D1 | Blind test on a phone: one new player, no coaching, recorded | QA | YOU | Needs a real person and a real phone. |
| E1 | Shatter a statue to recover | FEATURE | CLOUD | |
| E2 | Walk and turn while gazing | FEATURE | CLOUD | |
| E3 | Faster whip | POLISH | CLOUD | |
| E4 | Retune encounters for E1 to E3 | POLISH | CLOUD | |
| F1 | Museum opening shot | CONTENT | CLOUD | New art through the image connectors in the session (spends credits). |
| F2 | Plaques | CONTENT | CLOUD | |
| F3 | Museum between levels | FEATURE | CLOUD | |
| F4 | On-device vases (Android, no live AI) | FEATURE | CLOUD | |
| G0 | Check which ElevenLabs plan made the v1 music (licence) | DECISION | YOU | Your ElevenLabs account page. |
| G1 | Grunts | CONTENT | CLOUD | ElevenLabs connector is available in sessions (spends credits). |
| G2 | Narrator voice | CONTENT | CLOUD | Only after D1 passes (plan's rule: no voice before the text-only blind test). |
| G3 | Cutscene dialogue | CONTENT | CLOUD | First item on the cut list. |
| H1 | Three upgrades, one per level, saved with the run | FEATURE | CLOUD | |
| P1 | Up-looking gaze sprite (known gap from A1) | POLISH | CLOUD | Sprite connector in session (spends credits). |
| P2 | Feel check of aimed gaze and toggle gaze on a phone | QA | YOU | Your thumbs on a phone. |
| I1 | Android launcher icons (192, adaptive 432 foreground, background, monochrome) and web PWA icons | RELEASE | CLOUD | Drafted from the logo; you approve the look. Preset fields are empty today. |
| I2 | Release signing keystore | RELEASE | CLOUD+KEY | Made once on the PC with `keytool`, so the private key never passes through a cloud session. After that it lives only in GitHub secrets and your backup. Losing it means no updates to the Android app, ever. |
| I3 | Signed release APK export | RELEASE | CLOUD+KEY | PC today: cloud sessions cannot download the Android SDK (`dl.google.com` is blocked) and have no keystore. GitHub Actions runners have the Android SDK and Java preinstalled. |
| I4 | v2 itch.io page (restricted, links back to v1 and the jam) | RELEASE | YOU | itch dashboard in your browser. A session can draft the text. |
| I5 | Upload builds to itch.io with butler | RELEASE | CLOUD+KEY | PC today: cloud sessions cannot reach `itch.io` or `broth.itch.zone`, and butler is logged in only on the PC. |
| I6 | Google Play closed test (12 testers for 14 days) | RELEASE | YOU | Play Console account and testers. On the cut list. |
| I7 | Web redeploy to GitHub Pages | RELEASE | CLOUD+KEY | PC today: `deploy_pages.ps1` force-pushes `gh-pages`, and cloud sessions may only push their own branch. Actions can deploy it with no new secret once Pages publishes from GitHub Actions (step 5 below). |
| I8 | Invite 5 to 15 testers | RELEASE | YOU | Your contacts. |
| Q1 | Feedback form, linked on the title screen and the Pages page | QA | YOU | You create the form in your Google account (5 min); a session writes the questions and adds the link. |
| Q2 | CI: run the sims and text audit on every push to `v2` | QA | CLOUD | A session writes the workflow. It is also the base for I3, I5 and I7. |
| Q3 | Release checklist browser passes (Chrome, Firefox, Safari) and one full run | QA | YOU | Safari needs an iPhone or Mac. A cloud session can cover the headless Chromium and network-off parts. |
| Q4 | Install and play the APK on an Android phone | QA | YOU | A real phone. |
| Q5 | Untracked raw and concept art: commit or back up | QA | PC | The files exist only on the PC's disk, so only the PC can commit or copy them. |
| Q6 | Guidebook and DEVLOG upkeep | QA | CLOUD | |
| X1 | Hours per week for v2 alongside the jams | DECISION | YOU | |
| X2 | Statue gallery AI feature: the flag exists but it was never built. Build or drop | DECISION | YOU | |

## Counts

| Category | Items |
|---|---|
| POLISH | 5 |
| FEATURE | 9 |
| CONTENT | 7 |
| RELEASE | 8 |
| QA | 8 |
| DECISION | 5 |
| **Total** | **42** |

| Where | Items |
|---|---|
| CLOUD | 24 |
| CLOUD+KEY | 4 (I2, I3, I5, I7) |
| PC | 1 (Q5) |
| YOU | 13 |

## Unlocks: keys and settings that move PC work to the cloud

One GitHub Actions workflow (Q2, then a release job) can build, sign and ship in parallel with any session.
You do steps 1 to 4 once; a session writes the workflow.

1. **Keystore (PC, about 5 min).** In PowerShell, in a folder outside the repo:
   `keytool -genkeypair -v -keystore medusa-release.keystore -alias medusa -keyalg RSA -keysize 2048 -validity 10000`
   Save the file and both passwords in your password manager. Never commit it.
2. **Turn it into a secret.** `[Convert]::ToBase64String([IO.File]::ReadAllBytes("medusa-release.keystore")) | Set-Clipboard`
3. **GitHub secrets.** github.com/sphilius/medusas-price → Settings → Secrets and variables → Actions → New repository secret, four times:
   `ANDROID_KEYSTORE_B64` (the clipboard), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` (`medusa`), `ANDROID_KEY_PASSWORD`.
   The workflow decodes the file and hands it to Godot through `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD`.
4. **itch.io key.** itch.io → Settings → API keys → Generate new API key. Add it as the secret `BUTLER_API_KEY`. Revoke and regenerate it any time.
5. **Pages, no secret (1 min):** repo Settings → Pages → Build and deployment → Source: **GitHub Actions**. The workflow then uploads the web build as a Pages artifact and deploys it. (A workflow push to `gh-pages` with the built-in token would not trigger a Pages build, so the branch method needs this switch.)

If the Claude GitHub app is refused when it pushes a file under `.github/workflows/`, paste that file in through the GitHub web editor instead.

Alternative, not recommended: allow `dl.google.com`, `itch.io` and `broth.itch.zone` in a cloud environment's network settings so sessions build directly. That would put the keystore and itch key into the session environment instead of GitHub's secret store.
