# Software updates

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

Ody finds, downloads and installs updates through Sparkle and shows Arc's
banners in the sidebar. With Automatic Updates on, it restarts by itself
after time away when nothing would be lost.

## Where it lives

- `Features/Updates/` holds `UpdateState` with every transition,
  `UpdateRelaunchPolicy` with the blockers under Arc's reason names, and the
  banner values.
- `Features/Updates/macOS/` holds `SoftwareUpdate`, the application's owner,
  `UnattendedRestart`, `MacLifecycle`, the updater window and the banners.
  `SoftwareUpdaterClient+Live.swift` is the only file that imports Sparkle.
- A restart asks the quit coordinator first. The relaunch helper starts when
  the quit commits.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Update views and native code

From `MacLifecycle/MacLifecycle.swift`, now `Features/Updates/macOS/MacLifecycle.swift`.

- **`MacLifecycle`**: Arc's `MacLifecycle`: the times the user is away from the Mac. As Arc's older rule, which an install held in December 2026: when one that lasted longer than the delay ends, the app may restart into a staged update.
- **`MacLifecycle.inactivityDelay`**: Arc's `auto-update-inactivity-delay-in-seconds`, a remote value, as that install held it.

From `SidebarBanner/SidebarBanner.swift`, now `Features/Updates/macOS/SidebarBanner.swift`.

- **`SidebarBanner`**: Arc's `SidebarBanner`, with the two banners Ody has.
- **`SidebarBannerView..updateSummary`**, at `UpdateSummaryBanner(`: Ody's own: the click that opens the notes dismisses the banner too, where Arc's stays.

From `SoftwareUpdaterClient/SoftwareUpdaterClient+Live.swift`, now `Features/Updates/macOS/SoftwareUpdaterClient+Live.swift`.

- **`SoftwareUpdaterClient.live`**: `scripts/package.sh` writes the feed into the bundle; a `scripts/run.sh` build has none and never updates.
- **`SoftwareUpdateManager`**: Arc's `SoftwareUpdateManager`: the Sparkle updater and its delegate. As Arc's Info.plist, the bundle's tells Sparkle to check on its own schedule and to download what it finds without asking.
- **`SoftwareUpdateManager.installAndQuitHandler`**: Installs the update behind the banner at once and relaunches. Without it a staged update installs when the app quits.
- **`SoftwareUpdateManager.downloadUpdate`**: Ody's own, for the banner of an update the user put off: a new check takes the update without asking again. Sparkle brings a check that is already running to the front instead.
- **`SoftwareUpdateManager.didDownloadUpdate`**: Ody's own timing for Arc's `didDownloadUpdate`: sent once the update can be installed, so the banner's button always has something to install.
- **`SoftwareUpdateManager.willInstallAndRelaunch`**: Sparkle's helper now asks the app to quit, and in about one press in ten on Chromium it never did. Ody's own: an app that nothing has asked a second later asks itself, the way the helper would have. The timer keeps the ask out of the main queue, where a quit that waits on a page could not go on, and runs in every mode so that a quit already waiting turns it away.
- **`SoftwareUpdateManager.updater`**: The update behind the banner is gone, its installer with it, and Sparkle's block would install nothing. The next check brings it back.
- **`CustomUserDriver`**: Arc's `CustomUserDriver`, with Arc's windows and words for a check the user asked for. An update Sparkle stages in the background never asks it.
- **`CustomUserDriver.showUpdateFound`**, at `guard state.stage == .downloaded, let manager else { return reply(.dismiss) }`: A downloaded update comes here when the bundle is not the user's to replace, in `/Applications` on an account that is no administrator's: Sparkle stages nothing until an answer lets it ask for a password. Ody's own: the banner offers this update too, and its button is that answer, good once.
- **`CustomUserDriver.answer`**, at `if accepted { downloadingStatusController = statusController("", onClose: nil, shown …`: The update's later steps show in a window of their own, which the banner's update has none of.
- **`CustomUserDriver.answer`**, at `if !accepted { manager?.didFindUpdate(appcastItem) }`: Ody's own: an update put off stays on offer in the banner.
- **`CustomUserDriver.showDownloadDidStartExtractingUpdate`**, at `downloadingStatusController?.onClose = nil`: As Arc: the download's cancellation ends with the download, as Sparkle asks.
- **`CustomUserDriver.showReady`**, at `controller.onClose = { [weak self] in`: Sparkle keeps the update it was ready to install, and its next check installs it without asking again. Ody's own: the banner then offers the restart.
- **`CustomUserDriver.closeCheckingStatus`**: The check's window gives way to what the check found, without cancelling it.
- **`CustomUserDriver.statusController`**: As in Arc's status window, the button closes it until a step gives it another job.

