# Arcade Cabinet Integration

Each game project owns its simulation, visuals, assets, and standalone EdgeTX tool. Its build also exports a cabinet package from those same sources. The host provides controls, display, audio, and saved records. Keep the game’s own branding in the package. The host supplies the venue name and any campaign context.

## Cabinet API v1

Export a self-contained Lua 5.3 source chunk at `dist/arcade-cabinet/<id>/arcade.lua`, with a `LICENSE.txt` beside it. Use `ultra-dot`, `flappy-drone`, or `bad-reflex` for `<id>`. Include all runtime Lua modules in that generated chunk. Keep a module's state local to its session and use direct `string.*` functions for EdgeTX. The package can include `media/<key>.bmp` and `media/<key>.wav`, with lowercase ASCII keys containing letters, digits, underscores or hyphens. Record the source version and any third-party notices in `LICENSE.txt` alongside the redistribution terms.

```lua
return {
    api = 1,
    id = "flappy-drone",
    new = function(host, seed)
        -- Start a fresh run with the project's production game code.
        return {
            step = function(self, dt, input)
                -- Advance one fixed step and report the current run.
                return levelReached, score, finished
            end,
            draw = function(self)
                -- Paint the run through host drawing calls.
            end,
        }
    end,
}
```

- `seed` is a positive 31-bit integer. `dt` is always `1/60` seconds. Use the supplied seed and time steps. Given the same sampled inputs, the same package should produce the same gameplay results.
- `input.x` and `input.y` are in `[-1,1]`, with positive values right and down. `input.throttle` is an absolute stick position in `[0,1]`, with `1` at the top. `input.action` is a boolean edge delivered on one simulation step. Field names and conventions are the same on every host.
- At `new`, `host.bestLevel` is the host's saved level for a level-based cabinet and `host.bestScore` is its saved score for a score-based cabinet. Either field can be absent. An embedded HUD can use these values for a personal-best display.
- Return integer `levelReached` and `score` in `[0,1000000]` on every step, plus boolean `finished`. The level is the furthest milestone reached in this run. Ultra Dot reports the existing survival level. Flappy Drone reports the number of gaps cleared as both level and score. Bad Reflex can report encounters completed as its level and its existing run score separately. Report the last earned values on the terminating step.
- Draw a full 480 × 320 frame through `host.fill(x,y,w,h,rgb)`, `host.line(x,y,x2,y2,rgb)`, `host.tri(x,y,x2,y2,x3,y3,rgb)`, `host.text(x,y,value,rgb,size)`, and `host.measure(value,size)`. Sizes are `tiny`, `small`, `normal`, and `heading`. Draw can be skipped or called twice without advancing gameplay.
- `host.bitmap(key,x,y)` draws a package bitmap at its authored size and returns whether it drew. Use an uncompressed 24-bit BMP with up to 12,000 pixels. Supply a procedural fallback on `false`. `host.play(key)` plays a short mono 8-bit or 16-bit PCM WAV cue when sound is available. Each media file can use up to 384 KiB. Design native scenes around one resident cabinet bitmap at a time.
- The cabinet uses the supplied host interface for input, drawing, and audio. Keep event polling, file access, settings, and verified record storage in the host. The cabinet reports results earned in the current session. The host handles ready, retry, back, firmware and RF checks, and recovery for its saved scores and unlocks. A standalone launcher owns these responsibilities for its own Tools entry and title menu.

### Bad Reflex Chapter 1

Grand Theft Drone stages the nine Chapter 1 encounters from Bad Reflex's `arcade.lua`. At the finished ninth milestone, the host shows two illustrated ending cards. The second card links to the standalone game for Chapters 2 and 3. Later-chapter code, art, and audio stay in the standalone release.

Variable Gravity created the two cabinet ending illustrations with ImageGen. The standalone card embeds a QR code for the game homepage. [Chapter 1 completion art](../assets/arcade/bad-reflex/cabinet-last-fuse.png) · [Standalone handoff art](../assets/arcade/bad-reflex/cabinet-standalone.png)

The `arcade.lua` source limit is 96 KiB. Bad Reflex 3.0 and later accept `new(host, seed, { chapter = 1, boss = boss, score = bank })` to resume an earned checkpoint. The host passes the saved seed, one-based boss number, and banked score. Earlier exports use `new(host, seed)` and start from the beginning.

