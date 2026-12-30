"""Capture App Store Connect screenshots on fresh simulators, using only example timers."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "build" / "AppStoreScreenshots"
BUNDLE = "com.helixevo.customsandtimer"
DEVICES = {
    "iPhone": (["iPhone 17 Pro", "iPhone 16 Pro", "iPhone 17", "iPhone 16"],
               {(1206, 2622), (1179, 2556)}),
    "iPhone-Large": (["iPhone 17 Pro Max", "iPhone 16 Pro Max", "iPhone 16 Plus", "iPhone 15 Pro Max"],
                     {(1320, 2868), (1290, 2796)}),
    "iPad": (["iPad Pro 13-inch (M5)", "iPad Pro 13-inch (M4)", "iPad Air 13-inch (M3)",
              "iPad Air 13-inch (M2)"], {(2064, 2752), (2048, 2732)}),
}
# Filename, selected built-in timer, remaining seconds (zero for ready), sheet, show time.
SCENES = [
    ("01-Swimming", "Swimming", 750, "", True),
    ("02-My-Timers", "Swimming", 0, "library", True),
    ("03-Edit-Timer", "Hometime", 0, "editor", True),
    ("04-Lunch-Simple", "Lunch", 360, "", False),
    ("05-Hometime", "Hometime", 12600, "", True),
]
SYNC_SCENES = [
    ("06-iCloud-Sync", "Swimming", 0, "sync", True),
    ("07-iCloud-Synced", "Hometime", 0, "synced", True),
]


def sim(*args, **kwargs):
    return subprocess.check_output(["xcrun", "simctl", *args], text=True, timeout=600, **kwargs).strip()


def replace_once(path, old, new):
    text = path.read_text()
    if text.count(old) != 1:
        raise RuntimeError(f"Update the screenshot fixture for {path.name}: {old}")
    path.write_text(text.replace(old, new))


def build(work):
    # Only the disposable simulator copy gets sample input. The app's layout, artwork,
    # controls and hourglass are the production SwiftUI views.
    for folder in ["CustomSandTimer.xcodeproj", "CustomSandTimer", "CustomSandTimerWidget", "Shared"]:
        shutil.copytree(ROOT / folder, work / folder, ignore=shutil.ignore_patterns("xcuserdata"))
    app = work / "CustomSandTimer"
    model = app / "TimerModel.swift"
    replace_once(model, "    init() {", """    init() {
        let demo = ProcessInfo.processInfo.environment
        if let sample = ActivityTimer.examples.first(where: { $0.name == demo["CST_ACTIVITY"] }),
           let seconds = Double(demo["CST_SECONDS"] ?? "") {
            let start = Date()
            anchor = (wall: start, instant: ContinuousClock().now)
            let state: Countdown = seconds > 0 ? .running(until: start.addingTimeInterval(seconds)) : .ready
            let synced = demo["CST_SHEET"] == "synced"
            library = Library(selected: sample.id, countdown: state,
                              syncEnabled: synced, syncOwner: synced ? "preview" : nil)
            return
        }""")
    # Keep the same example time on all device sizes while allowing grains to animate.
    replace_once(model, "countdown.remaining(at: timerNow,", "countdown.remaining(at: anchor.wall,")
    view = app / "ContentView.swift"
    for flag, sheet in [("showTimers", "library"), ("editTimer", "editor")]:
        replace_once(view, f"var {flag} = false",
                     f'var {flag} = ProcessInfo.processInfo.environment["CST_SHEET"] == "{sheet}"')
    replace_once(view, "var showSync = false",
                 'var showSync = ["sync", "synced"].contains(ProcessInfo.processInfo.environment["CST_SHEET"] ?? "")')
    # Present the real options sheet without account observers or CloudKit tasks.
    # Only this temporary build uses the sample last-sync time.
    sync = app / "TimerSync.swift"
    source = sync.read_text()
    start = source.index("    func body(content: Content)")
    end = source.index("    private var options:", start)
    replace_once(sync, source[start:end], """    func body(content: Content) -> some View {
        content.sheet(isPresented: $presented) {
            options.statusBarHidden(true).onAppear {
                if model.syncEnabled { status = "Last synced at 09:41" }
                let ready = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("tmp/cst-sync")
                try? Data().write(to: ready)
            }
        }
    }

""")
    replace_once(app / "CustomSandTimerApp.swift", "ContentView()", "ContentView().statusBarHidden(true)")
    subprocess.run(["xcodebuild", "-quiet", "-project", "CustomSandTimer.xcodeproj",
                    "-scheme", "CustomSandTimer", "-configuration", "Debug",
                    "-destination", "generic/platform=iOS Simulator",
                    "-derivedDataPath", str(work / "DerivedData"), "ARCHS=" + os.uname().machine,
                    "ONLY_ACTIVE_ARCH=YES", "CODE_SIGNING_ALLOWED=NO", "build"], cwd=work, check=True)
    return work / "DerivedData/Build/Products/Debug-iphonesimulator/CustomSandTimer.app"


def create_device(family):
    info = json.loads(sim("list", "-j"))
    runtimes = [r for r in info["runtimes"] if r.get("isAvailable") and
                r["identifier"].startswith("com.apple.CoreSimulator.SimRuntime.iOS-")]
    kinds = {d["name"]: d["identifier"] for d in info["devicetypes"]}
    for runtime in sorted(runtimes, key=lambda r: tuple(map(int, r["version"].split("."))), reverse=True):
        for name in DEVICES[family][0]:
            if name in kinds:
                try:
                    return sim("create", "Custom Sand Timer " + family, kinds[name], runtime["identifier"])
                except subprocess.CalledProcessError:
                    continue
    raise RuntimeError(f"No compatible {family} with an available iOS runtime in Xcode.")


def capture(device, directory, scene):
    name, activity, seconds, sheet, digits = scene
    print(f"Capturing {name} on {directory.name}")
    env = dict(os.environ, SIMCTL_CHILD_CST_ACTIVITY=activity, SIMCTL_CHILD_CST_SECONDS=str(seconds),
               SIMCTL_CHILD_CST_SHEET=sheet)
    ready = None
    if sheet in ("sync", "synced"):
        ready = Path(sim("get_app_container", device, BUNDLE, "data")) / "tmp/cst-sync"
        ready.unlink(missing_ok=True)
    sim("launch", "--terminate-running-process", device, BUNDLE, "-AppleLanguages", "(en-GB)",
        "-AppleLocale", "en_GB", "-showTime", "YES" if digits else "NO", env=env)
    # A cold simulator may still be showing the launch screen or timer.
    deadline = time.monotonic() + 180
    while ready is not None and not ready.exists():
        if time.monotonic() >= deadline:
            raise RuntimeError(f"iCloud Sync did not appear for {name} on {directory.name}")
        time.sleep(0.5)
    path = directory / (name + ".jpg")
    for delay in (12 if name.startswith("01") else 6, 8, 12):
        time.sleep(delay)
        try:
            sim("io", device, "screenshot", "--mask=ignored", "--type=jpeg", str(path))
        except subprocess.CalledProcessError:
            sim("io", device, "screenshot", "--type=jpeg", str(path))
        data = subprocess.check_output(["sips", "-g", "pixelWidth", "-g", "pixelHeight",
                                        "-g", "hasAlpha", str(path)], text=True)
        props = dict(line.strip().split(": ", 1) for line in data.splitlines() if ": " in line)
        size = (int(props["pixelWidth"]), int(props["pixelHeight"]))
        if size not in DEVICES[directory.name][1]:
            raise RuntimeError(f"Unexpected resolution for {path}: {size}")
        if props.get("hasAlpha") == "no" and path.stat().st_size > 45000:
            print(f"{path.name}: {size[0]} × {size[1]}, opaque")
            return hashlib.sha256(path.read_bytes()).digest()
        path.unlink()
    raise RuntimeError(f"Could not capture an opaque, nonblank {name} screen.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--device", choices=DEVICES, help="Capture one size instead of all three")
    parser.add_argument("--sync-only", action="store_true", help="Capture only the two iCloud Sync views")
    args = parser.parse_args()
    scenes = SYNC_SCENES if args.sync_only else SCENES + SYNC_SCENES
    with tempfile.TemporaryDirectory(prefix="custom-sand-") as tmp:
        work = Path(tmp)
        app = build(work)
        for family in ([args.device] if args.device else DEVICES):
            directory = work / family
            directory.mkdir()
            device = create_device(family)
            try:
                sim("bootstatus", device, "-b")
                sim("install", device, str(app))
                hashes = {capture(device, directory, scene) for scene in scenes}
                if len(hashes) != len(scenes):
                    raise RuntimeError(f"Duplicate screenshots for {family}")
                target = OUTPUT / family
                target.mkdir(parents=True, exist_ok=True)
                for shot in directory.glob("*.jpg"):
                    shutil.copy2(shot, target / shot.name)
                print(f"Saved {len(hashes)} screenshots in {target}")
            finally:
                for command in ("shutdown", "delete"):
                    subprocess.run(["xcrun", "simctl", command, device], check=False)


if __name__ == "__main__":
    main()