From `SidebarBanner/UpdateAvailableBanner.swift`, now `Features/Updates/macOS/UpdateAvailableBanner.swift`.

- **`UpdateAvailableBanner`**: Arc's `UpdateAvailableBanner`: the card's rows are the Automatic Updates box and the button.
- **`SidebarBannerCard`**: What Arc's update banners share: a 24 pt pill that the pointer, after 0.3 s over it, opens upward into a card with the rows, and that closes as the pointer leaves.
- **`SidebarBannerCard.body`**, at `ZStack {`: As seen in Arc: the rows come with the card, so the button's colours start their turn at each opening, and they keep their places about the card's middle while its top carries the title up.
- **`SidebarBannerCard.height`**, at `if let dismissAction, isHovered || isExpanded {`: Ody's own: the pill shows it too once the pointer is over it. Arc's was seen on the card only.
- **`SidebarBannerHeight`**: The height the banner asks the sidebar for, which changes at once where the card's own is animated.
- **`AnimatedHeight`**: The card's height laid out afresh at each frame, which the title follows with no animation of its own: left to SwiftUI's, the title ran ahead of the card's edge.
- **`PrimaryButton`**: Arc's `PrimaryButton` and its style: 24 pt tall, pressed to 0.97 on a spring.
- **`ButtonBackground`**: Arc's `ButtonBackground`: over the theme's darkest colour, two blurred capsules of it turn against each other, one brightened and once round in 8 s, one darkened and once round in 20 s, both in hard light.

From `SidebarBanner/UpdateSummaryBanner.swift`, now `Features/Updates/macOS/UpdateSummaryBanner.swift`.

- **`UpdateSummaryBanner`**: Arc's `updateSummary` banner after an update, without its Gift row. Sizes are read off a screenshot of Arc's card; the row's hover fill and the icon's colour are Ody's own.

From `SoftwareUpdaterClient/UpdaterContentView.swift`, now `Features/Updates/macOS/UpdaterContentView.swift`.

- **`UpdaterContentView`**: What Arc's `UpdaterStatusView` and `UpdaterWindowView` each build for themselves: its window background without a theme, the app's icon and the button. Sizes are Arc's; the colours were measured on its dark window, and the light ones mirror them.
- **`UpdaterButton`**: Arc's `HoverableButton` as its updater styles it. The shadow stands in for Arc's `CellDropShadow` image, which fades over 10 pt around the button.
- **`UpdaterButton.updateBackground`**: Arc's `UpdaterButtonBackgroundColor`.

From `SoftwareUpdaterClient/UpdaterStatusController.swift`, now `Features/Updates/macOS/UpdaterStatusController.swift`.

- **`UpdaterStatusController`**: Arc's `UpdaterStatusController`: the window that follows a check or a download, with Arc's window settings.
- **`UpdaterStatusController.onClose`**: The window was closed by its close button.
- **`UpdaterStatusController.init`**, at `window.hidesOnDeactivate = true`: Only this one of Arc's two updater windows leaves the screen with the app.
- **`UpdaterWindow`**: The window of Arc's two updater controllers: floating, its content under a clear title bar.

From `SoftwareUpdaterClient/UpdaterStatusView.swift`, now `Features/Updates/macOS/UpdaterStatusView.swift`.

- **`UpdaterStatusView`**: Arc's `UpdaterStatusView`: a status line and a progress bar between the icon and the button.
- **`UpdaterStatusView.progress`**: Nil for a bar that shows no amount. Arc switches one bar between the two, and macOS 26 goes on sweeping a bar that was ever animated after it is given an amount. Ody's own: a bar for each, in one place.

From `SoftwareUpdaterClient/UpdaterWindowController.swift`, now `Features/Updates/macOS/UpdaterWindowController.swift`.

- **`UpdaterWindowController`**: Arc's `UpdaterWindowController`: the answer to a check, an update to take or none. Closing the window answers as its second button would.
- **`UpdaterWindowController.dismiss`**: Closes without an answer, for an update Sparkle has let go of.

