#!/usr/bin/env python3
"""Capture raw screenshots: store_assets/raw/<device>/<shot>.png

    python3 store_assets/capture.py [phone tablet7 tablet10]

Boots each dedicated AVD headless, puts it in airplane mode BEFORE the app is
installed (so nothing can reach the production backend), cleans the status
bar with SystemUI demo mode, and answers the handshake in
integration_test/store_screenshots_test.dart.
"""
import os, re, subprocess, sys, time, urllib.request, glob, hashlib

HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.dirname(HERE)
SDK = os.environ.get("ANDROID_HOME", os.path.expanduser("~/Library/Android/sdk"))
ADB, EMU = f"{SDK}/platform-tools/adb", f"{SDK}/emulator/emulator"
AVDMAN = f"{SDK}/cmdline-tools/latest/bin/avdmanager"
IMAGE = "system-images;android-37.0;google_apis_playstore;arm64-v8a"
PKG = "com.pahadilabs.bhajan_sangraha"
# name: (avd, port, avdmanager device profile)
DEVICES = {"phone": ("shots_phone", 5580, "pixel_9"),
           "tablet7": ("shots_tab7", 5582, "Nexus 7 2013"),
           "tablet10": ("shots_tab10", 5584, "pixel_tablet")}
FONTS = os.path.join(HERE, "seed", "app_fonts")


def ensure_fonts():
    """google_fonts fetches Poppins at runtime; airplane mode forbids that, so
    put the same files (same hashes) where it caches them."""
    lock = open(f"{APP}/pubspec.lock").read()
    ver = re.search(r'\n  google_fonts:.*?version: "([^"]+)"', lock, re.S).group(1)
    pub = os.environ.get("PUB_CACHE", os.path.expanduser("~/.pub-cache"))
    src = open(f"{pub}/hosted/pub.dev/google_fonts-{ver}/lib/src/google_fonts_parts/part_p.g.dart").read()
    body = src[src.index("static TextStyle poppins("):]
    body = body[:body.index("static TextTheme poppinsTextTheme(")]
    os.makedirs(FONTS, exist_ok=True)
    for w, style, h in re.findall(
            r"FontWeight\.w(\d00),\s*fontStyle: FontStyle\.(\w+),\s*\): GoogleFontsFile\(\s*'([0-9a-f]{64})'", body):
        api = ("regular" if w == "400" else w) if style == "normal" else ("italic" if w == "400" else w + "italic")
        out = f"{FONTS}/Poppins_{api}_{h}.ttf"
        if not os.path.exists(out):
            data = urllib.request.urlopen(f"https://fonts.gstatic.com/s/a/{h}.ttf", timeout=60).read()
            assert hashlib.sha256(data).hexdigest() == h, out
            open(out, "wb").write(data)