Bad Reflex 3.1 supports optional `host.backdrop(key)` for static illustration behind live text. Export a complete set of uncompressed 24-bit BMP bands as `media/backdrop-<key>_<top>.bmp`. Use 480-pixel width and three-digit row numbers from `000` to `304` in 16-row steps. Include two matching overlap rows where available, up to 18 rows per band. The Windows build assembles the original 480 × 320 frame. EdgeTX ships the checked original bands and derives a 240 × 160 illustrated set from the same pixels for tighter memory. The host releases each decoded band after painting. A true return accepts the backdrop and may still be painting. Keep live text and Back usable during painting, and use the producer fallback when the callback is unavailable or returns false.

The EdgeTX host can supply `host.storyElapsed(holdTicks)` for story cards. Both times use centiseconds. Charge the card for wall time spent painting, and let the host hold the completed art until any started cue finishes. Keep combat on fixed steps and keep the story's default clock for hosts without the callback.

## Producer handoff

Implement the cabinet export in the producer checkout using the API above. Use **Arcade Cabinet Integration** when naming the feature in the producer's documentation. Keep the standalone Tools entry and package working. Reuse the production simulation and renderer through a small adapter. Make `tools/export-arcade.ps1` run with PowerShell 7 from a clean checkout and write the cabinet to `dist/arcade-cabinet/<id>/`. Run an isolated standalone package replay and an API smoke test with a stub host, including a clean restart and a normal gameplay result. Include any embedded art and audio that the game can redistribute within the package limits. Report the export command, output path, source version, and test results.

For Ultra Dot, export `ultra-dot` and report its elapsed-time levels. For Flappy Drone, export `flappy-drone` and preserve pipe collisions and one-gap-one-point scoring. Check standalone and cabinet behavior with a test pilot that uses ordinary controls across several seeds. For Bad Reflex, export `bad-reflex` and preserve the shared encounters and scoring.

## Radio launch and record verification

The native host or standalone Tools launcher checks the firmware minimum for the detected target before opening game files. It requires both RF modules to be confirmed off at startup and throughout play. Keep RTN available. Show the required firmware version or the RF settings the player needs to change. Draw the firmware block with native LCD primitives so it works without game media. On supported firmware, an RF block can show themed art with readable live text and a compact fallback.

Verify saved high scores and chapter unlocks before using them. The host owns its cabinet records and the standalone game owns its own progress. If a standalone record cannot be verified, stop at a themed error screen with an Exit control and a clear recovery step. Reopen with the last verified backup when available. Use factual, local messages. Test a normal save and reopen, rejection of an unverified record, recovery, and a clean first launch with disposable data.

## Controller compatibility

