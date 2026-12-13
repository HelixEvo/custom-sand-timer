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

## Run in Xcode

Open **CustomSandTimer.xcodeproj** with Xcode 16 or newer. Select the **CustomSandTimer** scheme and an iOS 17 or later iPad or iPhone simulator, then choose **Product → Run**. No external packages or services are required.

For a physical device, select the **CustomSandTimer** target and choose your development team under **Signing & Capabilities**. The bundle identifier is `com.helixevo.customsandtimer`. Use an identifier registered to your team if necessary. The app is independent of Day & Night Timer and requires no App Group or location access.

## Data on the device

The system photo picker provides only the pictures you select. The app saves a resized copy without the source metadata in its own Application Support folder. Replacing or deleting a saved photo background removes its local copy and leaves the original in Photos. Timer settings and countdown state are stored in the app’s preferences. The app has no accounts, analytics or upload service.
