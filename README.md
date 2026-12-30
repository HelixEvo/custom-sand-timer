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

## Sync saved timers with iCloud

Sync is optional and off by default. On the iPad or iPhone you want to start with, open **… → iCloud Sync** and turn on **Sync with iCloud**. Wait for **Last synced** before enabling it on another device signed in to the same Apple Account.

- The first device supplies the initial library, **Show countdown** and **Keep screen awake**. Other devices add their existing custom timers. Unchanged starter examples do not reappear after deletion.
- Timer names, durations, built-in backgrounds and resized custom photos sync. Your current selection, countdown, child lock, PIN, finish alerts and widget layout stay local. Changes to the selected timer wait while it is running, paused or locked.
- Changes save locally when offline. The app retries while open and refreshes when it becomes active. Open **… → iCloud Sync → Sync Now** to request a refresh. Changes can take time to appear.
- After the initial sync, edits to different timers merge. For simultaneous edits to one timer, the last successful edit wins. Deleting a timer takes precedence over editing it. One timer is always kept.
- Turning sync off keeps both copies. Changes made offline or with sync off are compared against the last synced version when you reconnect. Switching Apple Accounts pauses sync until the original account returns.

## Child lock

Open **… → Child lock** and choose **Start and lock**, **Resume and lock** or **Lock controls**, depending on the current countdown. The timer, sand and finish alert keep working. The controls stay hidden after the timer finishes or the app reopens. The detailed widget also hides its button and ignores taps from an older widget display.

To unlock, hold the **bottom-left corner** of the timer for **three seconds** until the ring fills. Release early to cancel. With VoiceOver, activate **Unlock timer controls**. This option prevents accidental taps. Anyone who knows the gesture can use it.

For extra protection, choose **Use a PIN…** when locking. Create and confirm a four-digit PIN the first time. After the same three-second hold, enter the PIN to unlock. Five incorrect attempts trigger a 30-second wait. To change the PIN while unlocked, choose **Use a PIN… → Change PIN** and verify the current PIN.

