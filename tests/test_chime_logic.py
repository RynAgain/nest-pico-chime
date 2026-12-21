import calendar
import sys
import wave
from datetime import UTC, datetime, timedelta
from pathlib import Path
from zoneinfo import ZoneInfo

import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "firmware"))
import chime_logic as logic


def settings_from(env):
    return logic.Settings(lambda key, default=None: env.get(key, default))


def feed(detector, pattern, step_ms=1, start=0):
    """pattern: iterable of booleans, one per step. Returns the times at which a press fired."""
    fired = []
    t = start
    for active in pattern:
        if detector.update(t, active):
            fired.append(t)
        t += step_ms
    return fired


def ac_press(duration_ms, gap_ms=2, half_cycle_ms=8):
    # Optocoupler output during a press: on for most of each half cycle, off near zero crossings.
    out = []
    while len(out) < duration_ms:
        out += [True] * (half_cycle_ms - gap_ms) + [False] * gap_ms
    return out[:duration_ms]


class TestPressDetector:
    def test_fires_once_for_a_sustained_ac_press(self):
        detector = logic.PressDetector(min_press_ms=30, hold_ms=15)
        fired = feed(detector, ac_press(2000) + [False] * 100)
        assert fired == [30]

    def test_ignores_short_glitch(self):
        detector = logic.PressDetector(min_press_ms=30, hold_ms=15)
        assert feed(detector, [True] * 3 + [False] * 200) == []

    def test_glitches_closer_than_hold_but_shorter_than_min_do_not_fire(self):
        detector = logic.PressDetector(min_press_ms=30, hold_ms=15)
        assert feed(detector, [True] + [False] * 10 + [True] + [False] * 100) == []

    def test_second_press_after_release_fires_again(self):
        detector = logic.PressDetector(min_press_ms=30, hold_ms=15)
        pattern = ac_press(500) + [False] * 50 + ac_press(500)
        assert len(feed(detector, pattern)) == 2

    def test_idle_never_fires(self):
        detector = logic.PressDetector()
        assert feed(detector, [False] * 5000) == []


class TestCooldown:
    def test_blocks_within_window_then_allows(self):
        cooldown = logic.Cooldown(4000)
        assert cooldown.allow(0)
        assert not cooldown.allow(3999)
        assert cooldown.allow(4000)


class TestQuietHours:
    @pytest.mark.parametrize("text,expected", [("22:00", 1320), ("07:05", 425), ("0:00", 0), ("", None), ("  ", None)])
    def test_parse(self, text, expected):
        assert logic.parse_hhmm(text) == expected

    @pytest.mark.parametrize("text", ["24:00", "7", "12:60", "ab:cd"])
    def test_parse_rejects(self, text):
        with pytest.raises(ValueError):
            logic.parse_hhmm(text)

    @pytest.mark.parametrize(
        "minute,expected", [(21 * 60 + 59, False), (22 * 60, True), (2 * 60, True), (7 * 60 - 1, True), (7 * 60, False)]
    )
    def test_window_wrapping_midnight(self, minute, expected):
        assert logic.in_quiet_hours(minute, 22 * 60, 7 * 60) is expected

    def test_window_same_day(self):
        assert logic.in_quiet_hours(13 * 60, 12 * 60, 14 * 60)
        assert not logic.in_quiet_hours(14 * 60, 12 * 60, 14 * 60)

    def test_disabled_cases(self):
        assert not logic.in_quiet_hours(None, 0, 60)
        assert not logic.in_quiet_hours(30, None, 60)
        assert not logic.in_quiet_hours(30, 60, 60)


class TestClock:
    def test_dst_matches_zoneinfo_for_chicago(self):
        tz = ZoneInfo("America/Chicago")
        moment = datetime(2024, 1, 1, tzinfo=UTC)
        end = datetime(2031, 1, 1, tzinfo=UTC)
        while moment < end:
            epoch = calendar.timegm(moment.utctimetuple())
            expected = moment.astimezone(tz).dst() != timedelta(0)
            assert logic.is_us_dst(epoch, -6) is expected, moment
            moment += timedelta(minutes=30)

    @pytest.mark.parametrize(
        "utc,expected",
        [
            ("2026-03-08 07:59:59", False),
            ("2026-03-08 08:00:00", True),
            ("2026-11-01 06:59:59", True),
            ("2026-11-01 07:00:00", False),
        ],
    )
    def test_dst_transition_edges(self, utc, expected):
        epoch = calendar.timegm(datetime.strptime(utc, "%Y-%m-%d %H:%M:%S").timetuple())
        assert logic.is_us_dst(epoch, -6) is expected

    def test_local_minute_matches_zoneinfo(self):
        tz = ZoneInfo("America/Chicago")
        moment = datetime(2026, 1, 1, tzinfo=UTC)
        while moment.year == 2026:
            epoch = calendar.timegm(moment.utctimetuple())
            local = moment.astimezone(tz)
            assert logic.local_minute_of_day(epoch, -6, True) == local.hour * 60 + local.minute
            moment += timedelta(minutes=97)

    def test_no_dst_is_fixed_offset(self):
        epoch = calendar.timegm((2026, 7, 1, 12, 0, 0))
        assert logic.local_minute_of_day(epoch, -6, False) == 6 * 60


