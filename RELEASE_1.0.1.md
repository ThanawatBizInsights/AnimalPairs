# Animal Pairs 1.0.1 — Christmas update (local testing handoff)

Status: **for local testing only.** Nothing has been merged, pushed to the
release branch, archived, uploaded, submitted or built in Xcode Cloud.

## 1. Version 1.0 (approved, live) — preserved and identified

| | |
|---|---|
| Release branch (Xcode Cloud) | `claude/animal-pairs-ipad-game-w6w7n5`, head `3644c0e` (9 Dec 2026). **Not changed.** |
| Last commit that changed the app | `1e6848c183f6fd4db6a2d32af349c6e3255f9038` (24 Nov 2026) |
| Commits after it | `8563bc8` (APP_REVIEW_RESPONSE.md) and `3644c0e` (APP_STORE.md): documentation only |
| App code at `1e6848c`, `8563bc8`, `3644c0e` | identical: `git diff 1e6848c 3644c0e -- AnimalPairs AnimalPairsTests Packages Config AnimalPairs.xcodeproj ci_scripts` is empty |
| Tags | none in the repository |

**Uncertainty to confirm:** the repository does not record which commit
Xcode Cloud built as **build 13** (the approved 1.0 build). Because the app
is identical at all three commits above, build 13 contains exactly the app
at `1e6848c`, whichever of them it was built from. You can confirm it in App Store
Connect → Xcode Cloud → the build 13 run → *Source* (commit SHA). The repo
itself still says `MARKETING_VERSION = 1.0` / `CURRENT_PROJECT_VERSION = 1`
on the release branch, since Xcode Cloud sets build numbers.

No history was rewritten; no tag, branch or build of 1.0 was touched.

## 2. The 1.0.1 branch

* Branch **`christmas-1.0.1`**, created from `3644c0e` (the release branch head).
* `MARKETING_VERSION = 1.0.1` and `CURRENT_PROJECT_VERSION = 14` in all four
  build configurations (app and tests, Debug and Release). Xcode Cloud would
  still assign its own build number when you eventually archive there.
* Unchanged: bundle ID `com.littlesnowyowl.animalpairs`, product
  `com.littlesnowyowl.animalpairs.fullgame`, purchase/restore code, privacy
  manifest, links, the free/paid rules, `ci_scripts/`.

### Where it is

Pushed on 10 Dec 2026, at your request, to its own GitHub branch
**`christmas-1.0.1`** (github.com/ThanawatBizInsights/AnimalPairs). The approved
release branch `claude/animal-pairs-ipad-game-w6w7n5` is still at `3644c0e`; nothing
was merged into it. Xcode Cloud's start conditions live in App Store Connect, so
check there that no workflow builds "Any branch" before you rely on a push never
starting a build. Nothing was archived, uploaded or submitted.

## 3. What changed

### Seasonal Christmas look (Automatic by default)
**How the look is chosen** (Parents → Settings → **Look**: *Automatic*, *Normal* or *Christmas*):

| Choice | What shows | Saved as |
|---|---|---|
| **Automatic** (every install starts here) | **Christmas from 1 December 00:00 to 6 January 23:59:59, Bangkok time (Asia/Bangkok, UTC+7)**; Normal the rest of the year, every year | `settings.themePreference = automatic` |
| **Normal** | always the everyday 1.0 look | `classic` |
| **Christmas** | always the Christmas look | `christmas` |

* **Proposed dates — please confirm:** 1 Dec – 6 Jan (Advent decorations through Epiphany, after the New
  Year holidays). They are one constant, `ChristmasSeason.standard` in
  `Packages/AnimalPairsKit/Sources/AnimalPairsCore/Content/AppTheme.swift`, covered by `SeasonTests`.
  Days turn at midnight **Bangkok time** wherever the device is (for a family in London the
  look changes at 17:00 the day before).
* **The snowflake on Home** is a quick manual switch: it flips between Normal and Christmas and saves
  that as a manual choice. **A manual choice wins over the season and stays until a grown-up chooses
  *Automatic* again** in Parents → Settings → Look (behind the parental gate). The text under the
  picker says which choice is active and how to go back to Automatic.
* **Offline and on time:** the season is worked out on the device from its own clock and the time-zone
  rules bundled with iOS. Nothing is downloaded and there is no remote switch. It is checked at launch,
  whenever the app becomes active, when the clock, time zone or day changes, and by a timer set for the
  next boundary while the app stays open, so it also turns over at the year boundary.
* **Never mid-game:** a change of season (or a clock change) waits while a round or its trophy screen
  is on screen and shows on the next screen; the round, its cards and its music are untouched. A
  change made by hand (snowflake or Parents) shows at once.
* **Build switch:** Build Setting **`AP_CHRISTMAS_LOOK`** (YES in 1.0.1). With `NO` the snowflake and
  the Look picker disappear and everyone sees Normal, whatever the date or saved choice. The saved
  choice is kept, so `YES` next year brings everything back. All Christmas art, music and layouts stay
  in the project, so the theme can be reused next year without rebuilding anything.
