# Share a Grand Theft Drone support report

One line is enough to start a bug report. Reply in the /r/fpv launch thread, reply by email or DM if we’re already in touch, or use the [GitHub bug form](https://github.com/defygravityfpv/grand-theft-drone/issues/new?template=bug-report.yml).

> Game version | Radio and firmware, or Windows and controller | What you did and what happened

If you have **GTD-support.txt**, attach it to your email, DM, or GitHub issue. The game writes it locally.

- **Windows**. Choose **Settings → Diagnostics → Open support folder** from the title or Pause menu. If startup fails, press **Win+R**, enter `%LOCALAPPDATA%\Variable Gravity\Grand Theft Drone`, and attach **GTD-support.txt**. If you launched with `--saves`, look in that folder.
- **EdgeTX**. **Settings → Diagnostics** shows the report location and can test the radio's storage and feedback. If the launcher displays **Report: GTD-support.txt**, give it a moment to write the report before pressing **RTN**. Connect the transmitter in **USB Storage** mode, open **SCRIPTS → GTD**, and attach **GTD-support.txt** if present.

If the game cannot start, extract the optional launch check ZIP to the root of your radio storage. Open **GTD Launch Check** from Tools on your RF-off model to see firmware, RF, and stick readings. Press **OK** to test storage and vibration. The check plays a cue if the game sound file is present. [Optional EdgeTX launch check](https://github.com/defygravityfpv/grand-theft-drone/releases/latest/download/Grand-Theft-Drone-EdgeTX-Diagnostics.zip)

The report uses fixed fields such as build, controller class or radio model, display size, status, and failure stage. It excludes save data, contact details, device IDs, keys, file paths, and raw errors. Share this report instead of older logs, save files, or the private signing key.

Start with **status**, **stage**, and **reason**. After a restart, check the retained **last crash** fields on Windows or **last failure** fields on EdgeTX. For startup trouble on a radio, check **compatibility** and **display** first. A firmware freeze or power loss can leave the last completed report.

For a controller issue, describe the control you moved and what you expected. On EdgeTX, the report shows the action, launch, map and puzzle bindings the game resolved, including fallbacks and missing stick axes. On Windows, check `device` and `usb_hid` to see whether a requested USB joystick was found. The USB axis and button fields show the parsed assignments in the order named by each field. The report omits device IDs, custom input names and input history.

For an EdgeTX art or stutter report, reproduce it and then open **Pause** before connecting USB storage. The report samples world bitmap reads, successes, misses, memory guards, deferred requests, and the lowest observed free heap. It also includes peak draw calls and longest rendered frame gaps separately for walking and drone flight. These fields contain counts and timings. They carry no save or location data.

If the launch screen requests an EdgeTX update, note the detected firmware and required version. For a missing illustrated screen on supported firmware, include the `.gtr` entry from **Image Status** or `gtd-image.log`. [Firmware requirements](RADIO_PROFILES.md#verify-a-radio)