Keep the optional PIN safe. The app stores it in this device’s private Keychain. Only the lock mode is shared with the widget in the timer state. There is no account or device passcode override. For a single-app session on a shared iPad, you can also use [Guided Access](https://support.apple.com/en-gb/111795).

## Home Screen widgets

Open the app once and select your timer. Touch and hold the Home Screen, choose **Edit → Add Widget**, search for **Custom Sand Timer**, then swipe through the layouts and sizes. You can add both styles at once.

- **Custom Sand Timer** shows the picture, hourglass, progress ring, activity name and remaining time. The button starts, pauses, resumes or restarts the selected timer. Tap the rest of the widget to edit or reset in the app.
- **Simple Hourglass** shows just the picture, glass and ring. Tap it to open the app. Its display stays minimal even when you choose to show numbers in the app.

Both follow the same selected countdown. Small, medium and large sizes work on iPhone and iPad, with extra large available on iPad. Full-colour mode shows the picture. iOS may simplify colours and backgrounds when tinting widgets.

The detailed countdown uses system timer text. The sand updates at scheduled points, including the finish, and after timer actions. WidgetKit can combine or delay updates, especially for short timers. Open the app for continuous falling grains.

## Run in Xcode

Open **CustomSandTimer.xcodeproj** with Xcode 16 or newer. Select the **CustomSandTimer** scheme and an iOS 17 or later iPad or iPhone simulator, then choose **Product → Run**. No third-party packages or services are required.

Choose the same development team under **Signing & Capabilities** for both targets. Use automatic signing and confirm the **App Groups** capability has the same checked group for both.

| Item | Identifier |
| --- | --- |
| App | `com.helixevo.customsandtimer` |
| Widget extension | `com.helixevo.customsandtimer.widget` |
| App Group | `group.com.helixevo.customsandtimer` |
| Main app iCloud container | `iCloud.com.helixevo.customsandtimer` |

If the existing app uses a different bundle identifier, set `TIMER_BUNDLE_ID` under the project's Build Settings to that identifier. The widget ID and `TIMER_APP_GROUP` derive from it. Register the matching group for both targets with your team. The main scheme builds and embeds the extension. Archive and upload the app once, using the main app's App Store Connect record. This product is independent of Day & Night Timer.

On the **CustomSandTimer** app target, open **Signing & Capabilities → iCloud**. Confirm **CloudKit** and **Key-value storage** are enabled. Select the existing `iCloud.com.helixevo.customsandtimer` container (or `iCloud.<app bundle ID>` for a customised ID). If missing, check the team and refresh the container list. Use **+** only if the exact container is still absent. Keep the widget on App Groups only.

### iCloud release checklist

The app creates the private `CustomSandTimer` zone, the `library-v1` record and the photo records. Key-value storage carries only a random change signal. No query indexes or manually created records are needed.

| Record type | Field | CloudKit type |
| --- | --- | --- |
| `TimerLibrary` | `settings` | Encrypted Bytes |
| `TimerPhoto` | `jpeg` | Asset |

1. **Before TestFlight**, open [CloudKit Console](https://icloud.developer.apple.com/) and select this app’s container. Check **Production → Schema → Record Types** against the table, including field types. TestFlight and the App Store both use Production. If it matches, go straight to the device checks.
2. **If a type or field is missing**, use a build connected to Development. On a signed-in device, enable sync and save a timer with a custom photo so both record types are written. Check **Development → Schema → Record Types**. You can also add missing types and fields there using the table. If an existing Production field has the wrong type, plan a compatible migration before deploying.
3. **Review the changes** under **Deploy Schema Changes** in Development. With release approval, [deploy the schema](https://developer.apple.com/documentation/cloudkit/deploying-an-icloud-container-s-schema) and repeat the Production check. Development records stay in Development. Ordinary edits to data inside `settings` need no schema deployment.

**Device checks**

Use two iPads on the same Apple Account and in the same environment. Run these checks in Development and again in TestFlight before App Store submission.

- Enable sync on one device and wait for success before enabling the other.
- Create a timer with a custom photo on the first iPad and confirm the name, duration and picture arrive on the second. Edit the duration there and check it returns to the first. Use **… → iCloud Sync → Sync Now** and check **Last synced**. The active countdown and PIN stay local.
- Edit while offline, reconnect and confirm the change arrives. Turn off sync and check the local copy remains available.

Before release, check both widget styles with a short countdown, pause and resume from the Home Screen, then reopen the app. Verify that switching between a photo and a built-in background updates both widgets. Check notifications on the device if enabled.

## Data on the device

The system photo picker provides only the pictures you select. The app saves a resized copy without the source metadata in its own Application Support folder. Replacing or deleting a saved photo background removes its local copy and leaves the original in Photos. The app keeps a local library in preferences, including the last synced settings when available. The App Group contains only the selected timer, countdown state, widget action and alert preference. Only a small preview of the currently selected photo is copied to that group. Selecting another background removes the previous preview. A photo chosen for a timer can be visible on the Home Screen. The app has no separate account system or analytics. See the [privacy policy](PRIVACY.md) for details about optional iCloud storage.

## App Store screenshots

Under **Actions → Custom Sand Timer screenshots**, choose **Run workflow** and select the release branch. This is a manual workflow. Pushes, merges and app releases do not start it. Download the three device archives from the run's **Artifacts** section within 30 days. Unzip each archive before uploading the numbered images to App Store Connect.

For a local capture on a Mac with Xcode, Python 3 and an iOS Simulator runtime, run `python3 Scripts/store_screenshots.py`. To capture just the iPad, use `python3 Scripts/store_screenshots.py --device iPad`. The output goes to `build/AppStoreScreenshots/`.

The capture runs the app's SwiftUI views on new simulators using example timers, English (UK) and a hidden status bar. It checks resolution and opacity, then removes only the simulators it created. It uses a temporary build and leaves the app, signing settings and personal timer data alone.