* Unreleased 1.0.1 test builds saved the look under `settings.theme`; that key is deleted on launch,
  so testers start on Automatic.
* Christmas look:
  * the snowy painted backgrounds: menu backdrop on Home, Setup, the grown-ups' check and Parents
    (a portrait and a landscape painting, picked by screen shape);
    the holiday meadow on the game board and pause; the winter background on results;
  * **Setup:** holly in two corners, behind the controls;
  * **Cards:** the supplied snowy felt card back (`xmas_card_back`, 10 Dec) on every card in the
    Christmas look, fitted inside the card frame and never stretched. The faces are the usual ones for
    the chosen pictures; the **Christmas** picture set shows each friend in a Santa outfit. The Normal
    look keeps the 1.0 card back;
  * Home follows the supplied mockups (`Design/Reference/Supplied/Christmas/Mockups/`) on the
    background-only snowy paintings supplied on 9 Dec. It has the snowy wordmark, the ten friends
    in Santa costumes around a big Iris, and a peach Play button. The logo, the animals and every
    control are separate layers and real buttons on top of the painting. The layouts are
    `christmasLayouts` in `HomeLayout.json`.
    * **Portrait, iPhone (`tall`):** the supporting friends are larger (row height 11 % of the safe
      area, was 9–9.5 %): four above Iris, Sunny beside her, four below. Buttons in a row under the
      wordmark.
    * **Portrait, iPad (`tallTablet`, new, 10 Dec):** for a portrait safe area at least 0.62 as wide as tall.
      Friends at 13.5–15 % of the safe height (was 9–9.5 %), the same arrangement, Iris at 22 %.
      iPad Slide Over and narrow Split View use the iPhone layout.
    * **Landscape:** the painting keeps its right edge when cropped (`christmasBackdropAlignment`),
      so the whole tree and its star stay at the edge on iPad. The tree fills the top-right
      corner, so the three buttons moved to the **top-left**. Two friends stand left of Iris above
      a third, Nori and Sunny stand left of the tree, and two pairs sit in the snow at the bottom
      corners either side of Play.
    * `Tools/home/home_layout.py --check --theme christmas` maps the tree's outline
      (`christmasBackdropTree`) through the same crop. On all five reference devices it confirms
      the tree stays at the edge, mostly on screen, and never sits behind the wordmark, Play, a
      button or a friend, including the friends' full wiggle;
  * **Idle wiggle (Christmas look only):** the slow sway, plus three quick little wiggles over
    0.9 s, one friend at a time (`christmasWiggle`). The friends take turns 1.2 s apart in a
    fixed order that hops around the screen, so each one wiggles every 12 s and two never
    wiggle together.
    * The wiggle shares each friend's existing rotation limit (2°, Iris 3°), so faces stay clear
      and the layout and collision check are unchanged.
    * It pauses when Home is hidden or the app is inactive; with Reduce Motion the friends stand
      still.
    * The everyday look keeps its plain sway;
  * **Play button (Christmas look):** it squashes slightly while touched. On release the app's tap
    sound plays at once (only when sound effects are on and not muted), the button pops, and the
    existing setup screen opens 0.12 s later. Reduce Motion skips the squash and pop and opens at
    once. A second tap can never open the setup screen twice (`AppModel.goToSetup` also ignores a
    repeat). The everyday Play button behaves as in 1.0;
  * the round buttons keep their cream fill and lavender edge, and the Home Play button stays
    peach, as in the mockups. Other buttons and panels use pale blue, sage and muted red;
  * on the board, the supplied plush tree stands in the lower corner at **50 % opacity** behind the
    cards. Cards are opaque and unchanged, so their contrast is unchanged;
  * results use frosted holly corners and snowflake confetti;
  * Christmas music (§5).
* Everyday look: identical to 1.0. No existing art was replaced.
* Contrast: brown text on the new fills is 6.4:1 (berry button) to 12:1;
  on the darkest sky in the backgrounds it is 8.1:1 (secondary text 5.3:1).

### Picture categories ("Which pictures?" on Setup)
| Category | Pictures | Classic | Exact Pose |
|---|---|---|---|
| **Animal Friends** (default) | the 80 pictures of 1.0 | same as 1.0 | same as 1.0 |
| **Christmas** | 10: every friend in a Santa costume | Santa pictures only | Santa pictures + each friend's everyday picture (a friend needs two different pictures for this mode) |
| **Music** | 10: every friend playing the violin (violin only) | violin pictures only | violin + everyday picture, as above |
| **Sports** | 20: football and golf | football/golf | football and golf of the same friend |

* **Sports verification:** football and golf are complete for all ten friends
  (checked by `CategoryTests`). *Cooking* is not a sport and is not included.
  No other sport has a complete set.
* **Matching rules unchanged:** a pair is always two identical pictures. Tested
  for every category × mode × board size (4 × 2 × 4, 12 seeds each, each
  board played to the end, a different picture never matches).
