# Hardware-free logic shared by code.py (CircuitPython) and the host tests (CPython).
# Keep to the subset of Python that CircuitPython supports: no dataclasses, no typing.

SAMPLE_RATE = 22050
CHANNELS = 1
BITS_PER_SAMPLE = 16


class PressDetector:
    """Turns the raw optocoupler output into one event per doorbell press.

    The H11AA1 only conducts while the AC current is away from zero, so during a
    press the input drops out for a moment every half cycle (120 Hz). A press is
    "signal seen within hold_ms" sustained for min_press_ms; that rejects both
    the zero-crossing gaps and single-sample glitches.
    """

    def __init__(self, min_press_ms=30, hold_ms=15):
        self.min_press_ms = min_press_ms
        self.hold_ms = hold_ms
        self.pressed = False
        self._last_active = None
        self._active_since = None

    def update(self, now_ms, raw_active):
        if raw_active:
            self._last_active = now_ms
            if self._active_since is None:
                self._active_since = now_ms

        signal = self._last_active is not None and now_ms - self._last_active <= self.hold_ms
        if not signal:
            self._active_since = None
            self.pressed = False
            return False

        if not self.pressed and now_ms - self._active_since >= self.min_press_ms:
            self.pressed = True
            return True
        return False


class Cooldown:
    def __init__(self, cooldown_ms):
        self.cooldown_ms = cooldown_ms
        self._last = None

    def allow(self, now_ms):
        if self._last is not None and now_ms - self._last < self.cooldown_ms:
            return False
        self._last = now_ms
        return True


def parse_hhmm(text):
    """'22:30' -> minutes after midnight. Empty -> None. Raises ValueError if malformed."""
    text = str(text).strip()
    if not text:
        return None
    parts = text.split(":")
    if len(parts) != 2:
        raise ValueError(f"expected HH:MM, got '{text}'")
    hours, minutes = int(parts[0]), int(parts[1])
    if not (0 <= hours < 24 and 0 <= minutes < 60):
        raise ValueError(f"time out of range: '{text}'")
    return hours * 60 + minutes


def in_quiet_hours(minute_of_day, start, end):
    if minute_of_day is None or start is None or end is None or start == end:
        return False
    if start < end:
        return start <= minute_of_day < end
    return minute_of_day >= start or minute_of_day < end


def parse_color(text):
    """'#40A0FF' or '40a0ff' -> (64, 160, 255). Raises ValueError if malformed."""
    text = str(text).strip().lstrip("#")
    if len(text) != 6:
        raise ValueError(f"expected RRGGBB, got '{text}'")
    return (int(text[0:2], 16), int(text[2:4], 16), int(text[4:6], 16))


def ring_frame(elapsed_ms, count, color, duration_ms, spin_ms=900, tail=0.6, fade_ms=800):
    """One frame of the ring animation: a comet spinning round the ring, fading out at the end.
    Returns `count` (r, g, b) tuples; all zeros once duration_ms has passed."""
    if elapsed_ms >= duration_ms or count <= 0:
        return [(0, 0, 0)] * max(count, 0)
    envelope = min(1.0, elapsed_ms / 80, (duration_ms - elapsed_ms) / fade_ms)
    head = (elapsed_ms % spin_ms) / spin_ms * count
    tail_px = max(1.0, tail * count)
    frame = []
    for i in range(count):
        behind = (head - i) % count
        level = envelope * max(0.0, 1.0 - behind / tail_px)
        frame.append((int(color[0] * level), int(color[1] * level), int(color[2] * level)))
    return frame


def _days_from_civil(year, month, day):
    # Howard Hinnant's algorithm; integer-only so it behaves the same on CircuitPython.
    if month <= 2:
        year -= 1
    era = (year if year >= 0 else year - 399) // 400
    yoe = year - era * 400
    doy = (153 * (month + (-3 if month > 2 else 9)) + 2) // 5 + day - 1
    doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
    return era * 146097 + doe - 719468