Run the cabinet with neutral, partial and full axis samples and a single action edge. The host normalizes the controller or keyboard input and owns start, retry and back. In Grand Theft Drone, all three cabinets accept Xbox-compatible XInput pads, mapped USB/HID joysticks including EdgeTX radios, keyboard controls, and the native EdgeTX controls. Reuse those normalized inputs for a Windows host. Keep device and switch detection in the standalone launcher or the host. The native host checks the firmware before loading the game. [Grand Theft Drone controls](PLAY.md#controller-and-radio-support)

For the standalone EdgeTX tools, use the physical gimbal role in all four stick modes. Support the handset's Enter or wheel click and RTN regardless of which momentary switches it provides. Verify the stock TX-15, TX16S MK3 and GX15 layouts, a color-screen EdgeTX radio with a smaller display and an STM32H7 processor, and a profile without a momentary action switch. Include RF lockout, try a normal run and retry, and record simulator and physical radio evidence separately. [Radio profile matrix](RADIO_PROFILES.md)

## Test pilots

Export the same virtual player used in the producer's gameplay tests as a developer-only `test/pilot.lua` beside `arcade.lua`. The pilot observes the live run and chooses controls at each sample. Package the policy and any adapter it needs in that file. It can use game-owned observation methods or a test adapter for the matching cabinet. Its decisions should use visible game cues, held inputs, and its existing reaction and steering limits.

```lua
return {
    api = 1,
    id = "flappy-drone",
    source_sha256 = "<SHA-256 of the exported arcade.lua bytes>",
    seed = 40503,
    sample_hz = 20,
    max_seconds = 60,
    new = function(run, seed)
        -- Read observations from this cabinet session.
        return function(dt)
            -- Return a fresh control sample in the Cabinet API format.
            return { x = 0, y = 0, throttle = 0.5, action = false }
        end
    end,
}
```

The host creates the actual game session with `seed`, calls `new(run, seed)`, and asks the pilot for the next input with a sample duration of `1/sample_hz` seconds. Use 20, 30, or 60 Hz and the same input ranges as Cabinet API v1. The pilot supplies controls. The host advances the simulation, draws the result, and saves the record. `max_seconds` bounds one run. Provide a representative seed with a passing run. Include the policy and its export tooling in the producer's contributor source inventory, with clean-checkout commands to export the pilot and check additional seeds. Keep generated pilots with their matching developer inputs outside the playable ZIPs.

To test Cup progression, use pilots that reach level 7 in Ultra Dot and clear 10 gaps in Flappy Drone through ordinary play. A Bad Reflex pilot can verify the first encounter and exit to the venue. Test the pilot against a new export when game rules change.

## Grand Theft Drone packaging

Grand Theft Drone builds and stages the cabinets in its Windows and EdgeTX packages for offline play. In Beer Goggles, the primary action opens one cabinet at a time. Grand Theft Drone shows the Back hint on the ready and result screens.

The pinned Flappy Drone v1.0.0 tree supplies the standalone skyline used during cabinet flight. The pinned export includes its own audio and renderer, and the host build supplies the renderer's playfield callback and the artwork from that same tree. Windows ships the 480 × 232 backdrop. EdgeTX keeps one 120 × 58 copy for the flight and opens it before starting the launch cue.

Each game's repository owns its source and exporter. The cabinet manifest pins the producer repository, Git source tag, and exact Git tree hash for each cabinet. A standalone release can advance independently of its cabinet pin. Keep each pinned source tag accessible, including a historical tag when the cabinet uses an earlier producer tree. [Cabinet manifest](../tools/arcade-releases.json)

For a source rebuild of a Grand Theft Drone release, run the pinned build from the checkout root with Git and PowerShell 7 available.

```powershell
.\tools\playtest.ps1 -ReleaseArcade -PublishWindows:$false
```

The build fetches each source tag, verifies its tree hash, and runs its `tools/export-arcade.ps1` in an isolated clean checkout. It stages the cabinet Lua, media, and license in the Windows and EdgeTX packages and adds compiled chunks to the standard EdgeTX ZIP. For Bad Reflex, the build selects Chapter 1 and adds the host's ending artwork from `assets/arcade/bad-reflex/`. Producer checkouts and generated exports belong in the local build workspace. The Grand Theft Drone source snapshot carries the pins and the host integration.

For an offline build, prepare Git checkouts in `.build/arcade-sources/ultra-dot`, `.build/arcade-sources/flappy-drone`, and `.build/arcade-sources/bad-reflex`. Set each `HEAD` to a commit with the pinned tree hash. Run `git rev-parse 'HEAD^{tree}'` in each checkout to compare its hash with the manifest. Cache the other inputs and add `-SkipDownload` to the command. The build verifies all three source trees and generates the cabinet exports locally. [Other build inputs](../CONTRIBUTING.md#clone-and-playtest)

To try unpublished exports, use `-ArcadeRoot` in place of `-ReleaseArcade`. Pass the directory that contains the cabinet folders. Each folder puts `arcade.lua`, `LICENSE.txt`, and any `media/` files directly under its cabinet ID. Builds for local development can use `.build/gtd-arcade` as the default folder.

Use a disposable campaign save. Walk up to each cabinet at Beer Goggles, press the primary action and start a run. Press Back or hold the radio's primary action to leave. Confirm you return to the same cabinet and that a qualifying mark persists after reopening the slot. Capt Vanny's crew requires both saved marks for the Last Pack Cup. The standalone games keep their own score files.

## Crew marks and house records

| Cabinet | Crew mark | Posted record |
| --- | --- | --- |
| Ultra Dot | Enter level 7 after 66 seconds of survival | Capt Vanny, level 30. Botshredder, 18. Spider Streamer, 16. |
| Flappy Drone | Clear 10 gaps in one run | Capt Vanny, 90 gaps. Botshredder, 34. Spider Streamer, 32. |
| Bad Reflex | Free play through Chapter 1 | Personal score |

Each qualifying cabinet shows five house scores alongside your own best. Reaching 30 earns the house challenge result in either game. Vanny's 90-gap Flappy Drone score is a separate stretch record.

On the Flappy Drone hero screen, move the height control to see the practice drone respond. Press **Start** when you're ready for a scored run.