* **Access, no new paywall:** Santa and violin pictures are free, so free
  players get Christmas and Music in Classic 6/12. Sports uses the existing
  Full Game Unlock pictures, so for free players it shows the usual lock and
  "ask a grown-up" message. 16/20 cards and Exact Pose stay part of Full Game
  Unlock in every category. The purchase description ("70 more animal
  pictures…") remains accurate.
* The chosen category is remembered with the last board; a round saved by
  1.0 (no category) loads as Animal Friends.
* **Christmas pictures only in the Christmas look (10 Dec fix).** The Normal look offers
  Animal Friends, Music and Sports; the Christmas look adds Christmas
  (`ArtworkCategory.available(in:)`). Music and Sports are not seasonal and stay all year.
  When the look turns Normal (by hand, the season ending, a launch or a return to the app
  after 6 January), a remembered Christmas board becomes Animal Friends with the same mode
  and size, so no Santa card is dealt and nothing shows a missing picture. Every new board,
  Play again included, is checked against the current look; a change held back during a round
  applies before Play again deals the next board. A Christmas round saved in season is not
  offered in the Normal look (the file is kept, not reported as broken). The Santa art,
  snowy backgrounds, card back and music stay in the app for next season.
* **Setup Start bar.** Start sits in a bar at the bottom with a soft fade (cream in Normal,
  snow in Christmas). The list scrolls behind it and gets matching bottom space, so the
  "Animal friends" row and its count always scroll fully into view above the button. On
  iPad the three Normal sets share the row evenly. Layout previews (not simulator
  screenshots): `Design/Previews/1.0.1-seasonal/setup_normal_vs_christmas_*`, from
  `python3 Tools/setup/setup_preview.py Design/Previews/1.0.1-seasonal/`.

### Setup examples fixed
* **Classic** used to show Momo and Iris side by side, which is not a pair. It
  now shows **two identical Momo cards ✓ "A pair"**.
* **Exact Pose** used to show two *different* Momo poses, which is also not a
  pair. It now shows **two identical Momo pictures ✓ "A pair"** and **Momo in
  another picture ✗ "Not a pair"**.
* Examples follow the chosen category: Christmas shows Santa Momo, Music shows violin
  Momo, Sports shows football Momo, with golf Momo as the "not a pair".
* VoiceOver hints describe each example.
* The animals strip shows the friends as they look in the chosen category.
* "N pictures to play with" is counted from the bundled catalog for the
  chosen category and access level: 10 free in Animal Friends, 80 with
  Full Game Unlock; 10 in Christmas; 10 in Music; 20 in Sports.
* Other instructional art reviewed: the mode cards were the only examples
  that showed pairs. The board-size tiles are neutral card grids, and Home shows no
  matching instructions.

The setup-screen screenshot you mentioned did not arrive (only Christmas.zip
and Violin.zip did); the fixes above are based on the code.

## 4. Art
* **Everyday app icon (1.0.1, changed 10 Dec 2026):** Momo, Iris and Nori around a lavender paw
  card with leaves and flowers (no Santa outfits). Source:
  `Design/Reference/Supplied/ui_app_icon_everyday.webp` (1254², RGB, supplied with white
  pre-rounded corners). `build_ui_graphics.py` fills those corners from the neighbouring art,
  as for 1.0, and writes `AppIcon.appiconset/AppIcon.png` (1024², opaque, square). It was
  checked under the iOS corner mask: no white shows. The icon is the same all year
  (no seasonal or alternate icon); the Christmas look stays inside the app.
* The Santa icon supplied on 9 Dec (`ui_app_icon_christmas.webp`) is **not used** in 1.0.1 and is
  kept unchanged, as is the 1.0 source `ui_app_icon.png`.
* Supplied files are copied with clean names to `Design/Reference/Supplied/`:
  `<animal>_santa.png` and `<animal>_violin.png`; and in `Christmas/`, the backgrounds, the tree and
  `Decorations/`. `__MACOSX` and `.DS_Store` entries were ignored.
* The Christmas pack had two near-identical Rusty Santa images. *"Rusty in a
  festive Santa outfit-3"* is used, and the other is kept in `Alternates/`.
* Card images: `Tools/artwork/build_artwork.py`. These are 20 new image sets at 1024×1024 RGBA
  with fully transparent edges; all ten identities were checked against the
  signature art. The 80 existing image sets are unchanged.
* Theme images: `Tools/artwork/build_christmas_theme.py`:
  * backgrounds as JPEG q85: board and results 1086×1448; menu 941×1672 (portrait,
    `xmas_bg_menu_tall`) and 1672×941 (landscape, `xmas_bg_menu_wide`). These are the
    background-only paintings supplied on 9 Dec, with the tree right at the edge; they replace the
    first pair (still in git history). The first 3:4 menu painting is kept as
    `bg_menu_3x4_unused.png` and is not in the app;
  * the snowy wordmark `xmas_wordmark` (trimmed PNG, 1600×409);
  * tree, holly corner and Santa Home characters as trimmed PNGs;
  * the Christmas card back `xmas_card_back` (726×1024, aspect 0.709) from
    `Design/Reference/Supplied/Christmas/card_back.webp` (supplied 10 Dec, 1086×1448 RGBA with
    transparent corners).
* **No new Home background or logo was attached on 10 Dec** (only the card back and a screenshot), so
  Home keeps `xmas_bg_menu_tall` / `xmas_bg_menu_wide` and `xmas_wordmark` from 9 Dec. Send them and
  they drop into `Design/Reference/Supplied/Christmas/` and `build_christmas_theme.py`.
* **Santa card faces:** all ten checked by eye against each friend's everyday picture (right animal,
  Santa outfit clearly different from the everyday pose). `CategoryTests` checks every Santa card's
  ID, file name and VoiceOver key, and that on Exact Pose Christmas boards a Santa picture never pairs
  with the same animal's everyday picture.