From `SoftwareUpdaterClient/UpdaterWindowView.swift`, now `Features/Updates/macOS/UpdaterWindowView.swift`.

- **`UpdaterWindowView`**: Arc's `UpdaterWindowView`: the app's name and version over a line about the update and its buttons. Arc's shows the update's notes beside them, which Ody leaves out, so the window ends under the buttons, as Arc's does when up to date.

### Update rules

From `SoftwareUpdaterClient/SoftwareUpdaterClient.swift`, now `Features/Updates/SoftwareUpdaterClient.swift`.

- **`AppUpdate`**: Arc's `AppUpdate`.
- **`SoftwareUpdaterClient`**: Arc's `SoftwareUpdaterClient`, cut to what the update banner and Check for Updates… need. Arc's wraps Sparkle, as the live one does. A bundle that names no feed runs with the disabled one, which reports nothing.
- **`SoftwareUpdaterClient.DelegateAction.didFindUpdate`**: The user put off an update that a check they asked for found.
- **`SoftwareUpdaterClient.DelegateAction.didShowUpdate`**: The window of a check the user asked for has the update now, whatever the banner offered.
- **`SoftwareUpdaterClient.downloadUpdate`**: Takes on an update the user put off, as the Download button of the check's window does.

From `SharedAppFeature/SoftwareUpdate.swift`, which is gone. Its members are in `Features/Updates/SoftwareUpdate.swift`, `Features/Updates/UpdateState.swift`.

- **`SoftwareUpdate`**: Arc's `SoftwareUpdate`: the update the updater has, and the restart that installs it.
- **`SoftwareUpdate.isReadyToInstall`**: Ody's own: false for an update the user put off in the window of a check they asked for. Arc's banner for that isn't traced.
- **`SoftwareUpdate.willSimulateRestart`**: Arc's `willSimulateRestart`: the update came from the Developer menu, and its restart only relaunches.
- **`SoftwareUpdate.showsUpdateSummary`**: Arc's `updateSummaryBannerEligibilityState`, held for this launch only: a launch the banner was left untouched in is its last. Ody's own, as Arc's rule isn't traced.
- **`SoftwareUpdate.shouldAutomaticallyUpdate`**: Arc's key, which the banner's box and General's switch both hold: the app restarts into a staged update by itself while the user is away. Off until turned on, as Arc's help article has it; what Arc registers is unknown.
- **`SoftwareUpdate.updateTerminationCanceled`**: Arc's `updateTerminationCanceled`: a restart into the update that was turned away is tried again after the next time away, whatever the preference says.
- **`SoftwareUpdate.followsAutomaticUpdate`**: Read on every launch, whatever else is true, so the key never outlives the launch it was set for.
- **`SoftwareUpdate..didAbort`**, at `isRelaunching = false`: Ody's own: an install that failed before the quit is no restart under way.
- **`SoftwareUpdate.UpdateKind`**: Arc's `performUpdate(.automatic / .manual)`.
- **`SoftwareUpdate.updateRelaunchCancelled`**: Arc's `updateRelaunchCancelled`. Ody's own: the launch after a later quit is no update's relaunch.
- **`SoftwareUpdate.canRestartUnattended`**: Arc's first checks before an unattended restart: an update is staged, and the preference is on or an earlier restart was turned away.
- **`SoftwareUpdate.releasesURL`**: Ody's own stand-in for Arc's release notes page.
- **`SoftwareUpdate.launchFollowsAutomaticUpdate`**: Arc's key, set before an unattended restart: the launch that follows brings the last session and the Little windows back, and clears it.
- **`SoftwareUpdate.launchFollowsUpdate`**: Ody's own rule, as Arc's isn't traced: this build's number is above the one the last launch recorded. A build from before the record leaves none, and neither does a fresh install; Sparkle's last check time, which only a build that has run before has, tells them apart, so this runs before the updater starts. A `scripts/run.sh` build shares the packaged one's defaults under a number of its own and stays out of the record.
- **`SoftwareUpdate.checkForUpdatesMenuTitle`**: Arc's `checkForUpdatesMenuTitle`.
- **`SoftwareUpdate.checkForUpdatesMenuItemEnabled`**: Sparkle's rule for its menu item, which an update that is ready passes by. Ody's own: never in a build that has no updater.
- **`SoftwareUpdate.sidebarBanner`**: As Arc's `AppData+SidebarBanner` builds its newer update banner, with its words.

Return to the [feature inventory](../README.md).
