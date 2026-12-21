# Optional NeoPixel ring behind the faceplate that lights up on each ring.

import chime_logic as logic

try:
    import neopixel
except ImportError:
    neopixel = None

FRAME_MS = 33


class RingLight:
    def __init__(self, pin, settings):
        self.settings = settings
        self._pixels = None
        self._started = None
        self._last_frame = 0
        if neopixel is None or settings.led_count == 0:
            print("ring light: off (no neopixel library or CHIME_LED_COUNT = 0)")
            return
        self._pixels = neopixel.NeoPixel(pin, settings.led_count, brightness=1.0, auto_write=False)
        self._pixels.fill((0, 0, 0))
        self._pixels.show()

    def start(self, now_ms, brightness):
        if self._pixels is None:
            return
        self._pixels.brightness = brightness
        self._started = now_ms
        self._last_frame = 0

    def service(self, now_ms):
        if self._started is None or now_ms - self._last_frame < FRAME_MS:
            return
        self._last_frame = now_ms
        elapsed = now_ms - self._started
        frame = logic.ring_frame(elapsed, self.settings.led_count, self.settings.led_color, self.settings.led_ms)
        for i, rgb in enumerate(frame):
            self._pixels[i] = rgb
        self._pixels.show()
        if elapsed >= self.settings.led_ms:
            self._started = None
