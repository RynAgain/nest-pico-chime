# Optional Wi-Fi features: clock sync for quiet hours and a webhook on each ring.
# Everything here is best-effort; a network failure must never block the chime.

import time

try:
    import adafruit_connection_manager
    import adafruit_ntp
    import adafruit_requests
    import rtc
    import wifi
except ImportError:
    wifi = None

CLOCK_RESYNC_S = 6 * 3600
RETRY_S = 300


class Network:
    def __init__(self, settings):
        self.settings = settings
        self.clock_ok = False
        self._pool = None
        self._session = None
        self._next_sync = 0

    @property
    def available(self):
        return wifi is not None and bool(self.settings.wifi_ssid)

    def _connect(self):
        if not self.available:
            return False
        if not wifi.radio.connected:
            try:
                wifi.radio.connect(self.settings.wifi_ssid, self.settings.wifi_password, timeout=10)
            except (ConnectionError, OSError) as err:
                print("wifi: connect failed:", err)
                return False
        if self._pool is None:
            self._pool = adafruit_connection_manager.get_radio_socketpool(wifi.radio)
            ssl_context = adafruit_connection_manager.get_radio_ssl_context(wifi.radio)
            self._session = adafruit_requests.Session(self._pool, ssl_context)
        return True

    def service(self):
        """Call from the main loop while idle. Re-syncs the RTC from NTP periodically."""
        now = time.monotonic()
        if now < self._next_sync or not self.available:
            return
        self._next_sync = now + RETRY_S
        if not self._connect():
            return
        try:
            ntp = adafruit_ntp.NTP(self._pool, tz_offset=0, socket_timeout=5)
            rtc.RTC().datetime = ntp.datetime
        except (OSError, RuntimeError) as err:
            print("ntp: sync failed:", err)
            return
        self.clock_ok = True
        self._next_sync = now + CLOCK_RESYNC_S
        print("ntp: clock set, utc", time.time())

    def utc_epoch(self):
        return time.time() if self.clock_ok else None

    def notify(self, sound):
        url = self.settings.webhook_url
        if not url or not self._connect():
            return
        try:
            response = self._session.post(url, json={"event": "doorbell", "sound": sound}, timeout=5)
            response.close()
        except (OSError, RuntimeError, ValueError) as err:
            print("webhook: failed:", err)