def _year_of_days(days):
    days += 719468
    era = (days if days >= 0 else days - 146096) // 146097
    doe = days - era * 146097
    yoe = (doe - doe // 1460 + doe // 36524 - doe // 146096) // 365
    doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
    mp = (5 * doy + 2) // 153
    month = mp + (3 if mp < 10 else -9)
    return yoe + era * 400 + (1 if month <= 2 else 0)


def _nth_sunday(year, month, n):
    first = _days_from_civil(year, month, 1)
    weekday = (first + 4) % 7  # 0 = Sunday; 1970-01-01 was a Thursday
    return first + (7 - weekday) % 7 + 7 * (n - 1)


def is_us_dst(utc_epoch, std_offset_hours):
    """US rule: second Sunday of March 02:00 standard to first Sunday of November 02:00 daylight."""
    local_std = utc_epoch + std_offset_hours * 3600
    year = _year_of_days(local_std // 86400)
    start = _nth_sunday(year, 3, 2) * 86400 + 2 * 3600
    end = _nth_sunday(year, 11, 1) * 86400 + 1 * 3600
    return start <= local_std < end


def local_minute_of_day(utc_epoch, std_offset_hours, us_dst):
    offset = std_offset_hours * 3600
    if us_dst and is_us_dst(utc_epoch, std_offset_hours):
        offset += 3600
    return ((utc_epoch + offset) % 86400) // 60


def pick_sound(choice, available, rand_index, last=None):
    """choice is a file name or 'random'. rand_index(n) returns an int in [0, n)."""
    if not available:
        return None
    if choice != "random":
        return choice if choice in available else available[0]
    pool = [name for name in available if name != last] or available
    return pool[rand_index(len(pool))]


class Settings:
    """Reads settings.toml through os.getenv. Bad values fall back to defaults and are
    reported in .warnings, because a typo must never stop the doorbell from ringing."""

    def __init__(self, getenv):
        self.warnings = []
        self.sound = str(getenv("CHIME_SOUND", "random") or "random")
        self.volume = self._percent(getenv, "CHIME_VOLUME", 80)
        self.quiet_volume = self._percent(getenv, "CHIME_QUIET_VOLUME", 25)
        self.quiet_start = self._time(getenv, "CHIME_QUIET_START")
        self.quiet_end = self._time(getenv, "CHIME_QUIET_END")
        self.cooldown_ms = self._int(getenv, "CHIME_COOLDOWN_MS", 4000)
        self.min_press_ms = self._int(getenv, "CHIME_MIN_PRESS_MS", 30)
        self.tz_offset_hours = self._int(getenv, "CHIME_TZ_OFFSET", -6)
        self.us_dst = bool(self._int(getenv, "CHIME_US_DST", 1))
        self.webhook_url = str(getenv("CHIME_WEBHOOK_URL", "") or "")
        self.led_count = max(0, self._int(getenv, "CHIME_LED_COUNT", 12))
        self.led_color = self._color(getenv, "CHIME_LED_COLOR", "#40A0FF")
        self.led_brightness = self._percent(getenv, "CHIME_LED_BRIGHTNESS", 30)
        self.led_quiet_brightness = self._percent(getenv, "CHIME_LED_QUIET_BRIGHTNESS", 5)
        self.led_ms = self._int(getenv, "CHIME_LED_MS", 4000)
        self.wifi_ssid = str(getenv("CIRCUITPY_WIFI_SSID", "") or "")
        self.wifi_password = str(getenv("CIRCUITPY_WIFI_PASSWORD", "") or "")

    def _int(self, getenv, key, default):
        value = getenv(key, default)
        try:
            return int(value)
        except (TypeError, ValueError):
            self.warnings.append(f"{key}={value} is not a number, using {default}")
            return default

    def _percent(self, getenv, key, default):
        return max(0, min(100, self._int(getenv, key, default))) / 100

    def _color(self, getenv, key, default):
        value = getenv(key, default)
        try:
            return parse_color(value)
        except (TypeError, ValueError) as err:
            self.warnings.append(f"{key} ignored: {err}")
            return parse_color(default)

    def _time(self, getenv, key):
        value = getenv(key, "")
        try:
            return parse_hhmm(value or "")
        except ValueError as err:
            self.warnings.append(f"{key} ignored: {err}")
            return None

    @property
    def quiet_hours_enabled(self):
        return self.quiet_start is not None and self.quiet_end is not None

    def is_quiet(self, minute_of_day):
        return in_quiet_hours(minute_of_day, self.quiet_start, self.quiet_end)

    def level(self, minute_of_day):
        return self.quiet_volume if self.is_quiet(minute_of_day) else self.volume

    def led_level(self, minute_of_day):
        return self.led_quiet_brightness if self.is_quiet(minute_of_day) else self.led_brightness
