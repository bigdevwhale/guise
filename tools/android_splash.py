"""Gives the Android build template a launch screen without the app icon, and raises it to API 36.

Android shows its own launch screen before the engine starts. Godot's theme for it puts the launcher icon
in the middle and marks those attributes as reserved, so the activity gets a theme of ours instead:
the colour of the boot splash (application/boot_splash/bg_color) and an empty icon.

Google Play takes only apps that target API 36, and the 4.5.1 template compiles against 35. The target itself
is gradle_build/target_sdk in export_presets.cfg. For apps that target 36, Android stops calling onBackPressed,
which the engine's back button relies on, so the activity opts out of that.

Run after installing the Android build template into android/build (the export uses a Gradle build):

    python tools/android_splash.py
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / "android" / "build"
SDK = 36
COLOR = "#10282C"  # the flat edge of art/splash.png

STYLE = """<?xml version="1.0" encoding="utf-8"?>
<resources>
	<!-- Guise: the launch screen before the engine, with no icon (tools/android_splash.py). -->
	<style name="GuiseSplashTheme" parent="Theme.SplashScreen">
		<item name="windowSplashScreenBackground">{color}</item>
		<item name="windowSplashScreenAnimatedIcon">@drawable/guise_splash_blank</item>
		<item name="postSplashScreenTheme">@style/GodotAppMainTheme</item>
		<item name="android:windowIsTranslucent">false</item>
	</style>
</resources>
"""

STYLE_V31 = """<?xml version="1.0" encoding="utf-8"?>
<resources>
	<style name="GuiseSplashTheme" parent="Theme.SplashScreen">
		<item name="windowSplashScreenBackground">{color}</item>
		<item name="windowSplashScreenAnimatedIcon">@drawable/guise_splash_blank</item>
		<item name="android:windowSplashScreenBackground">{color}</item>
		<item name="android:windowSplashScreenAnimatedIcon">@drawable/guise_splash_blank</item>
		<item name="postSplashScreenTheme">@style/GodotAppMainTheme</item>
		<item name="android:windowIsTranslucent">false</item>
	</style>
</resources>
"""

BLANK = """<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
	<solid android:color="@android:color/transparent" />
	<size android:width="1dp" android:height="1dp" />
</shape>
"""


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def main():
    manifest = BUILD / "AndroidManifest.xml"
    if not manifest.exists():
        sys.exit("android/build is missing: install the Android build template first")
    write(BUILD / "res" / "values" / "guise_splash.xml", STYLE.format(color=COLOR))
    write(BUILD / "res" / "values-v31" / "guise_splash.xml", STYLE_V31.format(color=COLOR))
    write(BUILD / "res" / "drawable" / "guise_splash_blank.xml", BLANK)
    text = manifest.read_text(encoding="utf-8")
    new, n = re.subn(r'android:theme="@style/(GodotAppSplashTheme|GuiseSplashTheme)"', 'android:theme="@style/GuiseSplashTheme"', text)
    if n != 1:
        sys.exit("AndroidManifest.xml: expected one activity with the splash theme, found %d" % n)
    if "enableOnBackInvokedCallback" not in new:
        new, n = re.subn(r'(<activity\s+android:name="\.GodotApp")',
                         r'\1\n            android:enableOnBackInvokedCallback="false"', new)
        if n != 1:
            sys.exit("AndroidManifest.xml: expected one GodotApp activity, found %d" % n)
    manifest.write_text(new, encoding="utf-8")
    config = BUILD / "config.gradle"
    text = config.read_text(encoding="utf-8")
    for key in ("compileSdk", "targetSdk"):
        text, n = re.subn(r"(\b%s\s*:\s*)\d+" % key, r"\g<1>%d" % SDK, text)
        if n != 1:
            sys.exit("config.gradle: expected one %s, found %d" % (key, n))
    config.write_text(text, encoding="utf-8")
    print("android/build: launch screen", COLOR, "without the icon, API", SDK)


if __name__ == "__main__":
    main()