class TestPickSound:
    def test_named_sound(self):
        assert logic.pick_sound("modern.wav", ["a.wav", "modern.wav"], lambda n: 0) == "modern.wav"

    def test_missing_named_sound_falls_back_to_first(self):
        assert logic.pick_sound("gone.wav", ["a.wav", "b.wav"], lambda n: 0) == "a.wav"

    def test_random_avoids_repeating_last(self):
        assert logic.pick_sound("random", ["a.wav", "b.wav"], lambda n: 0, last="a.wav") == "b.wav"

    def test_random_with_one_sound(self):
        assert logic.pick_sound("random", ["a.wav"], lambda n: 0, last="a.wav") == "a.wav"

    def test_no_sounds(self):
        assert logic.pick_sound("random", [], lambda n: 0) is None


class TestSettings:
    def test_defaults(self):
        settings = settings_from({})
        assert settings.sound == "random"
        assert settings.volume == 0.8
        assert not settings.quiet_hours_enabled
        assert settings.warnings == []

    def test_bad_values_fall_back_with_warnings(self):
        env = {
            "CHIME_VOLUME": "loud",
            "CHIME_COOLDOWN_MS": "soon",
            "CHIME_QUIET_START": "25:00",
            "CHIME_QUIET_END": "07:00",
        }
        settings = settings_from(env)
        assert settings.volume == 0.8
        assert settings.cooldown_ms == 4000
        assert settings.quiet_start is None
        assert not settings.quiet_hours_enabled
        assert len(settings.warnings) == 3

    def test_volume_is_clamped(self):
        settings = settings_from({"CHIME_VOLUME": 150})
        assert settings.volume == 1.0

    def test_level_uses_quiet_volume_inside_window(self):
        env = {"CHIME_QUIET_START": "22:00", "CHIME_QUIET_END": "07:00", "CHIME_QUIET_VOLUME": 10, "CHIME_VOLUME": 90}
        settings = settings_from(env)
        assert settings.level(23 * 60) == 0.1
        assert settings.level(12 * 60) == 0.9
        assert settings.level(None) == 0.9


class TestColor:
    @pytest.mark.parametrize(
        "text,expected", [("#40A0FF", (64, 160, 255)), ("ff0000", (255, 0, 0)), (" #000000 ", (0, 0, 0))]
    )
    def test_parse(self, text, expected):
        assert logic.parse_color(text) == expected

    @pytest.mark.parametrize("text", ["#FFF", "blue", "#GG0000", ""])
    def test_parse_rejects(self, text):
        with pytest.raises(ValueError):
            logic.parse_color(text)

    def test_bad_setting_falls_back_with_warning(self):
        settings = settings_from({"CHIME_LED_COLOR": "purple"})
        assert settings.led_color == (64, 160, 255)
        assert len(settings.warnings) == 1


class TestRingFrame:
    WHITE = (255, 255, 255)

    def test_frame_has_one_entry_per_led(self):
        assert len(logic.ring_frame(500, 12, self.WHITE, 4000)) == 12

    def test_dark_after_duration(self):
        assert logic.ring_frame(4000, 12, self.WHITE, 4000) == [(0, 0, 0)] * 12

    def test_head_is_brightest_and_tail_fades(self):
        frame = logic.ring_frame(1000, 12, self.WHITE, 4000, spin_ms=1200)  # head at 10 of 12
        reds = [px[0] for px in frame]
        assert reds.index(max(reds)) == 10
        assert reds[10] > reds[9] > reds[8]
        assert reds[11] == 0  # just ahead of the head

    def test_fades_in_and_out(self):
        peak = max(px[0] for px in logic.ring_frame(1000, 12, self.WHITE, 4000))
        start = max(px[0] for px in logic.ring_frame(10, 12, self.WHITE, 4000))
        end = max(px[0] for px in logic.ring_frame(3900, 12, self.WHITE, 4000))
        assert start < peak and end < peak

    def test_values_stay_in_byte_range(self):
        for t in range(0, 4000, 37):
            for px in logic.ring_frame(t, 16, self.WHITE, 4000):
                assert all(0 <= c <= 255 for c in px)

    def test_no_leds(self):
        assert logic.ring_frame(100, 0, self.WHITE, 4000) == []


def test_led_brightness_follows_quiet_hours():
    env = {
        "CHIME_QUIET_START": "22:00",
        "CHIME_QUIET_END": "07:00",
        "CHIME_LED_BRIGHTNESS": 40,
        "CHIME_LED_QUIET_BRIGHTNESS": 4,
    }
    settings = settings_from(env)
    assert settings.led_level(23 * 60) == 0.04
    assert settings.led_level(12 * 60) == 0.4
    assert settings.led_level(None) == 0.4


@pytest.mark.parametrize("path", sorted((ROOT / "firmware" / "sounds").glob("*.wav")), ids=lambda p: p.name)
def test_bundled_sounds_match_mixer_format(path):
    with wave.open(str(path)) as wav:
        assert wav.getframerate() == logic.SAMPLE_RATE
        assert wav.getnchannels() == logic.CHANNELS
        assert wav.getsampwidth() * 8 == logic.BITS_PER_SAMPLE