## 5. Christmas music (ElevenLabs Eleven Music)
| | Menu (Home, Setup) | Gameplay |
|---|---|---|
| File | `music_christmas_menu.caf` | `music_christmas_play.caf` |
| Loop | 74.67 s, 25 bars at 80 BPM | 75.43 s, 34 bars at 108 BPM |
| Loudness | −24.1 LUFS, true peak −12.3 dBTP | −24.1 LUFS, true peak −11.9 dBTP |
| Seam | smooth (spectral 0.991 vs 0.969 inside; sample step 0.013 < 0.019 inside) | smooth (0.983 vs 0.930; 0.008 < 0.026) |

* **Source:** `POST /v1/music`, model `music_v2_5`, `force_instrumental: true`,
  96 s requested.
* **Credits:** 2,640 in total (estimate about 2,400). One candidate per track,
  no extra candidates.
* **Prompts:** in `Tools/audio/audio_manifest.json` (kind `music`). They ask
  for celesta, glockenspiel, pizzicato, flute or clarinet, warm piano and soft sleigh
  bells. They also say: original melody, not based on any carol; no vocals; no drum kit or sharp
  hits.
* **Files:**
  * raw downloads: `Design/Audio/Music/raw/`;
  * 24-bit loop masters: `Design/Audio/Music/masters/`;
  * review copies (.m4a): `Design/Audio/Review/`.
* **Bundled:** Apple Lossless .caf at 48 kHz/16-bit. Each decodes sample-identical to
  its master, so `numberOfLoops = -1` loops with no gap. Both are levelled to the
  same −24 LUFS as the 1.0 tracks.
* **License:** generated on the account's paid Creator plan, whose terms
  allow commercial use of the output. Please recheck the current ElevenLabs
  terms before release.
* No API key is in the app or the repository; the app never calls ElevenLabs.
* **Needs your ears:** I cannot listen. Please check on device that neither track
  resembles a known carol and that the sleigh bells are gentle.
* Behaviour:
  * the Music switch, the speaker (mute), pause, background/foreground and interruptions
    work as in 1.0;
  * results keep the celebration track until `music_christmas_trophy` is bundled; Parents keeps the
    meadow track;
  * if a Christmas file is missing or fails to play, the everyday loop plays
    instead.


### Four Christmas loops per screen (approved 10 Dec, generated and bundled)
Each Christmas screen has its own loop. If a file is missing or fails to play, the screen falls back
step by step, so it is never silent:

| Screen (scene) | Track | Falls back to | then |
|---|---|---|---|
| Home (`menus`) | `music_christmas_home` | `music_christmas_menu` | `music_playground` |
| Setup (`setup`) | `music_christmas_setup` | `music_christmas_menu` | `music_playground` |
| Playing (`game`) | `music_christmas_game` | `music_christmas_play` | `music_playground` |
| Trophy (`results`) | `music_christmas_trophy` | — | `music_celebration` |

The Normal look is unchanged: Home, Setup and playing share `music_playground`, so it never restarts.

| Track | Requested | Loop | Tempo | Loudness / true peak | Seam (join vs inside) | .caf |
|---|---|---|---|---|---|---|
| Home | 96 s | 80.04 s, 28 bars | 84 BPM | −24.0 LUFS / −13.3 dBTP | smooth (0.941 vs 0.895) | 6.2 MB |
| Setup | 96 s | 76.46 s, 32 bars | 100 BPM | −24.0 LUFS / −10.4 dBTP | smooth (0.985 vs 0.909) | 5.4 MB |
| Gameplay | 150 s | 119.98 s, 38 bars | 76 BPM | −24.0 LUFS / −11.9 dBTP | smooth (0.993 vs 0.983) | 8.1 MB |
| Trophy | 60 s | 36.44 s, 14 bars | 92 BPM | −24.1 LUFS / −12.3 dBTP | smooth (0.961 vs 0.924) | 3.6 MB |

* **Credits:** 4,703 for the four (account usage 13,502 → 18,205; estimate was ~5,530). One generation
  per track, no retries.
