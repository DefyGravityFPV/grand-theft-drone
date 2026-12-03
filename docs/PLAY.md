# Play Grand Theft Drone

[Home](../README.md) · [City guide](CITY.md) · [Build it yourself](../CONTRIBUTING.md)

Download the platform ZIP from [GitHub Releases](https://github.com/defygravityfpv/grand-theft-drone/releases) when a playtest is posted. The playtest ZIPs contain the runnable game and its assets. To build them from a checkout, follow the [build guide](../CONTRIBUTING.md).

## Play on Windows

Extract `Grand-Theft-Drone-Windows.zip` and open `GrandTheftDrone.exe` inside the extracted folder. The 64-bit Windows build runs the same Lua simulation as the radio build, in a resizable window. Keep the executable, Lua runtime, and assets together.

The first launch opens with a silent four-shot tour of LiPo City. Press the primary action to skip it, or choose **About → Replay opening** from the title menu. The cover follows with a four-second music cue when music is enabled. If the game detects a radio output or save verification problem at startup, the warning appears before the title menu.

For a crash or display problem, attach **GTD-support.txt**. The game writes it locally and leaves out identifiers, file paths, and raw errors. [Find the support report](SUPPORT.md)

An Xbox-compatible **XInput** controller works over USB or Bluetooth. Either stick moves in the city, on the e-bike, and in flights with automatic height and camera direction. Prompts follow the active controller or keyboard.

| Action | Keyboard | Xbox |
| --- | --- | --- |
| Walk or fly with automatic camera direction | W A S D | Either stick |
| Move during filming and freestyle | W A S D | Right stick |
| Aim the flight camera | Left / Right or Q / Z. Hold Shift for fine aim. | Left stick sideways |
| Summon or dismount the e-bike outdoors | E or Enter | A |
| Ride the e-bike | W A S D or Q Z R V | Either stick |
| Interact, advance dialogue, select, close results | E or Enter | A |
| Launch, or return and land | F | Y |
| Map | M | View |
| Pause or back | Esc | Menu or B |
| Browse menus | Arrow keys | All four D-pad directions or either stick |
| Drive an RC buggy or crawler | W for power, release to brake, A / D steer | Left stick up for power, center or down brakes, right stick sideways to steer |
| Fly an RC airplane | A / D bank, S pitches up, W pitches down, R / V change power | Right stick banks and pitches. Left stick up adds power, center or down cuts it. |
| Metrics or screenshot | F3 / F12 | |

In the Xbox city map, D-pad Up and Down change zoom. Left and Right pan when zoomed in. The right stick pans freely and the left stick can also change zoom.

Windows saves and F12 screenshots live in `%LOCALAPPDATA%\Variable Gravity\Grand Theft Drone`. Replacing the extracted game files or unpacking a new build in another folder keeps all three slots and their verification key. **Pause → Main menu** saves your current slot and returns to the title. **New game** lets you start in another slot or confirm replacement of an occupied slot.

Drone, RC car, Cinewhoop, and Mavix controls appear the first time you use each type. Replay any tutorial from **Controls** at the title screen or **Pause → Settings → Controls**. The diagrams show your current bindings.

Save slots are signed for the installation that created them. On Windows, the game also binds them to the computer when a valid firmware UUID is available. The game keeps that identifier out of files and reports. EdgeTX uses a key created on first run. Back up the whole game save folder for your own recovery and share only the support report.

Finish Holt's interview before visiting the Part 107 desk. Use the right stick or menu keys to highlight an answer and press your action button. On radios with four maintained **SA–SD** switches, flipping one to either end answers **A, B, C, or D** immediately. The middle positions are ignored. Press the indicated action button after the feedback to continue. Score **4 of 5** to pass. Each attempt draws five questions from a bank of fifteen and shuffles the choices. If you leave midway, come back to finish the same attempt. A failed attempt opens again after **12 seconds of play**.

Enter **Reverneau Aerial Academy** at East Ridge Terrace and ask **Gaspard Reverneau** about camera gigs. Talk to JB at his FPV shop and choose **Buy drones** to get the **DJX Mavix 8K** for **$575**. Pass Part 107 to take Gaspard's commissions. Follow the side-job marker to each launch pad. Use the right stick for travel and left yaw for framing. The outer bullseye ring marks the capture zone, and the inner ring marks its center. In the listing job, hold the house in frame and press the action button when the shutter prompt appears. Use the Flight control or **Pause → Return + land** to end a listing flight early. In the survey, the camera points down and captures an overlapping still when you settle at each bullseye. Land to deliver your footage and get paid. Gaspard lines up the next client after two minutes of active play.

After First Flight, talk to JB and choose **View JB’s work orders**, or use **Missions → Side jobs** to route to the work-order board. JB stocks two orders at a time across both queues. If the board says **Come back later**, head out and play for a while to give him time to restock. Use Back any time before you finish an order to return to the board and keep that slot available. Reopening an order gives you the same board or packs. Clean bonuses reward a correct first pass on the ticket.

Use the wire colors, sleeves, and board markings to figure out where each wire goes. The first **Bench Queue** order has a steadier iron and a wider aiming area. Later orders ask you to counter stronger drift with the right stick. Solder both ends of each wire, then test the board. JB reports continuity and Chuggy-FPV explains each misplaced color. Center on each marked joint and press action to desolder it before reconnecting.

**Charge Queue** uses left/right for steps of 0.1 A and up/down for 1.0 A. Match the rate on the order and round the current down to the nearest 0.1 A before pressing action. Expect Fire Bomb and Spicy Pillow packs. Your first three completed jobs are standard 1C orders. Later jobs vary the packs and mix standard orders with 1.5C and 2.0C rush orders. JB pays when you hand in all three packs and adds a bonus for a clean pass.

### Use a real EdgeTX radio over USB

The Windows ZIP includes the shared **EdgeTX Games** template for the **TX-15 in Mode 2**.

1. Connect the radio in **USB Storage** mode. Merge the extracted `TEMPLATES` and `IMAGES` folders into the radio's storage, then eject it. [Shared EdgeTX setup](https://github.com/DefyGravityFPV/game-portfolio/blob/main/edgetx/README.md)
2. On the radio, open **Manage Models → New → New Model**. Open the **EdgeTX Games** folder and choose **EdgeTX Games** inside it. Confirm the new model is active. Copying a template updates the choices for new models. A model created earlier keeps its own settings. In **Model Setup**, confirm both RF modules are **Off** and **USB Joystick** is **Classic**.
3. Unplug and reconnect the radio in **USB Joystick** mode. In Windows, run `joy.cpl` and open the radio's **Properties → Test** page. Move each stick and flip **SA–SF** between their ends. Look for buttons 1–12, in up/down pairs. The middle position of a three-position switch leaves its pair dark.
4. In PowerShell, open the extracted Windows game folder and launch the matching TX-15 preset.

```powershell
.\GrandTheftDrone.exe --radio tx15
```

The preset uses Windows’ legacy USB HID joystick input (WinMM). Its default is slot 0. Add `--joystick 1` if your radio is in the next slot. The template sends aileron, elevator, throttle, and rudder on CH1–4. The preset reads those as `X,-Y,Z,V`. CH9–20 carry the switch buttons in order. If Windows shows the sticks only, look at CH9–20 in the radio's channel monitor. If those channels move, recheck Classic mode and reconnect USB. If they stay flat, select the new model and verify its mixes. [EdgeTX WinMM mapping](https://manual.edgetx.org/edgetx-how-to/joystick-mapping-information-for-game-developers#windows-multimedia)

On the TX-15, tap **SF** to act or hold it to pause or go back. Flip **SA** down/up to open/close Missions, **SB** for the Drone backpack, **SC** for the map, and **SD** to launch/return. Start with the throttle fully lowered before driving an RC car. The keyboard shortcuts **E**, **F**, **M**, **J**, **I**, and **Esc** also work.

You can reuse a copy of an RF-off simulator model with the TX-15 preset if its axes and all six button pairs match. To add the switch pairs in Classic mode, use a +100% MAX mix gated to one switch end on each channel. Set SA up/down on CH9/10, SB on CH11/12, SC on CH13/14, SD on CH15/16, SE on CH17/18, and SF on CH19/20.

For a different mapping, check the axes and buttons in `joy.cpl` and set them directly. The four axis entries are right horizontal, right vertical, left throttle, and left yaw. WinMM accepts `X`, `Y`, `Z`, `R`, `U`, `V` or indexes `0`–`5`. Prefix an axis with `-` to reverse it. The optional four button numbers map Action, Flight, Map, and Back in that order. Use `0` for a keyboard shortcut. Adjust this example to match your model.

```powershell
.\GrandTheftDrone.exe --joystick 0 --axes 'X,Y,-Z,R' --buttons '1,2,3,0'
```

Check that pushing the right stick forward moves up on screen and raising the throttle applies power in an RC car. If a mapping needs help, include your radio, firmware, and `joy.cpl` observations in your report.

### Stream to OBS

1. Start the Windows build and leave its window open.
2. In OBS, add **Window Capture** and choose **Grand Theft Drone**. Resize the game window or fit the source to the scene before you go live. [OBS Window Capture](https://obsproject.com/kb/window-capture-sources)
3. Add **Application Audio Capture** for the game if that source is available. Otherwise, use **Desktop Audio**. Add your microphone separately and check the mixer with a short recording. [OBS application audio](https://obsproject.com/kb/application-audio-capture-guide)

## Play on EdgeTX

1. Back up the transmitter’s storage. Extract `Grand-Theft-Drone-EdgeTX.zip` at the root of the SD card or the radio’s internal storage volume, depending on the model. Eject the volume before disconnecting.
2. Select a game model with both RF modules off.
3. Launch **Grand Theft Drone** from **SYS → Tools** and choose a save slot. In the newer layout, look under **Tools → Apps**. The game's **Settings → Diagnostics** shows the RF state and live stick readings and can test storage, sound, and vibration.
4. Tap **OK** (press the wheel) or **SF** for the action shown on screen. Hold either for about a second during play to open **Pause**, where you can pick a mission, change settings, or review controls. Move through the menu with the right stick or wheel and tap to select. Choose **Continue** or press **RTN** to return to play. On the TX-15, use **SC down** to see the city and your route, then **SC up** to close the map. **SD down** launches your equipped drone when available. Move it with the right stick, then flip **SD up** to return and land. If you opened the map through Pause, go back through the menu. Replay these instructions under **Controls → Radio quick guide**.

The EdgeTX game ZIP includes the shared **EdgeTX Games** model template for the **TX-15 in Mode 2**. Open **Manage Models → New → New Model**, then select the **EdgeTX Games** template inside the **EdgeTX Games** folder. Before playing, confirm the new model is active and that **Internal RF** and **External RF** both show **Off** in **Model Setup**. You can also reuse an existing game or simulator model with both RF modules off.

If **RF CHECK FAILED** appears, Grand Theft Drone suggests an existing RF-off model by name when it finds one on the card. Press **RTN**, select an RF-off model in EdgeTX, and reopen the game. The game checks the live radio state when it starts and leaves model selection to you.

The **TX** icon shows the transmitter’s own battery. In flight, **BATT** shows the drone pack. The mark in the bar is the current return reserve, which grows if you fly farther away. An empty pack ends the attempt and can cost a recovery fee. Landing or recovering your drone fits a fresh pack automatically.

In the full map, use left yaw or the wheel to switch between City, District, and Local. Zoom in from City, then use the right stick to pan. Tap **OK/SF** for a location list.

On a street or sidewalk, tap **OK** or **SF** to summon and mount your e-bike. Tap again to dismount and put it away. The mounted blue line leads to a curb near your tracked objective. For free flight, use **SD** on the stock TX-15 or your mapped flight switch. If the radio has no dedicated flight switch, select **Launch** in the **Drone backpack**.

To install from the checkout on Windows, connect the radio in USB Storage mode and run this from PowerShell. Replace `F:` with the radio's drive letter if needed.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\install-edgetx.ps1 -SdRoot F:
```

The same command picks the latest build that passed `tools/playtest.ps1`. If there are no verified playtest builds, it uses the direct build in `dist/EdgeTX`. Pass `-OutputRoot` with a specific build directory to select it. The installer verifies the files and ejects the radio when done. Use `-NoEject` to keep it mounted or `-WhatIf` to preview. The `.\tools\install-edgetx.cmd` wrapper also supports automatic detection when only one EdgeTX storage drive is mounted.

To update the EdgeTX game, merge the new ZIP’s files into the existing SD folders. Keep `SCRIPTS/GTD` on the card. All three slots, their backup copies, and the verification key live there. For a private backup, copy the entire folder.

### Controller and radio support

**Radio firmware.** The on-radio build requires firmware that supports Lua 5.3. EdgeTX introduced Lua 5.3 in 2.11. Use a firmware version supported for your exact radio. [EdgeTX Lua versions](https://luadoc.edgetx.org/latest/api-overview/version-libraries/) · [Supported EdgeTX radios](https://edgetx.org/supportedradios/)

**The on-radio release targets color-screen EdgeTX radios with STM32H7 processors.** The maintainer has played on the TX-15. Other radios in that class are community playtest targets. Automated checks cover display sizes of **480 × 272**, **480 × 320**, **800 × 480**, **320 × 240**, and **320 × 480**. These checks exercise layout and input. Graphics Detail and Crowd Density offer lighter settings. [Game compatibility list](../README.md#faq) · [EdgeTX hardware table](https://edgetx.org/edgetx/latest/hardware/stm32-platforms/) · [Physical radio check](#physical-radio-check)

The game requires **EdgeTX 2.12.3 or newer**, with higher minimum versions for some radio models. The same check runs in Companion. If the firmware is below the required version or the check fails, the sunset upgrade screen shows the minimum before the game opens any files. Press **RTN** to exit. [Model-specific firmware requirements](RADIO_PROFILES.md#verify-a-radio) · [EdgeTX update instructions](https://manual.edgetx.org/installing-and-updating-edgetx) · [EdgeTX bitmap fix](https://github.com/EdgeTX/edgetx/pull/7509)

On a 480 × 320 display, the game draws full-detail art in small strips at 1:1. A low-memory session can use the compact recovery art. **Settings → Diagnostics → Image Status** shows the selected format and recent loads.

The TX-15 and TX16S MK3 guides use separate RadioKing illustrations. Jumper T15 Pro and T15-H7 share a JumpShark illustration. Each shows the Mode 2 throttle down. The game's live control labels follow your bindings and its radio badge follows the EdgeTX target. Stock firmware can share a target between a base radio and its MAX edition. Other supported targets use a diagram with their mapped controls, including FlyGuy for FlySky and iFlying for iFlight. When playing on Windows with an Xbox controller, the guide shows the Xbox layout. [Radio profiles and research](RADIO_PROFILES.md)

| Windows input | How to use it |
| --- | --- |
| Keyboard | Ready on launch. |
| Xbox-compatible XInput pad | Ready when Windows connects it. |
| EdgeTX USB Joystick or compatible HID radio | Mode 2 TX-15 preset or manual USB axis and optional button mapping. |

The Beer Goggles cabinets use the same action and back bindings. On Xbox, steer Ultra Dot and Bad Reflex with either stick or the D-pad. In Flappy Drone, set height with the left stick or adjust and hold it with D-pad Up and Down. Moving the left stick takes over again. A radio running EdgeTX uses the physical right gimbal to steer and the left vertical axis for Flappy Drone. Center any non-centering steering axis before starting. In Windows USB mode, these roles follow your USB axis mapping. On keyboard, use **WASD** to steer, **W/S** to adjust height, **E** or **Enter** to act, and **Esc** to leave.

The city and flight controls assume **Mode 2**. The right gimbal handles walking and drone travel. Left yaw strafes on foot and aims the camera in filming and freestyle. **Controls** shows the actual action, launch and map bindings and lets you cycle through the detected switches. A momentary map switch toggles the map with each press. **OK** and the on-screen action prompt handle contextual launch and return. **Pause → Map** works with or without a map switch.

On a stock TX-15 or Jumper T15 Pro/H7, tap **SF** for action and hold it to pause. The TX16S MK3 and GX15 use **SH** for the same shortcut. On these five targets **SD down/up** launches or returns the drone. The game can use another reported spring switch or keep **OK** as the action. If a flight switch is missing or unsuitable, it tries a spare maintained switch. The archive and Part 107 use the ends of **SA–SD** when all four are maintained. The right stick works on radios such as the PA01 and GX10 with a spring switch in that group. [Model-by-model switch layouts](RADIO_PROFILES.md#what-the-controls-mean) · [EdgeTX switch metadata](https://luadoc.edgetx.org/latest/api-reference/switches/get-switch-info/)

### Report a compatibility result

Open the game, try moving and opening **Pause → Settings**, and fly JB's lesson if you have time. Try saving and reopening once you land. If you hit a problem early, report the last step that worked. Successful runs help too.

Reply in the /r/fpv launch thread with one line, or use the GitHub form if you have steps or screenshots to share. Include the game version, your radio or controller model, firmware or Windows version, and whether you played on the radio, in Companion, or on Windows. [Compatibility report form](https://github.com/defygravityfpv/grand-theft-drone/issues/new?template=compatibility.yml)

> Game version | Setup, firmware or OS, and how you played | What you tried and what happened

### Physical radio check

1. On a disposable save, cold-start the package with both RF modules off. Check that the opening, title, and save-slot screens respond to OK and RTN.
2. Use the in-game Controls guide to check the sticks, action, map, backpack, and flight bindings. Confirm that the graphics and text stay readable in the language you play in.
3. Complete JB’s lesson through launch, flight, landing, and recap. Check sound and vibration with both enabled. Exit to EdgeTX, reopen, and verify the slot resumes.
4. For a performance report, run **Settings → Diagnostics → Performance benchmark** for **Dense Downtown** and **Drone flight**. Note the game build, radio firmware, graphics detail, crowd density, and what happens when you return to the world. [Support report instructions](SUPPORT.md)

### Run in EdgeTX Companion

Use a simulator build for your transmitter. Start with a disposable, initialized radio profile and a scratch copy of the corresponding SD card. Merge the EdgeTX game ZIP into that SD folder. In the simulator’s **Startup Options**, select **SD Path** and point **SD Image Path** at the scratch root. If you start from a blank folder, initialize **RADIO** and **MODELS** for the scratch radio in **Folder** mode first. Select **Mode 2** with a springless left throttle and centered other axes. Open the game from Tools as on the radio. [Companion simulator startup source](https://github.com/EdgeTX/edgetx/blob/v2.12.5/companion/src/simulator.cpp) · [Official SD files](https://github.com/EdgeTX/edgetx-sdcard/releases)

If using a USB radio with Companion, use its simulator joystick setup to bind the gimbals and switches. OBS can select the simulator window via **Window Capture**. The standalone Windows build provides the shorter path to a stream.

## First flight and moving around

Find Bot, meet Spider, then head to JB’s shop. The game introduces the map when Bot sends you to JB, the Drone backpack when you get the Tiny Whoop, and Missions after First Flight. The backpack shows your owned drones and their upgrades. After First Flight, talk to JB at his FPV shop and choose **Buy drones** to add a new frame. The Missions board points you to **Discover Reddit Park** and gives you paid work and optional flights to choose from. Finish the picnic group’s conversation to unlock Vega’s first Red Tag race. The next main mission tracks itself once its requirements are met and your current route is clear.

| Control | Missions | Drone backpack | City map | Action | Back |
| --- | --- | --- | --- | --- | --- |
| Stock TX-15 | SA | SB | SC | OK or SF | RTN |
| Xbox | LB | RB | View | RT or A | LT or B |
| Windows keys | J | I | M | E or Enter | Esc |

On maintained radio switches, flip down to open and up to close. SD still launches and returns the drone. If your radio lacks dedicated switches, the same screens are in Pause. Open **Settings → Controls** to replay each lesson. Use **Conversations** for optional chats and **Map → Zoom** for wider views.

The game calls recognized RadioMaster handsets **RadioKing**. It adds RGB to the diagram when firmware reports a distinct MAX identifier. Stock TX-15 firmware reports the same handset ID for both editions.

On EdgeTX, hold OK or SF to open **Pause → Settings → Save & exit**, including during a tutorial. On Windows, close the game window to save. Story waits use time played in the game. After an interruption, a timed flight or trial starts fresh at its launch point, and Rush Delivery restarts at pickup. A power cut recovers the most recent completed checkpoint.

The **Main story** tab in **Pause → Missions** shows what unlocks the next chapter. Move the right stick left or right, use the D-pad or arrow keys, or tap a tab to see **Side jobs** and **History**. The two working tabs keep up to three recent first clears between them and leave repeatable paid work available. History shows all completed missions. Use the active objective or track a side job when you want the map to guide you there.

Tracking a mission, replay, or conversation replaces the current destination. Accepted jobs and their progress are still there when you return to them.

Timed FPV and RC courses show the local podium and your place after a finish. **Pilot career → Track records** lists your saved times and each course's full standings. Replay an eligible completed course from **Missions → History**.

The **Music** setting controls the opening cue and the jukebox. The opening cue plays once when the cover appears. At Beer Goggles, walk up to the RGB jukebox and choose **Play jukebox** for a free track.

The Beer Goggles cabinets offer free play in Ultra Dot, Flappy Drone, and Bad Reflex when those games are included in the build. Walk up to a cabinet and use the primary action. In Flappy Drone, position the left stick to set the quad's height. On keyboard, hold W or S to adjust it. Back returns to the bar. Your cabinet records and crew marks belong to the current campaign slot.

Bad Reflex includes the nine bosses of Chapter 1. After the final boss, advance to the second end card for the QR code. Play Chapters 2 and 3 in the [standalone game for EdgeTX](https://github.com/DefyGravityFPV/bad-reflex).

Music, sound effects, haptics, language, units, graphics and control settings apply to all three slots. Edits in Settings save independently of campaign progress. On upgrade, the game starts with the first verified legacy slot's preferences, in slot order. On EdgeTX, shared preferences live in `/SCRIPTS/GTD/gtd-settings.cfg`.

On a fresh EdgeTX installation, the game picks up the radio's menu language when a matching game translation is available. It also uses the radio's metric or imperial setting. Change either in the game's **Settings** at any time. Those choices stay with the game across slots and restarts. [EdgeTX radio settings API](https://luadoc.edgetx.org/latest/api-reference/system/get-general-settings/)

**Wide camera** pulls back the gameplay view. **Long camera aim guide** extends the lines you see while framing supported shots. Use the full map's own zoom to see more of LiPo City.

Follow the blue dashes while walking and the solid blue line while riding. For an off-street objective, look for **Dismount here** at the curb and its square icon on the map. The footer shows the distance to that curb. Dismount there to resume the walking route. If you walk for a while, a brief prompt suggests using the e-bike. The sidewalks end at both bridges. Cross on the e-bike.

The first summon in each save opens the e-bike intro. Complete a short ride with either Xbox stick, the right radio stick, or **WASD** before normal actions resume. Dismount for doors, conversations, and chores. For **Rush Delivery**, collect the timed parts while mounted, then dismount at JB's to hand them over.

On the full map, step between City, District, and Local views with left yaw, **Q/Z**, or the wheel. City View fits the whole map. Pan the District and Local views with the right stick or **WASD**. Tap OK or SF to open **Places**. Pick a landmark or the crosshair location, or recenter on your pilot. On a touchscreen, tap the map to set a waypoint directly.

Cyan door icons mark accessible buildings and interior exits. Tap a door on a touchscreen to route to the entry zone. Use the action button when the footer shows **Enter** or **Exit**.

A speech icon identifies nearby talkable characters and a gold marker identifies the active contact. In filming and freestyle, aim with left yaw. During races, fly the line with either Xbox stick or the right radio stick and let automatic altitude do its work.
