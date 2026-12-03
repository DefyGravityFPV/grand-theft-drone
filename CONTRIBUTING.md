# Build, remix, and contribute

[Home](README.md) · [First mod](#a-first-change-with-codex-or-claude-code) · [Where to edit](#where-to-edit)

Grand Theft Drone is built as data and small Lua modules. If you have an idea for a better line through Red Tag, a new brand, or a silly pit conversation, there’s a place to put it. To play a packaged release, use the [install guide](docs/PLAY.md).

The source-available [game license](LICENSE) lets you build, rebrand, and share free mods, including preinstalled copies on hardware you sell. Credit the original game to DefyGravityFPV / Variable Gravity in the game and accompanying documentation. Keep the game, its mods, and downloads free of charge. Keep the game's notices and the separate notices for [Lua](desktop/LUA-LICENSE.txt) and [radio glyph data](tools/RADIO-FONT-LICENSES.txt).

## Clone and playtest

Use Windows x64, Git, PowerShell 7, Python 3.9 or newer, and Visual Studio Build Tools with the x86 and x64 C++ toolchains. If you downloaded the repository source archive, extract it and run the playtest command from the folder containing `README.md`. The build uses the Windows .NET Framework compiler for the game host and font generator. Python uses its standard library.

```powershell
git clone https://github.com/defygravityfpv/grand-theft-drone.git
cd grand-theft-drone
.\tools\playtest.ps1 -ReleaseArcade -PublishWindows:$false
```

Run the command once before editing so you have a baseline. The build fetches the pinned Lua source and radio fonts. It also downloads the current EdgeTX Games template from the game portfolio and records its SHA-256. The Windows and EdgeTX game downloads use the same template. For each cabinet, the build fetches the producer's Git source tag, verifies the exact tree hash, and runs the producer's `tools/export-arcade.ps1` in an isolated checkout. The script builds the game and runs the packaged checks headlessly with disposable saves. A successful run prints its own `.build/playtest-v<version>-*/dist/` path. That folder holds the Windows executable, the Windows and precompiled EdgeTX player ZIPs, a source-only EdgeTX ZIP for local testing, `test-results.txt`, and `Screenshots/`. [Shared template reference](https://github.com/DefyGravityFPV/game-portfolio/blob/main/edgetx/template-reference.md)

For an offline rebuild, copy the official `lua-5.3.6.tar.gz` into `.build/` and the fonts into `.build/radio-fonts/`. Put the producer Git checkouts at `.build/arcade-sources/<id>` with each `HEAD` at a commit with the pinned tree hash. Then add `-SkipDownload` to the playtest command. The build uses its last successful template download. To use a specific archive, including an unpublished portfolio template, add `-TemplateZip <path>` to either `tools/playtest.ps1` or `tools/build.ps1`. [Radio font manifest](tools/radio-fonts.tsv) · [Cabinet rebuild instructions](docs/ARCADE.md#grand-theft-drone-packaging)

For example, once the other dependencies are cached, test an unpublished template from a portfolio checkout.

```powershell
$template = '<portfolio-checkout>\edgetx\EdgeTX-Games-Template.zip'
.\tools\playtest.ps1 -ReleaseArcade -SkipDownload -TemplateZip $template -PublishWindows:$false
```

To try the staged executable without using your regular game slots, substitute the printed path in this command from the checkout root.

```powershell
& '<printed dist path>\Windows\GrandTheftDrone.exe' --saves '.\.build\my-mod-saves'
```

If PowerShell reports that script execution is disabled, run this command from the checkout root to allow that invocation.

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -Command '.\tools\playtest.ps1 -ReleaseArcade -PublishWindows:$false'
```

| Option | What it does |
| --- | --- |
| `-ReleaseArcade` | Build all three cabinets from the producer source tags and tree hashes pinned in `tools/arcade-releases.json`. |
| `-ArcadeRoot <path>` | Test unpublished exports from the supplied folder. |
| `-SkipDownload` | Use the cached Lua source, fonts, and portfolio template. With `-ReleaseArcade`, build the cabinets from the pinned local Git checkouts. |
| `-TemplateZip <path>` | Use a specific EdgeTX Games template ZIP, such as an archive from a local portfolio checkout. |
| `-Python <path or name>` | Choose the Python 3 executable. The script discovers one by default. |
| `-PublishWindows:$false` | Keep the verified Windows ZIP in its staged folder. The default copies the ZIP to `dist/` for player downloads. |
| `-SdRoot <path>` | Install the verified EdgeTX build to the SD card or Companion SD folder you specify. The installer verifies and ejects a physical card after copy. |

The headless checks exercise gameplay, rendering, controller inputs, and both packaged EdgeTX launch modes. They generate desktop previews and use a simulated radio interface for the native Lua tests. For actual display, storage, sound, haptics, and firmware timing, use the [physical radio check](docs/PLAY.md#physical-radio-check).

Preview cleanup with `.\tools\clean.ps1 -WhatIf`. Run `.\tools\clean.ps1` to remove playtest folders, headless test scratch folders, and Python caches older than 24 hours. The command keeps the two latest verified builds and any active playtest.

## A first change with Codex or Claude Code

Open the checkout as a Codex workspace, or start Claude Code from the repository root. Codex reads `AGENTS.md` and Claude Code imports it through `CLAUDE.md`. Use this guide for the project’s build commands, gameplay entry points, and verification steps.

Try this prompt in either assistant.

```text
Read CONTRIBUTING.md. Find the first Red Tag aisle race
in maps/circuits.json and smooth the approach to one gate. Keep the two laps,
gate order, and shopper behavior. Check that the flight guide clears nearby
fixtures. Run .\tools\playtest.ps1 -ReleaseArcade -PublishWindows:$false and report the
player-visible change, the test results, and the staged build and screenshot paths.
```

## Where to edit

Work from the source files below. The build merges map overlays, bundles Lua, and writes generated assets under `.build/` and `dist/`.

| Idea | Start here |
| --- | --- |
| Gate layout, routes, and obstacles | `maps/circuits.json`, `maps/downtown.json`, `src/gameplay/course.lua` |
| New race, conversation, or neighborhood job | `src/data/`, `maps/campaign.json` |
| Gates, equipment, scoring, or aircraft handling | `src/gameplay/`, `src/config.lua` |
| Street art, ads, and shop detail | `maps/advertising.json`, `tools/advertising.py`, `tools/brands.py`, `tools/art.py` |
| Controller support or display adjustments | `desktop/Controls.cs`, `src/platform/edgetx.lua`, `src/ui/` |
| Translation | `tools/languages.tsv`, `tools/locales.tsv`, `src/data/spanish.lua`, `src/data/uk_story.lua` |
| Tests and screenshots | `tests/` and the [physical radio check](docs/PLAY.md#physical-radio-check) |

For a faster edit-and-test loop, build and test the same output root. Run the full staged playtest before submitting the finished mod.

```powershell
$modOutput = '.\.build\my-mod'
.\tools\build.ps1 -OutputRoot $modOutput -SkipDownload
.\tests\run.ps1 -OutputRoot $modOutput -Suite gameplay,presentation
```

Choose focused suites according to what the change touches. Names in the table are values for `tests/run.ps1 -Suite`.

| Change | Focused suites | What to verify in the game |
| --- | --- | --- |
| Course, map, or collision | `gameplay`, `presentation`, and `underground` for Red Tag | Approach from the preceding gate or path. Check the suggested line against fixtures, the active marker, and the next destination. |
| Jobs, pricing, or progression | `encounters`, `expansion`, `rc`, `campaign`, and `story` | Start from a reachable checkpoint, see the requirement, earn the unlock and payout once, then reload and confirm the result. |
| Art, HUD, signs, or translations | `presentation`, `native` | Check live text at actual display size and a constrained art load. Keep essential information visible if the illustration is unavailable. |
| Controls, desktop host, or EdgeTX | `gameplay`, `windows_input`, `native` | Check the default bindings, action and back, and transitions between menus and gameplay on the affected input setup. |
| Save fields or settings | `gameplay`, `story`, `native` | Use a disposable copy of a relevant save. After release, verify a previously public save and settings file through open, play, save, and reopen. |

`tools/build.ps1 -EdgeTXOnly` skips the Windows host. For local tests of on-radio compilation and cache reuse, `-SourceOnly` builds `Grand-Theft-Drone-EdgeTX-Source.zip`. Extract it into a disposable SD card or simulator folder and open **Grand Theft Drone Source**. The radio can compile each part and write its cache on first launch. Companion reads the source without writing a cache. Use the full build for suites that check both packaged platforms. After a default Windows build, `tools/render-city-map.ps1` exports the city map.

## Add or improve a translation

### Translate the GitHub README

`README.md` is the English source and GitHub landing page. Put translated editions in `docs/readme/`, for example `docs/readme/README.fr.md`. For a new language, add its filename, native name, and translation of “Languages” to `LANGUAGES` in `tools/check-readme-translations.py`. Run `python tools/check-readme-translations.py --update-language-picker` to add the link to every edition. Keep image paths relative to the README that links to them and update in-page links to match the translated headings. Shared screenshots and downloads can use the same links as the English page.

After reviewing the complete translation against English, put `<!-- Source README.md SHA256: <hash> -->` on the first line, using the hash from `python tools/check-readme-translations.py --source-hash`. An English edit can land on its own. The contribution check warns which translations need review, and `python tools/check-readme-translations.py --strict` verifies them locally.

### Translate the game

1. Save the translation tables as UTF-8. To add a language, append a row to `tools/languages.tsv` with a unique code, the language name as its speakers write it, any EdgeTX aliases, and a font filename in `tools/radio-fonts.tsv` with the needed glyphs. Add the same code as a trailing column in `tools/locales.tsv` and preserve existing column order so saved language choices still work.
2. Translate a manageable slice first, such as the title, settings, and opening objective. Keep English lookup keys and placeholders such as `%s`, `%d`, and `%.1fs` intact and in order. A blank translation uses the English text. Spanish and Ukrainian also use the existing story files in `src/data/`.
3. For a billboard, look up its source lines in `tools/advertising.py`. Keep the fictional brand recognizable and translate the joke in as few words as possible. For Monster Beast Motors, use deliberately awkward product copy and a punch line that blames the translation machine. A natural-sounding literal translation would lose the gag. Preserve the authored line count and keep each translated line short enough for the board.
4. Run `.\tools\playtest.ps1 -PublishWindows:$false`. Select the language in **Settings**, then inspect menus, HUD prompts, the first objectives, and any signs you edited. The build generates native glyph packs. Review the smallest layout for color-screen EdgeTX radios and the TX-15 layout at actual size for missing glyphs, broken shaping, or cut-off text. Include a screenshot and tell reviewers which screens or dialogue you translated.

If you need a new font, add a licensed release URL and SHA-256 to `tools/radio-fonts.tsv`. The build downloads it to `.build/radio-fonts`. Update [the packaged font notice](tools/RADIO-FONT-LICENSES.txt) with its source, copyright, and redistribution terms. Use a font that permits repackaging bitmap glyphs.

### Try a first localization with either assistant

```text
Read the translation recipe in CONTRIBUTING.md. Improve the
[language] copy for the settings and Monster Beast billboard. Keep lookup
keys and format placeholders intact. Preserve the awkward machine translation
joke and verify readable lettering in the 480-by-320 native replay. Report
which lines changed and which screens you checked.
```

## Add a mission or character

1. Pick a neighborhood and look for a nearby character or route to build on. Use `src/data/expansion.lua` for examples of a paid filming job, a race, and a freestyle challenge. Put the contact, course, or handoff at a reachable point in `maps/campaign.json` or `maps/circuits.json` and follow the existing registration in `src/data/missions.lua`.
2. Give the objective a visible requirement and a reason to make the trip. Use a permanent `id` such as `harbor.followup` for a new expansion job. Use `requiresIds` for all required named jobs or `anyIds` for alternatives, with player-facing copy in `unlockText` or `anyText`. Existing base milestones, equipped drones, cash and subs remain available as gates. Keep cash from paid work and subs from video-worthy flying or driving.
3. For a new character, follow the nearest example in `src/data/content.lua`, `src/data/encounters.lua`, or the activity data. Give the one-time card a permanent `introId` such as `harbor.marsh` and keep its quote on the intro card. Add original art in `assets/portraits/rendered/` as `i_<portraitId>.png` at 156 × 162 and `p_<portraitId>0.png` at 64 × 66. Match the portrait ID in the character data and give the walk-up contact a recognizable silhouette.
4. In the packaged game, approach the contact before and after the prerequisite, finish the mission or conversation, then reload. Verify the board and map point to the contact, the handoff pays or advances once, and the next objective makes sense. Add the new path to an existing replay when it introduces new gating or behavior.

### Add an arc over time

New arcs start in Side jobs. Give each arc an entrance condition a returning player can recognize, and provide more than one qualifying activity where it fits. Use later chapters to reward new skills, routes, or equipment choices. An optional season can bring a new venue, bracket, or side story. Keep permanent story prerequisites playable year-round and preserve earned progress when seasonal activities rotate out.

Keep mission and intro IDs unchanged when titles, contacts, and map locations change. Existing numeric mission slots and the first 49 venue entries keep their order. New venue cards append to `src/data/venues.lua` and use their permanent venue IDs for first visits. A new timed race or duel also needs a personal-best record and leaderboard entry.

After the first public release, preserve saves and settings. Add fields with defaults and keep an upgrade test against a publicly released build whenever a format changes. Track one destination at a time across Missions and Conversations. Switching the route leaves accepted work and earned progress in place.

Beer Goggles cabinets use versioned exports from the standalone projects. [Arcade Cabinet Integration](docs/ARCADE.md) covers the Lua interface and the isolated build command.

The radio save reserves 2 KiB for new progress IDs. Use short IDs and include old or absent arcs when estimating that budget. Before an expansion fills it, test a larger save format on the smallest supported radio and migrate it while preserving existing records. The history journal bounds recent ordering separately. Completed missions still appear in the archive after their entries age out of the journal.

## Share it back

If you tried the game on another radio, in Companion, or with a Windows controller, a short [compatibility report](docs/PLAY.md#report-a-compatibility-result) helps establish what works on that setup.

### Git workflow

Use a short branch per change. From a clean checkout, update local `main` before branching. If you work from a fork, add the project's remote once with `git remote add upstream https://github.com/defygravityfpv/grand-theft-drone.git`. Fetch and fast-forward from `upstream` instead of `origin` in the example below. Keep pushing the topic branch to `origin`, your fork. Begin a separate branch or worktree when the current one has unrelated work.

```powershell
git switch main
git fetch --prune origin
git merge --ff-only origin/main
git switch -c fix/red-tag-line
```

Stage the paths you changed, then review the staged list and diff before committing. Use a short commit message that describes the change a player or contributor will see. Push just your topic branch and open a pull request against the project’s `main` after the checks below.

```powershell
git status --short
git add -- maps/circuits.json
git diff --cached --check
git diff --cached
git commit -m "Smooth the Red Tag gate approach"
git push -u origin fix/red-tag-line
```

For a bug, include the build, controller or radio model, firmware if relevant, the job or location, and how to reproduce it. Screenshots from F12 on Windows are welcome. For a pull request, explain what changes for the player and how you checked it. Screenshots are particularly helpful for HUD, sign, map, or portrait changes.

Use this prompt to get a second review.

```text
Review this mod from a clean checkout using CONTRIBUTING.md.
Follow its actual entry point and run the relevant packaged tests. Reuse the
data definitions, build steps, and save format where they fit. Check any changes
to progression IDs, controls, asset provenance, and localized text. Report any
portability assumption, the checks you ran, and the checks that still need hardware.
```

In the pull request, record the player action to try, the verification commands and results, and the tested Windows or radio setup. Label modeled EdgeTX results as such. When changing assets, include a screenshot at the target display size and record where each new asset came from and how it can be redistributed.

The contribution check runs the same isolated playtest on a clean Windows runner. Use its report to confirm build, package, and automated gameplay results. Record hands-on transmitter results separately. [Contribution check](.github/workflows/contribution-check.yml)

- Keep cast, logos, product art, and dialogue original. Describe fictional characters using their in-world names and designs.
- Preserve earlier saves when editing the mission table or state. Add fields with defaults and exercise loading an older slot.
- Check a real entry point. A new mission should appear in Missions, name its requirement, and lead to the correct place. A new localization should fit menus and the smallest supported layout for color-screen EdgeTX radios.
- Introduce a new track or mission venue in `src/data/venues.lua`. Append entries to preserve existing save flags, use an existing card for a shared location, and gate spoilers with the mission. Use the caption to tell players something about the local pilots or hobby scene.
- For timed attempts, save the accepted mission and a safe starting position before the clock runs. Reload from that checkpoint with a fresh attempt. Base delays between jobs on saved playtime and award completion only after the player finishes.
- Put source changes and intentional README media in the pull request. Keep local builds, save files, save keys, personal paths, and raw diagnostic logs out of the repository.

## FPV open-source acknowledgments

- Boris B (`borisbstyle`) began Betaflight as an experimental fork of Dominic Clifton’s Cleanflight. That lineage goes back through Timecop’s Baseflight to Alexandre Dubus’s MultiWii. [Betaflight project history](https://betaflight.com/docs/wiki/guides/current/FAQ) · [Cleanflight credits](https://github.com/cleanflight/cleanflight#open-source--contributors)
- Raphael Coeffic published the EdgeTX team's first release, a touchscreen-focused fork of OpenTX. Thanks to the EdgeTX community and to OpenTX contributors such as Bertrand Songis and André Bernet, whose work built on gruvin9x and er9x. [First EdgeTX release](https://github.com/EdgeTX/edgetx/releases/tag/v2.4.0) · [OpenTX firmware lineage](https://www.open-tx.org/newradios.html) · [OpenTX credits](https://github.com/opentx/opentx/blob/2.3/CREDITS.txt)
- Alessandro Carcione (`AlessandroAU`) made the first ExpressLRS commit. Thanks to him and the community that built a fast, open radio link around Semtech LoRa hardware. [ExpressLRS initial commit](https://github.com/ExpressLRS/ExpressLRS/commit/2e05bb8450430bd0a662eb3006e84f6386bbec16) · [ExpressLRS project FAQ](https://www.expresslrs.org/faq/)