* **Prompts:** music box / bells / warm strings (Home); pizzicato, harp, light sleigh-bell accents
  (Setup); quiet felt-piano ostinato, no hook, even dynamics (Gameplay); warm, gently celebratory
  (Trophy). Every prompt also requires an original melody not based on any carol, hymn, Christmas song
  or film theme; instrumental only (also forced by the API); no drum kit, sharp hits, cymbals or heavy
  bass; a seamless loop. Full text: `Tools/audio/audio_manifest.json`.
* **Trophy:** the existing results jingle is the short celebration cue; the Christmas trophy loop fades
  in 3 s later, so the two never overlap.
* **Files:** raw downloads in `Design/Audio/Music/raw/`, loop masters in `Design/Audio/Music/masters/`,
  review copies (.m4a) in `Design/Audio/Review/`, bundled ALAC .caf sample-identical to the masters.
* **Rights:** generated on the account's paid Creator plan, whose terms allow commercial use of the
  output (recheck the current ElevenLabs terms before release). The app never calls ElevenLabs.
* **Needs your ears:** I cannot listen. Please check on device that none resembles a known carol or
  song, there are no voices, the sleigh bells are gentle, and the gameplay loop stays calm over several
  minutes. A track you reject can be regenerated alone (`--only <name>`, about 13.75 credits per second requested).
* **Size:** the four add 23.2 MB uncompressed. `music_christmas_menu` and `music_christmas_play` (13.1 MB)
  are now only fallbacks; they can be removed to save space (the everyday loops are the last fallback).

