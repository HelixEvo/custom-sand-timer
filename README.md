# Custom Sand Timer

A visual countdown for iPad and iPhone. Save an activity with its own duration and picture, then watch gold sand fall until time is up.

| Hometime | Swimming | Lunch |
| :--: | :--: | :--: |
| ![A cottage on a leafy lane](CustomSandTimer/Assets.xcassets/Hometime.imageset/Hometime.jpg) | ![A pool with colourful floats](CustomSandTimer/Assets.xcassets/Swimming.imageset/Swimming.jpg) | ![A picnic with a sandwich, apple and juice](CustomSandTimer/Assets.xcassets/Lunch.imageset/Lunch.jpg) |
| 5 hours | 30 minutes | 20 minutes |

## Use the app

- Tap **Timers** to pick a saved timer or create one with **New timer**. One countdown can be active at a time.
- Tap **Edit** to change the name, duration or picture. Pick one of the illustrated scenes or **Choose a photo**. Durations range from one second to 999 hours, 59 minutes and 59 seconds.
- **Start** releases the sand. **Pause** holds the sand in place. **Resume** continues from that instant. **Reset** sends all the sand back to the top.
- Open **…** to hide the countdown digits, allow the screen to sleep while running, or enable a finish notification. Alerts are off by default. Your notification and Focus settings affect delivery.
- To delete a timer, select it and choose **Edit → Delete timer**. The last remaining timer can be edited or replaced.

The ring and the glass both show elapsed time. At the halfway point, half the sand by volume has transferred. The app saves the finish time when a timer starts and the exact remaining duration when it pauses. Closing the app or locking the screen does not pause a running timer. Reduce Motion keeps the sand levels and clock moving without the individual animated grains.

## Home Screen widgets

Open the app once and select your timer. Touch and hold the Home Screen, choose **Edit → Add Widget**, search for **Custom Sand Timer**, then swipe through the layouts and sizes. You can add both styles at once.

- **Custom Sand Timer** shows the picture, hourglass, progress ring, activity name and remaining time. The button starts, pauses, resumes or restarts the selected timer. Tap the rest of the widget to edit or reset in the app.
- **Simple Hourglass** shows just the picture, glass and ring. Tap it to open the app. Its display stays minimal even when you choose to show numbers in the app.

Both follow the same selected countdown. Small, medium and large sizes work on iPhone and iPad, with extra large available on iPad. Full-colour mode shows the picture. iOS may simplify colours and backgrounds when tinting widgets.

The detailed countdown uses system timer text. The sand updates at scheduled points, including the finish, and after timer actions. WidgetKit can combine or delay updates, especially for short timers. Open the app for continuous falling grains.

## Run in Xcode

Open **CustomSandTimer.xcodeproj** with Xcode 16 or newer. Select the **CustomSandTimer** scheme and an iOS 17 or later iPad or iPhone simulator, then choose **Product → Run**. No external packages or services are required.

Choose the same development team under **Signing & Capabilities** for both targets. Use automatic signing and confirm the **App Groups** capability has the same checked group for both.

| Item | Identifier |
| --- | --- |
| App | `com.helixevo.customsandtimer` |
| Widget extension | `com.helixevo.customsandtimer.widget` |
| App Group | `group.com.helixevo.customsandtimer` |

If the existing app uses a different bundle identifier, set `TIMER_BUNDLE_ID` under the project's Build Settings to that identifier. The widget ID and `TIMER_APP_GROUP` derive from it. Register the matching group for both targets with your team. The main scheme builds and embeds the extension. Archive and upload the app once, using the main app's App Store Connect record. This product is independent of Day & Night Timer.

Before release, check both widget styles with a short countdown, pause and resume from the Home Screen, then reopen the app. Verify that switching between a photo and a built-in background updates both widgets. Check notifications on the device if enabled.

## Data on the device

The system photo picker provides only the pictures you select. The app saves a resized copy without the source metadata in its own Application Support folder. Replacing or deleting a saved photo background removes its local copy and leaves the original in Photos. The saved timer library stays in the app’s own preferences. The App Group contains only the selected timer, countdown state, widget action and alert preference. Only a small preview of the currently selected photo is copied to that group. Selecting another background removes the previous preview. A photo chosen for a timer can be visible on the Home Screen. The app has no accounts, analytics or upload service.

## App Store screenshots

Under **Actions → Custom Sand Timer screenshots**, choose **Run workflow** and select the release branch. This is a manual workflow. Pushes, merges and app releases do not start it. Download the three device archives from the run's **Artifacts** section within 30 days. Unzip each archive before uploading the numbered images to App Store Connect.

For a local capture on a Mac with Xcode, Python 3 and an iOS Simulator runtime, run `python3 Scripts/store_screenshots.py`. To capture just the iPad, use `python3 Scripts/store_screenshots.py --device iPad`. The output goes to `build/AppStoreScreenshots/`.

The capture runs the app's SwiftUI views on new simulators using example timers, English (UK) and a hidden status bar. It checks resolution and opacity, then removes only the simulators it created. It uses a temporary build and leaves the app, signing settings and personal timer data alone.