def run(device):
    avd, port, profile = DEVICES[device]
    serial = f"emulator-{port}"
    def adb(*a, **k):
        return subprocess.run([ADB, "-s", serial, *a], capture_output=True, **k)
    def sh(cmd):
        return adb("shell", cmd).stdout.decode().strip()
    def demo(**kw):
        cmd = kw.pop("command")
        sh("am broadcast -a com.android.systemui.demo -e command " + cmd +
           "".join(f" -e {k} {v}" for k, v in kw.items()))

    avds = subprocess.run([EMU, "-list-avds"], capture_output=True, text=True).stdout.split()
    if avd not in avds:
        subprocess.run([AVDMAN, "create", "avd", "-n", avd, "-k", IMAGE, "-d", profile],
                       input=b"no\n", check=True)
    log = open(os.path.join(HERE, "raw", f"{device}.emulator.log"), "w")
    emu = subprocess.Popen([EMU, "-avd", avd, "-port", str(port), "-no-window", "-no-audio",
                            "-no-boot-anim", "-no-snapshot", "-gpu", "host", "-memory", "4096"],
                           stdout=log, stderr=log)
    try:
        for _ in range(150):
            if sh("getprop sys.boot_completed") == "1": break
            if emu.poll() is not None: sys.exit(f"{avd}: emulator exited, see {log.name}")
            time.sleep(2)
        else: sys.exit(f"{avd}: boot timed out")
        time.sleep(8)
        sh("cmd connectivity airplane-mode enable")
        assert sh("settings get global airplane_mode_on") == "1", "airplane mode is not on"
        for k in ("window_animation_scale", "transition_animation_scale", "animator_duration_scale"):
            sh(f"settings put global {k} 1")
        sh("settings put system accelerometer_rotation 0")
        w, h = map(int, re.findall(r"(\d+)x(\d+)", sh("wm size"))[-1])
        sh(f"settings put system user_rotation {1 if w > h else 0}")  # portrait
        sh("settings put system screen_off_timeout 1800000; svc power stayon true")
        sh("settings put secure immersive_mode_confirmations confirmed")
        sh("settings put secure navigation_mode 2; cmd overlay enable com.android.internal.systemui.navbar.gestural")
        sh("locksettings set-disabled true; input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard")
        adb("uninstall", PKG)

        out = os.path.join(HERE, "raw", device)
        os.makedirs(out, exist_ok=True)
        for f in glob.glob(out + "/*.png"): os.remove(f)

        def status_bar(airplane=False):
            if airplane:
                # Demo mode cannot draw the airplane icon on this Android, so
                # this one shot uses the REAL status bar: genuine airplane
                # mode, with the emulator's own clock set to 10:00.
                sh("settings put global auto_time 0")
                day = sh("date +%Y-%m-%d")
                sh(f"cmd alarm set-time $(date -d '{day} 10:00:05' +%s)000")
                sh("dumpsys battery unplug; dumpsys battery set level 100")
                sh("cmd statusbar send-disable-flag notification-icons")
                time.sleep(3)
                return
            sh("settings put global sysui_demo_allowed 1")
            # The first demo session after a real status bar draws the Wi-Fi
            # icon twice; a session entered after one has run does not.
            if not shots or shots == ["06_offline"]:
                demo(command="enter")
                demo(command="network", wifi="show", level="4", fully="true"); time.sleep(1)
            demo(command="exit"); time.sleep(1.5)
            demo(command="enter")
            demo(command="clock", hhmm="1000")
            demo(command="battery", level="100", plugged="false", powersave="false")
            demo(command="notifications", visible="false")
            demo(command="status", bluetooth="hide", location="hide", alarm="hide", volume="hide",
                 zen="hide", sync="hide", tty="hide", eri="hide", mute="hide", speakerphone="hide")
            demo(command="network", airplane="hide")
            demo(command="network", wifi="show", level="4", fully="true")
            demo(command="network", mobile="show", level="4", datatype="none", fully="true")

        p = subprocess.Popen(["flutter", "drive", "-d", serial, "--no-pub",
                              "--driver=test_driver/store_screenshots.dart",
                              "--target=integration_test/store_screenshots_test.dart"],
                             cwd=APP, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        shots = []
        with open(os.path.join(HERE, "raw", f"{device}.drive.log"), "w") as dl:
            for line in p.stdout:
                dl.write(line); dl.flush()
                m = re.search(r"SHOT_READY (\w+)", line)
                if not m: continue
                name = m.group(1)
                if name == "seed":
                    adb("push", f"{HERE}/seed/corpus.json", "/data/local/tmp/corpus.json")
                    adb("push", FONTS, "/data/local/tmp/")
                    sh("chmod -R a+rX /data/local/tmp/app_fonts /data/local/tmp/corpus.json")
                    sh(f"run-as {PKG} sh -c 'cp /data/local/tmp/corpus.json /data/local/tmp/app_fonts/*.ttf files/'")
                    sh(f"pm grant {PKG} android.permission.POST_NOTIFICATIONS")
                else:
                    status_bar(airplane="offline" in name)
                    time.sleep(1.5)
                    png = subprocess.run([ADB, "-s", serial, "exec-out", "screencap", "-p"],
                                         capture_output=True).stdout
                    assert png[:4] == b"\x89PNG", name
                    open(f"{out}/{name}.png", "wb").write(png)
                    shots.append(name); print(device, name, flush=True)
                sh(f"run-as {PKG} touch files/ack_{name}")
        if p.wait() or len(shots) != 8:
            sys.exit(f"{device}: drive failed ({len(shots)}/8 shots), see raw/{device}.drive.log")
    finally:
        demo(command="exit")
        sh("settings put global sysui_demo_allowed 0; settings put global auto_time 1")
        sh("dumpsys battery reset; cmd statusbar send-disable-flag none")
        adb("emu", "kill")
        try: emu.wait(40)
        except subprocess.TimeoutExpired: emu.terminate()


os.makedirs(os.path.join(HERE, "raw"), exist_ok=True)
ensure_fonts()
for d in sys.argv[1:] or DEVICES:
    run(d)