## 6. Checks run here (Linux) and results
| Check | Result |
|---|---|
| Core package tests (`swift test`, AnimalPairsKit) | **115 passed, 0 failed** (10 Dec; incl. `SeasonTests`: Bangkok window, year boundary, leap year, device time zone, next change; Santa card identity and Exact Pose test; four-track fallback) |
| Audio simulation (`Tools/audio/audio_sim/run.sh`, the app's real AudioManager and BackgroundMusicPlayer) | **SIMULATION OK** (10 Dec: Home, Setup, game and trophy loops with one cross-fade each, trophy waits for the jingle, two-step fallback). The new Christmas section checks: calm/playful loops, 5 background/foreground switches resuming at the same position, interruption, Music off/on, mute/unmute, results, switching back to everyday, and fallback when a file fails. The fallback check found a real bug, which is now fixed. |
| `Tools/audio/check_audio.py` | Audio bundle OK (10 music tracks) |
| `Tools/localization/check_strings.py` | String Catalog OK |
| `Tools/home/home_layout.py --check` (both looks) | no collisions, controls clear, inside safe areas on all 5 devices |
| `swiftc -parse` on every app and test file | no errors |
| Card image validation | 20/20: 1024², RGBA, transparent edges |

**Not run here** (they need macOS, Xcode or a device):
* building the app;
* the app test target (`AnimalPairsTests`, updated for 100 pictures, plus theme, category, asset and
  music tests; 10 Dec: Automatic in and out of season, manual choice kept until Automatic, season
  change held back during a round, build switch, old test-build key removed, iPad portrait layout,
  card backs). All app tests use a fixed out-of-season date unless they set one, so they pass on any day;
* SwiftUI layout on real screens;
* listening to the music;
* StoreKit.

### Xcode Cloud test runs (10 Dec)
| Commit | What it fixed | Cloud result |
|---|---|---|
| `8f12fb2` | `await` inside XCTest assertions (compile errors) | built; tests failed (StoreKit file, wiggle, history, language) |
| `4d1d804` | StoreKit test file in the test bundle, tearDown crash, wiggle turns, history trimming, duplicate `en` | built; `testRefundRevokesAccess` failed, `testAnotherDevice…` hung 10 min |
| `7031826` (run on `4d52b8d`, build 19) | refunds lock even if StoreKit's reads lag; test host starts nothing; isolated purchase cache in tests; 2-minute purchase-test limit | `testAnotherDevice…` hit the 2-minute limit; `testRefundRevokesAccess` asserted before StoreKit had applied the refund |
| `d03bd37` + `882f5a0` (build 20) | each StoreKit step bounded and named; tests wait on StoreKit's own state (purchase listed, refund applied) | refund test passed; the first 5 purchase tests failed (purchase never returned, `buyProduct` not seen, Restore hung) until XCTest restarted the test app, then every StoreKit test passed |
| `deb43a7` + `9db102b` (build 21) | one `SKTestSession` for the whole test process, created before its first StoreKit call; abandoned StoreKit calls settled before the next test; Restore bounded; waits on StoreKit's own state; paid-save tests confirm owner / non-owner | `buyProduct`, Restore and Redeem tests now pass in the first process; `product.purchase()` still never returned there (4 tests, even with a simulated error) until XCTest relaunched the test app; one restore test failed the new 10 s pre-wait |
| `24c7066` (build 22) | purchases wait for a foreground-active scene and use `purchase(confirmIn:)`; timeouts report the test app's state and process; restore tests no longer pre-wait | the test app was foreground-active every time; with `confirmIn` no purchase returned in any process, so foreground is not the cause and `confirmIn` was reverted (`135b7de`) |
| `230c15f` (build 23) | (A) `Products.storekit` on the scheme's Test action; (B) the five tests about what the app does with a purchase buy through the test session and hand StoreKit's verified transaction to `handle(result:)` | (B) fixed those five in all 4 runs; (A) changed nothing; Ask to Buy and failed purchase still timed out in `product.purchase()` in every run |
| this commit | Ask to Buy: StoreKit's `.pending` result through `handle(result:)` stays locked; a separate test (not an Ask to Buy approval test) checks a verified transaction delivered later through `Transaction.updates` unlocks a pending purchase; failed purchase through the Buy button's error path (`handlePurchaseError`, the only production change); (A) removed; a timeout is reported once (no extra "caught error"), naming where the step was called; a still-running abandoned call no longer fails the next, unrelated test; the StoreKit read that explains a "not listed" failure is bounded (5 s) | pending |

## 7. Get it onto your Mac

**From GitHub (simplest):**

```sh
cd ~/path/to/AnimalPairs                  # your existing clone
git fetch origin christmas-1.0.1
git checkout christmas-1.0.1              # or: git checkout -b christmas-1.0.1 origin/christmas-1.0.1
git pull --ff-only origin christmas-1.0.1 # if you already have the branch from the bundles
open AnimalPairs.xcodeproj
```

**From the bundle files (no network needed):**
The bundle file `animal-pairs-christmas-1.0.1.bundle` is sent with this
handoff. It holds only the new commit(s) on top of `3644c0e`.

```sh
cd ~/path/to/AnimalPairs                  # your existing clone
git fetch origin claude/animal-pairs-ipad-game-w6w7n5   # makes sure you have 3644c0e
git bundle verify ~/Downloads/animal-pairs-christmas-1.0.1.bundle
git fetch ~/Downloads/animal-pairs-christmas-1.0.1.bundle christmas-1.0.1:christmas-1.0.1
git checkout christmas-1.0.1
git log --oneline -3                        # top: the 1.0.1 commit; below it 3644c0e
```

This only creates a local branch; nothing is pushed anywhere.

Later updates come as small bundles that hold only the new commits. Each one is applied the same way,
on top of the branch you already have:

```sh
git checkout christmas-1.0.1
git bundle verify ~/Downloads/<update>.bundle
git pull --ff-only ~/Downloads/<update>.bundle christmas-1.0.1
```

Updates so far:
* `animal-pairs-1.0.1-icon-update.bundle`: the Santa app icon (replaced by the everyday icon on 10 Dec);
* `animal-pairs-1.0.1-christmas-home.bundle`: the Christmas Home from your mockups, with the snowy
  wordmark and the portrait and landscape menu paintings;
* `animal-pairs-1.0.1-christmas-switch.bundle`: the `AP_CHRISTMAS_LOOK` build setting;
* `animal-pairs-1.0.1-home-motion.bundle`: the new background-only paintings, the tree-safe
  layouts, the idle wiggle and the Play button press;
* 10 Dec, on GitHub only (`git pull` on `christmas-1.0.1`): seasonal Automatic/Normal/Christmas look,
  bigger Home friends and the iPad portrait layout, the Christmas card back and Setup holly, the
  four Christmas music loops (generated and bundled after your approval) and these notes. Previews: `Design/Previews/1.0.1-seasonal/`;
* 10 Dec, release fixes on `christmas-1.0.1`: the everyday app icon, the StoreKit price-loading fix
  (below) and a corrected checklist (no resume after the app is fully closed).

**StoreKit price loading (10 Dec fix).** `PurchaseManager` keeps the price lookup
(`productLoadState`: not loaded, loading, loaded, unavailable, App Store not reached) apart from the
parent's actions (`flowState`: Buy, Restore, Redeem). A lookup that finishes late no longer
overwrites Restore or Redeem, so their messages stay, and closing the offer-code sheet always
re-reads the verified entitlements. Overlapping lookups (launch and *Try again*) share one request.
Parents says "Loading the price…" while it loads, and tells "App Store not reached" apart from "not
available". If Buy is somehow reached without a product, it waits for a running lookup and then
reports the real reason. Product ID, parental gate and the free/paid rules are unchanged.
Regression tests (`PurchaseTests`, hosted, need Xcode): a late price after Restore, a price
arriving during Restore, during an open redeem sheet and as the sheet closes, a failed lookup
(network and storefront) during Restore and Redeem, and overlapping lookups.

Run it:
1. Open **`AnimalPairs.xcodeproj`** in Xcode 16+.
2. Choose the **AnimalPairs** scheme and your iPhone or iPad (or a simulator).
3. If Xcode asks, keep your team under *Signing & Capabilities*; don't change the bundle ID.
4. **Product → Run** (⌘R). To run tests: **Product → Test** (⌘U).
5. To try purchases locally: *Product → Scheme → Edit Scheme → Run → Options → StoreKit Configuration →
   `Config/Products.storekit`*.

## 8. Local test checklist (iPhone and iPad)
- [ ] Parents → version shows **1.0.1 (14)**.
- [ ] The everyday icon (Momo, Iris and Nori with the lavender paw card, no Santa outfits) shows on the
      Home Screen in every look. Delete the app first if an older icon is cached.
- [ ] Everyday look:
  - [ ] Home, game, pause, results and Parents look exactly like 1.0; Setup shows the 1.0 screen plus
        "Which pictures?" with **Animal Friends, Music and Sports only** (no Christmas card, no Santa
        Momo anywhere);
  - [ ] the music is the 1.0 music.
- [ ] **Christmas never leaks into Normal:**
  - [ ] in Christmas, choose Christmas · Classic · 12 → play a board (Santa cards); go Home, tap the
        snowflake → Normal; Play → Setup shows Animal Friends selected with Classic · 12 kept; Start →
        no Santa cards, no question-mark placeholders; music is the everyday music;
  - [ ] snowflake back to Christmas → the Christmas set is offered again and deals Santa cards;
  - [ ] Christmas board chosen, then relaunch with Normal chosen → Setup shows Animal Friends;
  - [ ] set 6 Jan 23:55, start a Christmas round, wait past midnight, finish it → **Play again**
        deals an Animal Friends board in the Normal look (same mode and size);
  - [ ] set 6 Jan 22:00 with a Christmas board chosen, send the app to the background, set 7 Jan,
        return → Normal look, Setup shows Animal Friends;
  - [ ] Music and Sports boards work in both looks (Sports needs Full Game Unlock).
- [ ] **Setup Start bar** (iPad portrait and landscape, iPhone SE and a large iPhone, both looks): scroll
      to the end → the Animal friends row and "N pictures to play with" are fully visible above Start;
      the row still scrolls sideways.
- [ ] **Seasonal default** (set the device date in Settings → General → Date & Time, *Set Automatically* off;
      the window is Bangkok time, so on a device set to Bangkok the dates below are exact):
  - [ ] fresh install with today's date (10 Dec): Parents → Settings → Look says **Automatic** and the
        Christmas look shows;
  - [ ] set 15 June: relaunch → Normal look, exactly 1.0;
  - [ ] set 30 Nov 23:58, open Home and wait past midnight → Christmas appears on its own;
  - [ ] set 6 Jan 23:58, start a round and wait past midnight → the round keeps its Christmas look and
        music; go Home → Normal;
  - [ ] airplane mode: the same results (nothing is downloaded).
- [ ] **Manual choice:**
  - [ ] in season, tap the **snowflake** → Normal; relaunch → still Normal; Look shows **Normal** with
        "stays on all year… choose Automatic to follow the season again";
  - [ ] out of season, pick **Christmas** in Parents → Look → Christmas stays after relaunch;
  - [ ] pick **Automatic** → follows the date again;
  - [ ] switch looks mid-round (Parents is not reachable mid-round, so use the snowflake before starting
        and Look in Parents after): no restart, no lost progress, art and music change together.
- [ ] **Christmas Home** (portrait and landscape; iPhone SE, a large iPhone, iPad both ways):
  - [ ] all ten friends clearly bigger than before and recognisable, Iris largest in the middle; no
        overlap with each other, Play, the buttons or the edges;
  - [ ] the tree never sits behind Play, a button or a friend;
  - [ ] friends sway, and take turns doing a little wiggle, one friend at a time; still with Reduce Motion;
        they stop when you leave Home or lock the screen;
  - [ ] Play squashes and pops, the tap sound plays once (not when sound is off), Setup opens once even
        on a fast double tap.
- [ ] **Christmas look on every screen:** Setup (holly corners, readable options), game (snowy card
      backs on every card, faint tree, cards crisp), pause, results (holly corners, snowflakes), parents
      gate, Parents.
- [ ] Card backs: every card shows the same back; the Normal look shows the 1.0 back.
- [ ] Setup → "Which pictures?":
  - [ ] Animal Friends, Christmas and Music are free;
  - [ ] Sports shows a lock and the "ask a grown-up" message (free player).
- [ ] Setup examples:
  - [ ] Classic shows two identical Momo cards ✓;
  - [ ] Exact Pose shows the identical pair ✓ and a different Momo ✗;
  - [ ] these change with the category.
- [ ] The picture count changes with the category.
- [ ] Play a full board in every category in **Classic** (6, 12; and 16, 20 with the unlock).
- [ ] Play a full board in every category in **Exact Pose** (with the unlock; local StoreKit file).
- [ ] Christmas/Music Exact Pose: everyday and Santa or violin pictures mix, and only identical pictures pair.
- [ ] Music:
  - [ ] Christmas: Home welcoming (music box), Setup playful (plucked strings, sleigh bells), game quiet
        and steady for several minutes, trophy warm after the jingle; one smooth cross-fade between screens;
  - [ ] no click at the loop point (Home 80 s, Setup 76 s, game 120 s, trophy 36 s);
  - [ ] the level matches the effects;
  - [ ] no vocals, nothing that sounds like a known carol.
- [ ] Parents Music switch off and on; the speaker mute and unmute.
- [ ] Pause and resume; go to the background and come back (music resumes where it was).
- [ ] Phone call or Siri interruption.
- [ ] Purchases unchanged: Buy, Restore and the locked options behave as in 1.0.
- [ ] Pause a round, switch to another app, then return: the same round is on screen (same cards, same matches),
      and **Keep playing** in the pause menu continues it.
- [ ] Installing over 1.0 with a round saved by 1.0 (install the App Store 1.0, start a round, background it,
      then Run 1.0.1 from Xcode): 1.0.1 opens normally on Home with no error notice. Home has no Keep Playing
      button, so that round is not offered after the app was fully closed; a new round starts normally.

## 9. App Store (for later — nothing submitted)
**What's New in 1.0.1 (draft):**
```
A cozy Christmas update!
• A seasonal Christmas look: snowy scenes, the ten friends in Santa outfits, snowy card backs and gentle holiday music. It turns on by itself from 1 December to 6 January and back to the usual look afterwards.
• Prefer one look all year? Tap the snowflake on the home screen, or choose Automatic, Normal or Christmas in the Parents area.
• A fresh app icon with Momo, Iris and Nori.
• Choose your pictures: Animal Friends, Christmas, Music (violin) or Sports. Christmas and Music pictures are free to play in Classic with 6 or 12 cards.
• Bigger friends on the home screen and clearer examples on the setup screen showing what makes a pair.
```

**App Review notes for 1.0.1 (add above the 1.0 notes in APP_STORE.md):**
```
Version 1.0.1 adds a seasonal Christmas look. Nothing is hidden or
downloaded: all art and music are in the app, and the look is chosen on the
device from its own date. There is no remote switch.

- Automatic (default): the Christmas look shows from 1 December to 6 January
  (Asia/Bangkok time) and the usual look the rest of the year. During review in
  December the app therefore opens in the Christmas look.
- To see both looks: tap the snowflake button on the Home screen (next to the
  sound and settings buttons) to switch between the Christmas and the usual
  ("Normal") look. Or open Parents (gear button, then the adult question) →
  Settings → Look and choose Automatic, Normal or Christmas.
- The look changes backgrounds, decorations, card backs, the Home characters
  (in Santa outfits) and the background music. Rules, purchases, Restore, the
  parental gate and progress are the same in both looks.
- New free picture sets: Setup → "Which pictures?" → Christmas or Music.
  Sports pictures are part of the existing Full Game Unlock purchase.
```

**App Store In-App Event (recommended, draft only — not created):**

| Field | Draft |
|---|---|
| Reference name | Christmas 2026 look |
| Event name (≤ 30) | **Snowy Christmas Pairs** (21) |
| Badge | **Special Event** |
| Short description (≤ 50) | Match Santa friends in a snowy, cozy new look (45) |
| Long description (≤ 120) | All ten animal friends in Santa outfits, snowy scenes and gentle holiday music. Christmas pictures are free to play. (116) |
| Event dates | from the day 1.0.1 is live (e.g. 18 Dec 2026) to **6 Jan 2027 23:59 Bangkok** — the end of the in-app season. Apple allows at most 31 days per event, so the full 1 Dec – 6 Jan window (37 days) would need two events in later years (e.g. 1–31 Dec and 1–6 Jan) or a shorter event |
| Publish (promotion) start | when 1.0.1 is approved; check the current lead-time limit in App Store Connect |
| Purpose / audience | all users (new and lapsed families) |
| Primary category | Kids: no purchase links, no external links, nothing targeted at children beyond the game itself |
| Deep link | **none planned.** Without one the event opens the app on Home, which during the event already shows the Christmas look (Automatic). A deep link straight to Setup → Christmas pictures would need new URL handling in the app (a new feature to review), so it is left for a later version |
| Media | event card and details image/video from the Christmas Home (portrait iPhone and iPad). Make them from simulator screenshots in Xcode; see Apple's In-App Event media specifications for the sizes |

Check these values against App Store Connect when you create the event. Apple's guidance (event name 30,
short 50, long 120 characters; badge by event type; events up to 31 days) is in the In-App Events
documentation.

**Screenshots to replace or add:**
* the Setup screen (its layout changed);
* Home in the Christmas look (portrait iPhone and iPad, landscape iPad);
* a Christmas game board with the snowy card backs;
* optionally Music and Sports boards.

The 1.0 Home, game and results screenshots in the everyday look are still
accurate.

**Size:** +42.5 MB uncompressed in the project (card art 16.9 MB, theme art
12.5 MB, music 13.1 MB). If download size matters, the Santa Home art could be
stored at 768 px (about −5 MB), or the two loops as AAC (about −11 MB). AAC adds
encoder padding, so the loops would need checking for gaps.
