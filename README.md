# nest-pico-chime

A custom indoor chime for a **wired Google Nest doorbell**, built from a Raspberry Pi Pico 2 W, an I²S amplifier and a speaker, in a 3D-printed box recessed into the wall. It listens to the existing doorbell circuit without touching the Nest's power, runs off its own small transformer, plays your own sounds, turns the volume down at night, lights a NeoPixel ring on each ring, and can send a webhook.

![Installed](docs/renders/installed.png)

| Faceplate off | Exploded |
|---|---|
| ![Internals](docs/renders/internals.png) | ![Exploded](docs/renders/exploded.png) |

| Back of the faceplate (NeoPixel ring) | From behind the wall |
|---|---|
| ![Ring pocket](docs/renders/ring_pocket.png) | ![Back](docs/renders/back.png) |

> Prefer to keep your NuTone KA-10 mechanical chime? See [Option B](#option-b-keep-the-nutone-ka-10-in-a-recessed-box): a recessed box for it with standard wiring and no electronics.

> The speaker, the NeoPixel ring and the boards in the model are **placeholders**. See [Open questions](#open-questions) for the measurements still needed.

## How the Nest "puck" works, and why that matters

The chime connector (the puck) is a switch wired **across** the old chime's `TRANS` and `FRONT` terminals. Google's patent for it, [US20220237993A1](https://patents.google.com/patent/US20220237993A1/en), says:

> "While the bypass switch in switch circuitry 142 is closed, lines 108 and 110 are connected (electrically coupled), thereby bypassing the chime 130 … Conversely, when the bypass switch is open, current flowing through lines 108 and 110 must pass through the chime 130 (e.g., through the solenoid 132), thereby causing the chime 130 to be activated."

So there are two consequences:

1. **Sensing is easy.** When idle, the puck shorts `TRANS`–`FRONT`, so there is about 0 V across them. When someone presses the button, the puck opens and the transformer voltage appears across them. This project puts an AC optocoupler where the chime solenoid used to be.
2. **You cannot power the Pico from the doorbell circuit.** The chime terminals are shorted most of the time, and anything put in series with the loop takes power away from the Nest. The box gets its own transformer instead (see [Power](#power)).

The puck stays installed. This project replaces only the old chime mechanism.

## Wiring

Two separate pairs of wires come into the box. They never connect to each other.

```
 EXISTING DOORBELL LOOP (untouched)

 doorbell transformer ───────────── TRANS ──┐
                                           puck ──► SENSE pair (from TRANS + FRONT)
 doorbell transformer ── Nest ───── FRONT ──┘

 NEW POWER (attic)

 120 V circuit ── 12/2 ──► junction box + 16 VAC transformer ──► POWER pair (18/2)

 CHIME WALL BOX

 SENSE pair ──► H11AA1 opto ──► Pico          POWER pair ──► bridge ──► buck ──► 5 V
```

The puck stays on the old chime's `TRANS` and `FRONT` terminals. If the wall box isn't going where the old chime is, run an 18/2 from those two terminals to the box. Disconnect the old chime's coil (or remove the mechanism) so only the new chime rings; the opto takes its place in the circuit.

```
 POWER ── KBP206 bridge ──┬── 1000 µF 50 V ──┐
                          │                  │
                         (+)── D36V28F5 VIN  (−)── GND (common)
                                  5 V OUT ──┬──► MAX98357A VIN
                                            ├──► NeoPixel ring 5V   (+ 470 µF across 5V/GND at the ring)
                                            └──► 1N5817 ──► Pico VSYS (pin 39)

 SENSE ── 2.7 kΩ ½ W ── H11AA1 pin 1      H11AA1 pin 5 (C) ──► GP15 (pin 20) + 10 kΩ to 3V3 OUT (pin 36)
 SENSE ─────────────── H11AA1 pin 2       H11AA1 pin 4 (E) ──► GND,  pin 6 (B) not connected

 I²S:  GP10 (pin 14) ──► BCLK    GP11 (pin 15) ──► LRC    GP9 (pin 12) ──► DIN
       MAX98357A SD and GAIN unconnected (mono mix, 9 dB);  speaker on + / −

 RING: GP16 (pin 21) ── 330 Ω ──► NeoPixel DIN      GND ──► NeoPixel GND
```

Notes:

- **Opto resistor:** 2.7 kΩ gives about 8 mA peak at 16 VAC and about 13 mA at 24 VAC, well under the H11AA1's 60 mA limit. It dissipates about 0.2 W only while the button is pressed. The H11AA1's minimum 20 % CTR easily pulls down the 10 kΩ pull-up.
- **Low sense current** is deliberate. One person who built a similar project [reported](https://electronics.stackexchange.com/questions/435778/interfacing-with-a-nest-hello-chime-connector-module) that their puck stuck closed after a month of their circuit drawing heavy current through it. This design draws only a few mA through the puck, but it is the first thing to check if the Nest starts acting up.
- **Isolation:** the opto keeps the doorbell loop and the new transformer electrically separate. Don't connect GND, or either power wire, to `TRANS` or `FRONT`.
- **The Schottky diode on VSYS** lets you plug in USB while the box is powered, which the Pico datasheet allows when VSYS has a diode.
- **NeoPixel ring:** the faceplate is removable, so join the ring's three wires to the bay with a small 3-pin connector (JST-PH or similar) and leave some slack. The 3.3 V data signal usually drives a ring at 5 V fine over a short wire.
- **Pico W vs Pico 2 W:** both work. Pico 2 W has more flash, which leaves room for more sounds.

### Before you wire anything, measure

With a multimeter on AC volts:

| Where | Button idle | Button pressed |
|---|---|---|
| Chime `TRANS` ↔ `FRONT` | about 0 V (puck closed) | most of the doorbell transformer's voltage |
| New transformer, low-voltage screws | about 16 V (a little more with no load) | unchanged |

If `TRANS`↔`FRONT` is not about 0 V when idle, stop and work out why before you connect the opto.

## Power

The box runs from its **own** 16 VAC transformer in the attic, so the Nest keeps its doorbell transformer to itself. Google [requires](https://support.google.com/googlehome/answer/12153643?hl=en) "a transformer that is rated for 16-24 V AC, 10-40 VA" for the doorbell, and nothing here draws from that.

**120 V side (attic junction box):**

- Extend an existing circuit with **12/2 with ground**. 12 AWG is fine on a 15 A or 20 A breaker. If the circuit you tap is wired in 14 AWG, it must be on a 15 A breaker.
- Splice only inside an existing accessible box (outlet or junction box), never in the cable run.
- The new junction box has to stay accessible and covered. Clamp the cable at the box and staple it within about 12 in. of it. Connect the ground.
- Mount a **listed Class 2 doorbell transformer** on a knockout of that box. The 120 V leads connect inside the box; only the low-voltage screws are outside.
- Check whether your area needs a permit. If you'd rather not work on mains, this part is a short job for an electrician. Everything after the transformer is Class 2 low voltage.

**Low-voltage side:**

- **Transformer:** 16 VAC, 10–20 VA. The box needs about 0.5 W idle and 4–5 W at peak (amp plus ring). 16 V is better than 24 V here: the rectified DC is about 23 V instead of about 34 V, so the buck runs cooler and has more margin.
- Run **18/2 bell or thermostat wire** from the transformer to the box.
- **Buck converter:** the Pololu D36V28F5 accepts 5.3–50 V and delivers 3 A or more. Don't use MP1584 modules.
- **NeoPixel current:** each LED can draw about 60 mA at full white. The firmware defaults to 30 % brightness. Raise `CHIME_LED_BRIGHTNESS` only if the buck and wiring can carry it.

**No attic run?** Power the Pico from a USB adapter instead. Connect MAX98357A VIN and the ring's 5V to the Pico's VBUS (pin 40), leave out the bridge and buck, and keep the opto exactly as shown.

## Parts

| Part | Notes |
|---|---|
| Raspberry Pi Pico 2 W (or Pico W) | CircuitPython 9.x or later |
| Adafruit MAX98357A I²S amp (#3006) | about 3 W into 4 Ω at 5 V |
| Speaker, 4–8 Ω, 2–3 in | yours; set its size in the SCAD file |
| NeoPixel ring (WS2812 / SK6812) | yours; set its size in the SCAD file and its LED count in `settings.toml` |
| 16 VAC 10–20 VA Class 2 doorbell transformer | box-mount type |
| Junction box, cover, cable clamp, 12/2 with ground | attic power |
| 18/2 bell or thermostat wire | power pair, and sense pair if the box isn't at the old chime |
| Pololu D36V28F5 | 5 V step-down, 50 V max input |
| KBP206 (or DB107) bridge rectifier | |
| 1000 µF 50 V and 470 µF 10 V electrolytics | input filter; ring supply |
| 1N5817 Schottky diode | VSYS OR-ing |
| H11AA1 AC-input optocoupler | |
| 2.7 kΩ ½ W, 10 kΩ, 330 Ω resistors | opto input, pull-up, ring data |
| 3-pin JST-PH (or similar) connector | ring to bay, so the faceplate stays removable |
| 3×4 cm perfboard, terminal block or lever nuts | |
| 8 × 6×3 mm neodymium magnets | faceplate |
| 2 × M3×50 screws | swing ears |
| 4 × M3×8 self-tapping screws, foam tape | baffle and gasket |

## Firmware

CircuitPython, in [`firmware/`](firmware/).

1. Flash CircuitPython for your board from circuitpython.org.
2. Copy `code.py`, `chime_logic.py`, `net.py`, `ring.py` and the `sounds/` folder to the `CIRCUITPY` drive.
3. Install the libraries: `circup install neopixel adafruit_connection_manager adafruit_ntp adafruit_requests`. Without `neopixel` the ring stays off; without the others the Wi-Fi features are off. The chime works either way.
4. Copy `settings.toml.example` to `CIRCUITPY/settings.toml` and edit it.

What it does:

- **Press detection:** the opto output pulses at 120 Hz during a press. A press counts once the signal has held for `CHIME_MIN_PRESS_MS`, and one ring per press is guaranteed. Presses inside `CHIME_COOLDOWN_MS` are ignored.
- **Sounds:** a file name from `/sounds` or `random` (it won't play the same one twice in a row). Three synthesized sounds are included: `dingdong`, `westminster` and `modern`. To add your own, run `tools/convert_sound.sh song.mp3 firmware/sounds/song.wav`. Sounds must be 22050 Hz, mono, 16-bit WAV; anything else is skipped at boot with a message.
- **Quiet hours:** `CHIME_QUIET_START`/`END` lower the volume to `CHIME_QUIET_VOLUME`. The clock comes from NTP, with US daylight saving applied. If there is no Wi-Fi, quiet hours are off and it rings at full volume.
- **NeoPixel ring:** on each ring, a comet in `CHIME_LED_COLOR` spins around the ring for `CHIME_LED_MS`, then fades out. It uses `CHIME_LED_BRIGHTNESS`, or `CHIME_LED_QUIET_BRIGHTNESS` during quiet hours. Set `CHIME_LED_COUNT` to your ring's LED count, or 0 to turn it off. The animation runs alongside the sound without delaying press detection.
- **Webhook:** `CHIME_WEBHOOK_URL` receives `{"event": "doorbell", "sound": "..."}` on every ring, for example a Home Assistant webhook. Network failures are logged and never block the chime.
- **Self-recovery:** any crash is logged and the board reloads after 5 seconds.
- **Remote edits:** set `CIRCUITPY_WEB_API_PASSWORD` to edit files over Wi-Fi at `http://circuitpython.local` without pulling the faceplate.

Pins are constants at the top of `code.py`. LRC must be BCLK + 1 on RP2040/RP2350.

### Development

The logic that doesn't touch hardware lives in `chime_logic.py` and is tested on the host:

```bash
uv run --with pytest python -m pytest      # tests
uv run --with ruff ruff check .            # lint
python3 tools/make_sounds.py               # regenerate bundled sounds
```

## Enclosure

[`hardware/enclosure/chime_box.scad`](hardware/enclosure/chime_box.scad) is fully parametric. With the default 66 mm speaker it produces:

- **Wall cutout:** 160.2 × 97.8 mm. It fits in one stud bay; print `cutout_template` to trace it.
- **Faceplate:** 173.2 × 110.8 mm. Depth behind the wall is 50 mm, which fits a 2×4 wall.
- **Sealed speaker chamber:** about 320 mL.

| Parameter | Set it to |
|---|---|
| `spk_frame_d` | outer diameter of your speaker's front frame |
| `spk_basket_d` | the hole the basket and magnet need |
| `spk_depth` | mounting face to back of magnet |
| `spk_hole_spacing` | screw pattern (square, centre to centre), or 0 for foam tape |
| `ring_od`, `ring_id`, `ring_t` | NeoPixel ring outer and inner diameter and thickness (PCB plus LEDs) |
| `ring_skin` | faceplate thickness left in front of the LEDs (0.8 mm glows through white PETG) |
| `depth`, `bay_w` | box depth and electronics bay width |

The model `assert`s if the speaker or the ring doesn't fit. Rebuild the STLs and renders with `scripts/build.sh`, which needs OpenSCAD.

| Part | Print | Notes |
|---|---|---|
| `box` | back wall down, supports under the flange only | PETG or ASA (PLA creeps in a warm wall) |
| `faceplate` | face down | already flipped in the STL; print it in **white or natural** PETG so the ring glows through |
| `baffle` | flat | foam tape gasket on the ledge |
| `ear` ×2 | flat | |
| `cutout_template` | flat | trace it, then test-fit the box |

**Layout:** the speaker sits in a sealed chamber (a closed back keeps the sound out of the wall cavity). It mounts from the front onto a removable baffle that is screwed to a 45° ledge. The electronics bay has standoffs for the Pico and perfboard and tape pads for the amp, buck and terminal block. The Pico's USB end points down into open space, so a cable reaches it with the faceplate off. Doorbell wires come in through a hole in the back wall. The faceplate is held by magnets and has a hex grille and vent slots. The NeoPixel ring sits in a pocket on the back of the faceplate, above the vents, behind a 0.8 mm skin: it's invisible until it lights up.

**Install:**

1. Trace the template and cut the drywall.
2. Pull the wires through the back hole and push the box in.
3. Tighten the two M3×50 screws. The ears swing out and clamp behind the drywall.
4. Wire up the electronics, then close the speaker chamber with the baffle and seal the speaker-lead hole with hot glue.
5. Glue the NeoPixel ring into its pocket, LEDs facing the front, and plug in its connector.
6. Fit the magnets in matching polarity and snap the faceplate on.

## Option B: keep the NuTone KA-10 in a recessed box

If you'd rather keep the original mechanical chime, [`hardware/ka10-enclosure/ka10_box.scad`](hardware/ka10-enclosure/ka10_box.scad) is a recessed wall box for the NuTone KA-10. There are no electronics to build, no new power run, and the wiring is the standard Nest installation.

![KA-10 installed](docs/renders/ka10_installed.png)

| Cover off | Exploded | Section |
|---|---|---|
| ![KA-10 inside](docs/renders/ka10_inside.png) | ![KA-10 exploded](docs/renders/ka10_exploded.png) | ![KA-10 section](docs/renders/ka10_section.png) |

### Wiring (standard)

```
 doorbell transformer ───────────── TRANS ──┐
                                           puck   (Nest chime connector)
 doorbell transformer ── Nest ───── FRONT ──┘
```

- The wires come in through the 14 mm hole in the back plate and land on the KA-10's own `TRANS` and `FRONT` screws. `REAR` stays unused unless you have a second button.
- The puck stays across `TRANS` and `FRONT`, exactly as it is now, and sits in the box beside the chime.
- In the Nest app, keep the indoor chime type set to the mechanical chime.
- Nothing is added to the doorbell loop, so the Nest's power doesn't change.

### The box

With the default sizes it measures:

| | |
|---|---|
| Box outside | 200.3 × 149.5 mm, 60.5 mm deep into the wall (fits a 2×4 wall) |
| Drywall cutout | 207.3 × 156.5 mm |
| Finishing frame | 244.3 × 193.5 mm |

- **Chime size:** the model uses the Broan-NuTone replacement mechanism's 6.75 × 4.75 × 1.75 in (`chime_w`, `chime_h`, `chime_d`). There's 12 mm of clearance on each side and 5 mm between the chime and the cover.
- **Mounting:** the 8 mm back plate is solid. Hold the chime in place, mark its own mounting holes, and drill them, then fix it with heat-set threaded inserts or short screws. Pop the cover off and the chime unbolts from the front without disturbing the drywall.
- **Wall attachment:** two holes in each side wall let you screw the box to an adjacent stud. Away from a stud, glue it to the drywall edge.
- **Finish (`style`):** `mud` is a thin 22 mm flange that you tape and mud over, so it disappears into the wall. `trim` is a 3 mm chamfered bezel that sits on top of the paint.
- **Cover (`grille`):** held by four 6×3 mm magnets in the corner posts and 6×2 mm magnets in blind pockets in the cover, so the face stays unbroken. `bars` puts rows of holes directly over the two tone bars so the strike sound gets out. `field` is a centred block of holes; `none` is a plain cover.

| Part | Print | Notes |
|---|---|---|
| `box` | back plate down | the 45° collar prints without supports; PETG or ASA |
| `ring` | flat | glue it to the box collar with CA or epoxy |
| `cover` | face down | 3 mm; reveal gap of 1 mm per side |

All three STLs are in [`hardware/ka10-enclosure/stl/`](hardware/ka10-enclosure/stl/). `scripts/build.sh` rebuilds them along with the renders. Add `-D 'style="trim"'` to an `openscad` export for the bezel version.

## Nest app

Leave the doorbell's indoor chime set the way that rang your old mechanical chime; the puck still does the switching. If presses are missed, increase the chime duration in the app or lower `CHIME_MIN_PRESS_MS`.

## Safety

Everything in the wall box is Class 2 low voltage. The new transformer's 120 V side is not: it stays inside the attic junction box. Turn off the breaker before working on it, and confirm it's dead with a tester.

## Open questions

- [ ] **Speaker dimensions:** front frame diameter, basket hole, depth, screw spacing (`spk_*` in the SCAD file).
- [ ] **NeoPixel ring:** outer diameter, inner diameter, thickness and LED count. The model uses a 12-LED, 37 × 23 mm placeholder (`ring_*` in the SCAD file, `CHIME_LED_COUNT` in `settings.toml`).
- [ ] **Box location:** at the old chime, or somewhere else? Somewhere else needs an 18/2 sense run from the old chime's `TRANS` and `FRONT`.
- [ ] **Puck behaviour with the opto load:** the opto draws much less than a chime coil. Confirm the puck still opens on every press, and that it releases cleanly afterwards.
- [ ] **Nest model and chime setting:** which wired Nest, and what the app's indoor chime settings are.
- [ ] **KA-10 depth and mounting holes (Option B):** the model assumes 1.75 in deep (`chime_d`). Measure the real depth and the mounting-hole pattern.
- [ ] **KA-10 puck placement (Option B):** confirm the puck fits in the 12 mm side clearance beside the chime, or make `side_clear` bigger.
- [ ] **KA-10 finish (Option B):** `mud` flange or `trim` bezel.
- [ ] **Attic transformer:** which circuit it taps, its wire gauge and breaker, and whether a permit is needed.

## Roadmap

- [x] NeoPixel ring behind the faceplate that lights up on a ring
- [x] Option B: recessed box for the NuTone KA-10
- [ ] Real speaker and ring dimensions in the model
- [ ] Test on real hardware

## License

MIT
