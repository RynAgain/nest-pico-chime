# Nest doorbell -> Pico 2 W chime. See README.md for wiring.

import os
import random
import time
import traceback

import audiobusio
import audiocore
import audiomixer
import board
import chime_logic as logic
import digitalio
import supervisor
from net import Network
from ring import RingLight

PIN_SENSE = board.GP15
PIN_I2S_BCLK = board.GP10
PIN_I2S_LRC = board.GP11  # RP2040/RP2350 require LRC = BCLK + 1
PIN_I2S_DIN = board.GP9
PIN_RING = board.GP16
SOUND_DIR = "/sounds"
BOOT_IGNORE_MS = 1500


def now_ms():
    return time.monotonic_ns() // 1_000_000


def load_sounds():
    names = []
    for name in sorted(os.listdir(SOUND_DIR)):
        if not name.lower().endswith(".wav"):
            continue
        with open(SOUND_DIR + "/" + name, "rb") as handle:
            wav = audiocore.WaveFile(handle)
            fmt = (wav.sample_rate, wav.channel_count, wav.bits_per_sample)
        if fmt != (logic.SAMPLE_RATE, logic.CHANNELS, logic.BITS_PER_SAMPLE):
            print("skipping", name, "- format", fmt, "(convert with tools/convert_sound.sh)")
            continue
        names.append(name)
    return names


class Player:
    def __init__(self, mixer):
        self._voice = mixer.voice[0]
        self._file = None

    def play(self, name, level):
        self.stop()
        self._file = open(SOUND_DIR + "/" + name, "rb")  # noqa: SIM115 - must stay open while it plays
        self._voice.level = level
        self._voice.play(audiocore.WaveFile(self._file))

    def service(self):
        if self._file is not None and not self._voice.playing:
            self.stop()

    @property
    def busy(self):
        return self._file is not None

    def stop(self):
        self._voice.stop()
        if self._file is not None:
            self._file.close()
            self._file = None


def main():
    settings = logic.Settings(os.getenv)
    for warning in settings.warnings:
        print("settings:", warning)

    sounds = load_sounds()
    print("sounds:", sounds)

    sense = digitalio.DigitalInOut(PIN_SENSE)
    sense.switch_to_input(pull=digitalio.Pull.UP)

    i2s = audiobusio.I2SOut(PIN_I2S_BCLK, PIN_I2S_LRC, PIN_I2S_DIN)
    mixer = audiomixer.Mixer(
        voice_count=1,
        sample_rate=logic.SAMPLE_RATE,
        channel_count=logic.CHANNELS,
        bits_per_sample=logic.BITS_PER_SAMPLE,
        samples_signed=True,
    )
    i2s.play(mixer)
    player = Player(mixer)

    network = Network(settings)
    ring = RingLight(PIN_RING, settings)
    detector = logic.PressDetector(min_press_ms=settings.min_press_ms)
    cooldown = logic.Cooldown(settings.cooldown_ms)
    boot = now_ms()
    last_sound = None

    while True:
        now = now_ms()
        # H11AA1 output pulls the pin low while the chime circuit carries current.
        pressed = detector.update(now, not sense.value)
        if pressed and now - boot > BOOT_IGNORE_MS and cooldown.allow(now):
            name = logic.pick_sound(settings.sound, sounds, lambda n: random.randrange(n), last_sound)
            if name is None:
                print("ring: no sounds in", SOUND_DIR)
                continue
            epoch = network.utc_epoch()
            minute = (
                None if epoch is None else logic.local_minute_of_day(epoch, settings.tz_offset_hours, settings.us_dst)
            )
            player.play(name, settings.level(minute))
            ring.start(now, settings.led_level(minute))
            last_sound = name
            print("ring:", name, "level", settings.level(minute))
            network.notify(name)

        player.service()
        ring.service(now)
        if not player.busy:
            network.service()


try:
    main()
except Exception as err:  # noqa: BLE001 - an appliance must come back by itself; log and restart
    traceback.print_exception(err)
    time.sleep(5)
    supervisor.reload()
