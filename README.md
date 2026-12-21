# nest-pico-chime

A custom indoor chime for a **wired Google Nest doorbell**, built from a Raspberry Pi Pico 2 W, an I²S amplifier and a speaker, in a 3D-printed box recessed into the wall. It runs on the existing 16–24 VAC doorbell transformer, plays your own sounds, turns the volume down at night, and can send a webhook on every ring.

![Installed](docs/renders/installed.png)

| Faceplate off | Exploded |
|---|---|
| ![Internals](docs/renders/internals.png) | ![Exploded](docs/renders/exploded.png) |

| From behind the wall |
|---|
| ![Back](docs/renders/back.png) |

> The speaker and the boards in the model are **placeholders**. Measure your speaker and set the values at the top of [`chime_box.scad`](hardware/enclosure/chime_box.scad) before printing (see [Enclosure](#enclosure)).

## How the Nest "puck" works, and why that matters

The chime connector (the puck) is a switch wired **across** the old chime's `TRANS` and `FRONT` terminals. Google's patent for it, [US20220237993A1](https://patents.google.com/patent/US20220237993A1/en), says:

> "While the bypass switch in switch circuitry 142 is closed, lines 108 and 110 are connected (electrically coupled), thereby bypassing the chime 130 … Conversely, when the bypass switch is open, current flowing through lines 108 and 110 must pass through the chime 130 (e.g., through the solenoid 132), thereby causing the chime 130 to be activated."

So there are two consequences:

1. **Sensing is easy.** When idle, the puck shorts `TRANS`–`FRONT`, so there is about 0 V across them. When someone presses the button, the puck opens and the transformer voltage appears across them. This project puts an AC optocoupler where the chime solenoid used to be.
2. **You cannot power the Pico from the chime terminals**, because they are shorted most of the time. Power has to come straight from the transformer's two legs, either through one extra wire run to the box or from a USB adapter (see [Power](#power)).

The puck stays installed. This project replaces only the old chime mechanism.

## Wiring

```
 TRANSFORMER 16-24 VAC                               CHIME BOX
   leg A ──────────────────────────────────────────── TRANS ──┬────────┐
                                                              │  Nest  │
   leg B ──── Nest doorbell (outside) ─────────────── FRONT ──┴─ puck ─┘
     │
     └── new wire to the chime box (power only)

   SENSE pair:  TRANS + FRONT  ──► H11AA1 input (through 2.7 kΩ)
   POWER pair:  leg A (at TRANS) + leg B (new wire) ──► bridge rectifier
```

```
 POWER ── KBP206 bridge ──┬── 1000 µF 50 V ──┐
                          │                  │
                         (+)── D36V28F5 VIN  (−)── GND (common)
                                  5 V OUT ──┬──► MAX98357A VIN
                                            └──► 1N5817 ──► Pico VSYS (pin 39)

 SENSE ── 2.7 kΩ ½ W ── H11AA1 pin 1      H11AA1 pin 5 (C) ──► GP15 (pin 20) + 10 kΩ to 3V3 OUT (pin 36)
 SENSE ─────────────── H11AA1 pin 2       H11AA1 pin 4 (E) ──► GND,  pin 6 (B) not connected

 I²S:  GP10 (pin 14) ──► BCLK    GP11 (pin 15) ──► LRC    GP9 (pin 12) ──► DIN
       MAX98357A SD and GAIN unconnected (mono mix, 9 dB);  speaker on + / −
```

Notes:

- **Opto resistor:** 2.7 kΩ gives about 8 mA peak at 16 VAC and about 13 mA at 24 VAC, well under the H11AA1's 60 mA limit. It dissipates about 0.2 W only while the button is pressed. The H11AA1's minimum 20 % CTR easily pulls down the 10 kΩ pull-up.
- **Low sense current** is deliberate. One person who built a similar project [reported](https://electronics.stackexchange.com/questions/435778/interfacing-with-a-nest-hello-chime-connector-module) that their puck stuck closed after a month of their circuit drawing heavy current through it. This design draws only a few mA through the puck, but it is the first thing to check if the Nest starts acting up.
- **The Schottky diode on VSYS** lets you plug in USB while the box is powered, which the Pico datasheet allows when VSYS has a diode.
- **Keep the low-voltage DC side floating.** Don't tie GND to either transformer leg; the bridge handles that.
- **Pico W vs Pico 2 W:** both work. Pico 2 W has more flash, which leaves room for more sounds.

### Before you wire anything, measure

With a multimeter on AC volts:

| Where | Button idle | Button pressed |
|---|---|---|
| Transformer leg A ↔ leg B | 16–24 V | about the same |
| Chime `TRANS` ↔ `FRONT` | about 0 V (puck closed) | most of the transformer voltage |

If `TRANS`↔`FRONT` is not about 0 V when idle, stop and work out why before you connect the opto.

## Power

Google [requires](https://support.google.com/googlehome/answer/12153643?hl=en) "a transformer that is rated for 16-24 V AC, 10-40 VA". This box adds about 0.5 W idle and 3–4 W while it plays, through its own pair of wires in parallel with the doorbell circuit. A **30 VA** transformer leaves plenty of headroom; a 10 VA unit may be marginal while the Nest and the chime are both busy.

- **Buck converter:** at 24 VAC with no load, the rectified DC can approach 40 V. The Pololu D36V28F5 accepts 5.3–50 V and delivers 3 A or more. Don't use MP1584 modules or the plain LM2596 here.
- **No new wire?** Power the Pico from a USB adapter and connect MAX98357A VIN to the Pico's VBUS (pin 40). Leave out the bridge and buck, and keep the opto exactly as shown.

## Parts

| Part | Notes |
|---|---|
| Raspberry Pi Pico 2 W (or Pico W) | CircuitPython 9.x or later |
| Adafruit MAX98357A I²S amp (#3006) | about 3 W into 4 Ω at 5 V |
| Speaker, 4–8 Ω, 2–3 in | yours; set its size in the SCAD file |
| Pololu D36V28F5 | 5 V step-down, 50 V max input |
| KBP206 (or DB107) bridge rectifier | |
| 1000 µF 50 V electrolytic | |
| 1N5817 Schottky diode | VSYS OR-ing |
| H11AA1 AC-input optocoupler | |
| 2.7 kΩ ½ W, 10 kΩ resistors | |
| 3×4 cm perfboard, terminal block or lever nuts | |
| 8 × 6×3 mm neodymium magnets | faceplate |
| 2 × M3×50 screws | swing ears |
| 4 × M3×8 self-tapping screws, foam tape | baffle and gasket |

## Firmware

CircuitPython, in [`firmware/`](firmware/).

1. Flash CircuitPython for your board from circuitpython.org.
2. Copy `code.py`, `chime_logic.py`, `net.py` and the `sounds/` folder to the `CIRCUITPY` drive.
3. For Wi-Fi features, install the libraries: `circup install adafruit_connection_manager adafruit_ntp adafruit_requests`.
4. Copy `settings.toml.example` to `CIRCUITPY/settings.toml` and edit it.

What it does:

- **Press detection:** the opto output pulses at 120 Hz during a press. A press counts once the signal has held for `CHIME_MIN_PRESS_MS`, and one ring per press is guaranteed. Presses inside `CHIME_COOLDOWN_MS` are ignored.
- **Sounds:** a file name from `/sounds` or `random` (it won't play the same one twice in a row). Three synthesized sounds are included: `dingdong`, `westminster` and `modern`. To add your own, run `tools/convert_sound.sh song.mp3 firmware/sounds/song.wav`. Sounds must be 22050 Hz, mono, 16-bit WAV; anything else is skipped at boot with a message.
- **Quiet hours:** `CHIME_QUIET_START`/`END` lower the volume to `CHIME_QUIET_VOLUME`. The clock comes from NTP, with US daylight saving applied. If there is no Wi-Fi, quiet hours are off and it rings at full volume.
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
| `depth`, `bay_w` | box depth and electronics bay width |

The model `assert`s if the speaker doesn't fit. Rebuild the STLs and renders with `scripts/build.sh`, which needs OpenSCAD.

| Part | Print | Notes |
|---|---|---|
| `box` | back wall down, supports under the flange only | PETG or ASA (PLA creeps in a warm wall) |
| `faceplate` | face down | already flipped in the STL |
| `baffle` | flat | foam tape gasket on the ledge |
| `ear` ×2 | flat | |
| `cutout_template` | flat | trace it, then test-fit the box |

**Layout:** the speaker sits in a sealed chamber (a closed back keeps the sound out of the wall cavity). It mounts from the front onto a removable baffle that is screwed to a 45° ledge. The electronics bay has standoffs for the Pico and perfboard and tape pads for the amp, buck and terminal block. The Pico's USB end points down into open space, so a cable reaches it with the faceplate off. Doorbell wires come in through a hole in the back wall. The faceplate is held by magnets and has a hex grille and vent slots.

**Install:**

1. Trace the template and cut the drywall.
2. Pull the wires through the back hole and push the box in.
3. Tighten the two M3×50 screws. The ears swing out and clamp behind the drywall.
4. Wire up the electronics, then close the speaker chamber with the baffle and seal the speaker-lead hole with hot glue.
5. Fit the magnets in matching polarity and snap the faceplate on.

## Nest app

Leave the doorbell's indoor chime set the way that rang your old mechanical chime; the puck still does the switching. If presses are missed, increase the chime duration in the app or lower `CHIME_MIN_PRESS_MS`.

## Safety

Everything in the box is Class 2 low voltage. The transformer's 120 V side is not, and it stays in its own listed electrical box. Turn off the breaker before working at the transformer.

## Roadmap

- [ ] Small circular NeoPixel ring behind the faceplate that lights up on a ring
- [ ] Real speaker dimensions in the model (current values are placeholders)
- [ ] Test on real hardware

## License

MIT
