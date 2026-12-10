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

### Christmas look (a theme, off by default)
**Two switches:**
* **Players:** the snowflake on Home, or Parents → Settings → *Christmas look*. This is saved on the
  device. Off by default.
* **You, per build:** the target's Build Setting **`AP_CHRISTMAS_LOOK`**. It is `YES` in 1.0.1, for
  Debug and Release. Set it to `NO` (Xcode → AnimalPairs target → Build Settings → search
  "AP_CHRISTMAS_LOOK"), raise the build number and ship. The snowflake and the Parents switch
  disappear and everyone sees the everyday Home, art and music. A player's saved choice is kept
  but ignored, so setting `YES` again next season brings it back. The Christmas art, music and
  Home layouts (`christmasLayouts` in `HomeLayout.json`) stay in the project, so nothing has to be
  rebuilt. The everyday Home (`layouts`) and art were never changed.
* A **snowflake button** on Home (left of the speaker) and a **Christmas look**
  switch in Parents → Settings. The choice is saved (`settings.theme`) and
  survives relaunch. **There is no automatic seasonal switch and no end date**:
  it stays exactly as the player leaves it.
* Christmas look:
  * the snowy painted backgrounds: menu backdrop on Home, Setup, the grown-ups' check and Parents
    (a portrait and a landscape painting, picked by screen shape);
    the holiday meadow on the game board and pause; the winter background on results;
  * Home follows the supplied mockups (`Design/Reference/Supplied/Christmas/Mockups/`) on the
    background-only snowy paintings supplied on 9 Dec. It has the snowy wordmark, the ten friends
    in Santa costumes around a big Iris, and a peach Play button. The logo, the animals and every
    control are separate layers and real buttons on top of the painting. The layouts are
    `christmasLayouts` in `HomeLayout.json`.
    * **Portrait:** five friends above Iris and four below; the snowflake, sound and settings
      buttons sit in a row under the wordmark.
    * **Landscape:** the painting keeps its right edge when cropped (`christmasBackdropAlignment`),
      so the whole tree and its star stay at the edge on iPad. The tree fills the top-right
      corner, so the three buttons moved to the **top-left**. Two friends stand left of Iris above
      a third, Nori and Sunny stand left of the tree, and two pairs sit in the snow at the bottom
      corners either side of Play.
    * `Tools/home/home_layout.py --check --theme christmas` maps the tree's outline
      (`christmasBackdropTree`) through the same crop. On all five reference devices it confirms
      the tree stays at the edge, mostly on screen, and never sits behind the wordmark, Play, a
      button or a friend, including the friends' full wiggle;
  * **Idle wiggle (Christmas look only):** the slow sway, plus once every two sway periods
    (about every 5–9 s, staggered by each friend's own timing) three quick little wiggles over
    0.9 s (`christmasWiggle`).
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
* **New app icon (1.0.1):** Santa Momo, Iris and Nori around a paw card in the snow
  (supplied 9 Dec 2026). Source: `Design/Reference/Supplied/ui_app_icon_christmas.webp`
  (1254², RGB). The built `AppIcon.appiconset/AppIcon.png` is 1024², opaque, full-bleed;
  it is only resized. Its bottom corners are real snow, so the 1.0 white-corner fill is
  not applied. It was checked under the iOS corner mask at 512 to 40 px: nothing important
  is clipped. The 1.0 icon source `ui_app_icon.png` is kept unchanged. The icon is
  the same all year (no automatic seasonal swap).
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
  * tree, holly corner and Santa Home characters as trimmed PNGs.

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
  * results keep the celebration track and Parents keeps the meadow track;
  * if a Christmas file is missing or fails to play, the everyday loop plays
    instead.

## 6. Checks run here (Linux) and results
| Check | Result |
|---|---|
| Core package tests (`swift test`, AnimalPairsKit) | **109 passed, 0 failed** (incl. new CategoryTests, music theme tests) |
| Audio simulation (`Tools/audio/audio_sim/run.sh`, the app's real AudioManager and BackgroundMusicPlayer) | **SIMULATION OK**. The new Christmas section checks: calm/playful loops, 5 background/foreground switches resuming at the same position, interruption, Music off/on, mute/unmute, results, switching back to everyday, and fallback when a file fails. The fallback check found a real bug, which is now fixed. |
| `Tools/audio/check_audio.py` | Audio bundle OK (6 music tracks) |
| `Tools/localization/check_strings.py` | String Catalog OK |
| `Tools/home/home_layout.py --check` (both looks) | no collisions, controls clear, inside safe areas on all 5 devices |
| `swiftc -parse` on every app and test file | no errors |
| Card image validation | 20/20: 1024², RGBA, transparent edges |

**Not run here** (they need macOS, Xcode or a device):
* building the app;
* the app test target (`AnimalPairsTests`, updated for 100 pictures, plus new theme, category,
  asset and music tests);
* SwiftUI layout on real screens;
* listening to the music;
* StoreKit.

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
* `animal-pairs-1.0.1-icon-update.bundle`: the new app icon;
* `animal-pairs-1.0.1-christmas-home.bundle`: the Christmas Home from your mockups, with the snowy
  wordmark and the portrait and landscape menu paintings;
* `animal-pairs-1.0.1-christmas-switch.bundle`: the `AP_CHRISTMAS_LOOK` build setting;
* `animal-pairs-1.0.1-home-motion.bundle`: the new background-only paintings, the tree-safe
  layouts, the idle wiggle and the Play button press.

Run it:
1. Open **`AnimalPairs.xcodeproj`** in Xcode 16+.
2. Choose the **AnimalPairs** scheme and your iPhone or iPad (or a simulator).
3. If Xcode asks, keep your team under *Signing & Capabilities*; don't change the bundle ID.
4. **Product → Run** (⌘R). To run tests: **Product → Test** (⌘U).
5. To try purchases locally: *Product → Scheme → Edit Scheme → Run → Options → StoreKit Configuration →
   `Config/Products.storekit`*.

## 8. Local test checklist (iPhone and iPad)
- [ ] Parents → version shows **1.0.1 (14)**.
- [ ] The new icon shows on the Home Screen. Delete the app first if the old icon is cached.
- [ ] Everyday look:
  - [ ] Home, Setup, game, pause, results and Parents look exactly like 1.0;
  - [ ] the music is the 1.0 music.
- [ ] Tap the **snowflake** on Home:
  - [ ] the Christmas look, the snowy wordmark and Santa friends appear (portrait: buttons under the
        wordmark; iPad landscape: buttons top-left, whole tree with its star at the right edge);
  - [ ] the tree never sits behind Play, a button or a friend (iPhone SE, a large iPhone, iPad both ways);
  - [ ] the friends sway and now and then give a quick little wiggle, never all at once; faces stay clear;
  - [ ] they stop when you leave Home or lock the screen, and stand still with
        Settings → Accessibility → Motion → Reduce Motion;
  - [ ] tap Play: it squashes and pops, the tap sound plays (not when sound is off), and the setup
        screen opens straight away. Tapping it twice fast opens it once;
  - [ ] the calm Christmas music plays;
  - [ ] quit and relaunch: it is still on.
- [ ] Switch it off with the snowflake and with Parents → Settings → Christmas look; both stay in sync.
- [ ] Christmas look on every screen: Home, Setup, game (tree faint in the lower corner, cards crisp), pause,
      results (holly corners, snowflakes), parents gate, Parents. Check portrait and landscape on iPad, and iPhone SE-size.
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
  - [ ] the menu loop is calm and the game loop playful;
  - [ ] no click at the loop point (listen about 75 s);
  - [ ] the level matches the effects;
  - [ ] no vocals, nothing that sounds like a known carol.
- [ ] Parents Music switch off and on; the speaker mute and unmute.
- [ ] Pause and resume; go to the background and come back (music resumes where it was).
- [ ] Phone call or Siri interruption.
- [ ] Purchases unchanged: Buy, Restore and the locked options behave as in 1.0.
- [ ] A round saved in 1.0 still resumes after installing over 1.0 (install the App Store 1.0, start a round, background it,
      then Run 1.0.1 from Xcode).

## 9. App Store (for later — nothing submitted)
**What's New in 1.0.1 (draft):**
```
A cozy Christmas update!
• A new app icon with Momo, Iris and Nori dressed for the holidays.
• New Christmas look: snowy scenes, the ten friends in Santa outfits and gentle holiday music. Switch it on or off with the snowflake on the home screen.
• Choose your pictures: Animal Friends, Christmas, Music (violin) or Sports.
• Christmas and Music pictures are free to play in Classic with 6 or 12 cards.
• Clearer examples on the setup screen showing what makes a pair.
```

**Screenshots to replace or add:**
* the Setup screen (its layout changed);
* Home in the Christmas look;
* a Christmas game board;
* optionally Music and Sports boards.

The 1.0 Home, game and results screenshots in the everyday look are still
accurate.

**Size:** +42.5 MB uncompressed in the project (card art 16.9 MB, theme art
12.5 MB, music 13.1 MB). If download size matters, the Santa Home art could be
stored at 768 px (about −5 MB), or the two loops as AAC (about −11 MB). AAC adds
encoder padding, so the loops would need checking for gaps.
