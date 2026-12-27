import AppKit
import OdyPersistence

extension ApplicationLaunch {
    static func refuse(_ launch: StorageLaunch) -> Never {
        NSLog("Ody: storage did not open (%@): %@", launch.outcome, launch.failure ?? "")
        let directory = AppEngine.dataDirectory
        let points =
            launch.outcome == "importRefused"
            ? LegacyRecovery.points(in: directory, fallback: SidebarState.initial())
            : StorageRecovery.points(in: directory)
        if let scriptedRecovery {
            guard points.indices.contains(scriptedRecovery), (try? points[scriptedRecovery].restore()) != nil else {
                exit(2)
            }
            exit(0)
        }
        guard presentsAlerts else { exit(1) }
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = "\(name) could not open your data"
        alert.informativeText = """
            Nothing was changed. \(name) will quit so the saved data stays as it is.

            \(launch.outcome): \(launch.failure ?? "")
            """
        let choices = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 360, height: 26))
        if !points.isEmpty {
            alert.informativeText += """


                You can also restore an earlier copy. The data that could not be opened stays on disk.
                """
            choices.addItems(withTitles: points.map(\.label))
            alert.accessoryView = choices
            alert.addButton(withTitle: "Quit")
            alert.addButton(withTitle: "Restore and Relaunch")
        } else {
            alert.addButton(withTitle: "Quit")
        }
        guard alert.runModal() == .alertSecondButtonReturn, points.indices.contains(choices.indexOfSelectedItem) else {
            exit(1)
        }
        do {
            try points[choices.indexOfSelectedItem].restore()
        } catch {
            NSAlert(error: error).runModal()
            exit(1)
        }
        ApplicationRelaunch.startHelper()
        exit(0)
    }
}
