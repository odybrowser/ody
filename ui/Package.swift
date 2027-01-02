// swift-tools-version: 6.0
import PackageDescription

let frameworksRunpath: [LinkerSetting] = [
    .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])
]

let sharedFeatureSources: [String: [String]] = [
    "AdBlocker": [
        "AdBlocker.swift", "BlockListCache.swift", "BlockListCatalogue+Regional.swift", "BlockListCatalogue.swift",
        "BlockListEngine.swift", "BlockListToggle.swift", "ReloadNudge.swift", "SiteBlockingReload.swift",
    ],
    "Analytics": [
        "AnalyticsCalendar.swift", "AnalyticsClient.swift", "AnalyticsEvent.swift", "AnalyticsFact.swift",
        "AnalyticsFiles.swift", "AnalyticsState.swift", "AppRelease.swift",
    ],
    "Application": [
        "AppEnvironment.swift", "ChangeFlag.swift", "ControllerLifetime.swift", "QuitCoordinator.swift",
    ],
    "Archive": [
        "ArchiveEntry+Record.swift", "AutoArchive.swift", "AutoArchiveHost.swift", "AutoArchiveThreshold.swift",
        "CloseGroup.swift", "ClosedTabs+ClosingResult.swift", "ClosedTabs+Reclose.swift", "ClosedTabs.swift",
        "DeferredUndo.swift", "Restoration.swift", "UndoRegistering.swift", "UndoStrings.swift", "WindowArchive.swift",
    ],
    "Capture": [
        "CaptureArrow.swift", "CaptureColor.swift", "CaptureCommand.swift", "CaptureDocument.swift",
        "CaptureEditing+Objects.swift",
        "CaptureEditing+Pointer.swift", "CaptureEditing+Text.swift", "CaptureEditing.swift", "CaptureFileName.swift",
        "CaptureHistory.swift", "CaptureHitTesting.swift", "CaptureMark.swift", "CaptureMarkGeometry.swift",
        "CaptureMarkStyle.swift", "CaptureNotice.swift", "CaptureProject.swift", "CaptureProjectPrompt.swift",
        "CaptureSession.swift", "CaptureStroke.swift", "CaptureTool.swift",
    ],
    "CommandBar": [
        "CommandBarCommand.swift", "CommandBarPick.swift", "CommandBarPicks.swift", "CommandBarQuery.swift",
        "CommandBarRanker.swift", "CommandBarTab.swift", "EmptyBarOrder.swift", "RankingBoosts.swift",
        "RankingCandidate.swift", "RankingInput.swift", "RankingOrder.swift", "RankingScore.swift",
        "RankingWeights.swift", "ReadableAddress.swift", "StoreCommandBarSource.swift", "TextMatch.swift",
    ],
    "Commands": [
        "CommandGate.swift", "CommandHandling.swift", "CommandState.swift", "WindowCommand+Usage.swift",
        "WindowCommand.swift",
        "WindowCommandHandlers.swift", "WindowCommands.swift", "WindowSituation.swift",
    ],
    "Developer": [
        "DeveloperCommand.swift", "DeveloperController.swift", "DeveloperModeClient.swift",
    ],
    "Dialogs": [
        "PageRequests.swift", "PermissionPrompt.swift", "ReloadPrompt.swift",
    ],
    "Downloads": [
        "DownloadCommand.swift", "DownloadFilter.swift", "DownloadItem.swift", "DownloadKind.swift",
        "DownloadText.swift", "DownloadedFile.swift", "DownloadsAction.swift", "DownloadsController.swift",
        "DownloadsDependencies.swift", "DownloadsQueries.swift",
    ],
    "Extensions": [
        "ExtensionCommand.swift", "ExtensionPicker.swift",
    ],
    "Import": [
        "ImportPlacement.swift", "ImportRecovery.swift", "ImportSelection.swift", "ImportTranslation.swift",
        "ImportedNode.swift",
    ],
    "Library": [
        "ArchiveFilter.swift", "ArchiveReader.swift", "FlyoutSource.swift", "HistoryPeriod.swift", "HistorySort.swift",
        "HistorySource.swift", "LibraryAction.swift",
        "LibraryCommand.swift", "LibraryDependencies.swift", "LibraryFile.swift", "LibraryPrivacy.swift",
        "LibraryProjections.swift", "LibrarySection.swift", "LibraryViewModel.swift", "MediaItem.swift",
        "StorableHome.swift", "VisitHistory.swift", "WindowLibrary.swift",
    ],
    "LinkRouting": [
        "KnownAuthFlow.swift", "LinkExplainedOutcome.swift", "LinkRouter.swift", "LinkRouting.swift",
        "LinkRoutingClient.swift", "PageLocks.swift", "URLLockState.swift",
    ],
    "LittleOdy": [
        "LittleArchiving.swift", "LittleCommand.swift", "LittleController.swift", "LittleEntryPoint.swift",
        "LittleFrames.swift", "LittleOpening.swift", "LittlePreferences.swift", "LittleRestoring.swift",
        "LittleReuse.swift", "LittleSession.swift",
    ],
    "LiveFolders": [
        "Feed.swift", "FeedSettings.swift", "GitHubIssueSearch.swift", "GitHubPullRequest.swift",
        "GitHubPullRequestResults.swift", "GitHubPullRequestSearch.swift", "LiveFolder.swift",
        "LiveFolderError.swift", "LiveFolderFetchInterval.swift", "LiveFolderItem.swift",
        "LiveFolderRefreshPolicy.swift", "LiveFolderRows.swift", "LiveFolderSource.swift",
    ],
    "Media": [
        "MediaControlsFlags.swift", "MediaTargeting.swift", "MediaTray.swift", "PictureInPictureConfiguration.swift",
        "PictureInPictureState.swift",
    ],
    "Navigation": [
        "FindController.swift", "FindSession.swift", "NavigationCommand.swift", "NavigationController.swift",
        "NavigationHost.swift", "NavigationTarget.swift", "URL+TextFragment.swift", "URL+TrackingRemoval.swift",
        "WaitingNavigations.swift", "WindowWaitingNavigations.swift", "ZoomState.swift",
    ],
    "Optimizer": [
        "BackgroundOptimizer.swift", "BackgroundPolicy.swift", "KeptHosts.swift", "KeptSites.swift",
        "OptimizerSettings.swift", "UsageClock.swift",
    ],
    "Peek": [
        "PeekAnchorage.swift", "PeekCommand.swift", "PeekController.swift", "PeekDismissal.swift",
        "PeekExpansion.swift", "PeekLinkPreferences.swift",
    ],
    "Presentation": [
        "FocusArbiter.swift", "FocusIntent.swift", "HostClaim.swift", "LayoutPreview.swift", "PageHostLedger.swift",
        "PageHosts.swift", "PageReadiness.swift", "PaneAvailability.swift", "PaneFocus.swift", "PaneMetrics.swift",
        "PaneRegistry.swift", "PaneSlot.swift", "PresentationChange.swift", "PresentationSource.swift",
        "PresentedPane.swift", "PresentedTab.swift", "SplitEditing+Tabs.swift", "SplitEditing.swift",
        "SplitPaneActions.swift", "StatusText.swift", "StorePresentationSource.swift", "TabPresentation.swift",
        "TopBarColorCache.swift", "TopBarColorSample.swift", "TopBarColorState.swift",
        "WindowPresentation+Layout.swift", "WindowPresentation.swift",
    ],
    "Profiles": [
        "ProfileDeletion.swift", "ProfileEntry.swift", "ProfileNameInputState.swift", "ProfileNames.swift",
        "ProfilesController.swift",
    ],
    "Sessions": [
        "RestoreBatch.swift", "RestoreWindowsPreference.swift", "SessionClaims.swift", "SessionReconciler.swift",
    ],
    "Settings": [
        "SearchChoices.swift", "SiteSearchSeed.swift",
    ],
    "Sidebar": [
        "DepartingRows.swift", "DropPlacement.swift", "FavoritesList.swift", "FolderRowState.swift",
        "OutlineCommand.swift", "OutlineFolding.swift", "SidebarCommand+Usage.swift", "SidebarCommand.swift",
        "SidebarDropPlan.swift",
        "SidebarGrab.swift", "SidebarMode.swift", "SidebarOutline.swift", "SidebarPager.swift", "SidebarPicks.swift",
        "SidebarQueries.swift", "SidebarReversals.swift", "SidebarViewPreferences.swift", "SpaceDestination.swift",
        "SplitRowState.swift", "SplitTileLayout.swift", "StoreSidebarCommands.swift", "StoreSidebarQueries.swift",
        "TabRowState.swift", "WindowSidebar.swift",
    ],
    "SidebarPreviews": [
        "CalendarPreviewEvent.swift", "PreviewRefreshGate.swift", "ProfileScoped.swift", "SignInFlows.swift",
    ],
    "Spaces": [
        "ContextStores.swift", "DirectoryInvariants.swift", "SpaceCommand.swift", "SpaceCommandHost.swift",
        "SpaceCommands.swift", "SpaceCreation.swift", "SpaceDirectory.swift", "SpaceEditorController.swift",
        "SpaceEditorHost.swift", "SpaceEntry.swift", "SpaceRecords.swift", "StoreObservation.swift",
        "StoreSpaceRecords.swift",
    ],
    "Storage": [
        "ApplicationChange.swift", "ApplicationEdit.swift", "ApplicationRecords.swift", "ApplicationStore.swift",
        "BackupRetention.swift", "ClosedWindows.swift", "DurableBatch.swift", "HeldReferences.swift",
        "RestoreData.swift", "RestoreOutline.swift", "SavedWindow.swift", "StorageCoordinator.swift",
        "StorageHealth.swift", "StorageInterfaces.swift", "WriteFailure.swift", "WritePolicy.swift", "WriteQueue.swift",
    ],
    "Switcher": [
        "RecentSwitcher.swift", "SwitcherController.swift",
    ],
    "Tabs": [
        "FaviconFiles.swift", "SavedAddresses.swift", "TabCommand.swift", "TabDuplication.swift", "TabEditing.swift",
        "TabJournal.swift", "TabQueries.swift", "TabStore.swift", "TabStoreChange.swift",
        "TidyTitleConfiguration.swift", "TidyTitleRules.swift", "WindowOutline.swift",
    ],
    "Themes": [
        "EditorColor.swift", "SpaceStyleEditor+Gestures.swift", "SpaceStyleEditor+Theme.swift",
        "SpaceStyleEditor.swift", "ThemeColorConversion.swift",
    ],
    "Toasts": [
        "ToastCenter.swift", "ToastMessage.swift",
    ],
    "Transfers": [
        "TabTransfers+Steps.swift", "TabTransfers.swift", "TransferCompletion.swift", "TransferPlan.swift",
        "TransferRecovery.swift", "TransferStep.swift",
    ],
    "Updates": [
        "AppUpdate.swift", "SoftwareUpdate.swift", "SoftwareUpdaterClient.swift", "UnattendedRestart.swift",
        "UpdateBanner.swift", "UpdateRelaunchPolicy.swift", "UpdateState.swift",
    ],
    "Windows": [
        "ClosingGroup.swift", "ContentIndex.swift", "ContentKey.swift", "Handoff.swift", "LeaveCheck.swift",
        "LiveEngine.swift", "LiveLifecycle.swift", "PendingCreation.swift", "QuitPrompts.swift", "SerialGate.swift",
        "TabClosing+Finish.swift", "TabClosing+Groups.swift", "TabClosing.swift", "TabOpening.swift", "TabPages.swift",
        "TabSwitching+Order.swift", "TabSwitching.swift", "WindowChromeCommand.swift", "WindowContextController.swift",
        "WindowCoordinator+Closing.swift",
        "WindowCoordinator+Creation.swift", "WindowCoordinator+Events.swift", "WindowCoordinator+Handoff.swift",
        "WindowCoordinator+Lifecycle.swift", "WindowCoordinator+Quit.swift", "WindowCoordinator+Reopen.swift",
        "WindowCoordinator+Returns.swift", "WindowCoordinator+WindowClose.swift",
        "WindowCoordinator.swift", "WindowHost.swift", "WindowKind.swift", "WindowLayoutActions.swift",
        "WindowLayoutPage.swift", "WindowMembership.swift", "WindowRecords.swift", "WindowRuntime.swift",
        "WindowSelection+Next.swift", "WindowSelection.swift", "WindowState.swift",
    ],
]
let featureModules: [(feature: String, dependencies: [Target.Dependency])] = [
    ("AdBlocker", []), ("Analytics", []), ("Capture", ["OdyIdentity"]), ("Dialogs", ["OdyIdentity"]),
    ("LinkRouting", ["OdyIdentity"]),
    ("LiveFolders", []), ("Media", ["OdyIdentity"]), ("Profiles", ["OdyIdentity"]),
    ("SidebarPreviews", ["OdyIdentity"]), ("Switcher", ["OdyIdentity"]), ("Updates", []),
]
let applicationFeatureModules = ["Analytics", "Capture", "LinkRouting", "Profiles", "Updates"]
let nativeFeatureFolders = [
    "AdBlocker/macOS", "Analytics/macOS", "Application/macOS", "Archive/macOS", "Capture/macOS", "CommandBar/macOS",
    "Commands/macOS",
    "Controls/macOS", "Developer/macOS", "Dialogs/macOS", "Downloads/macOS", "Extensions/macOS", "Import/macOS",
    "LegacyImport/macOS", "Library/macOS", "LinkRouting/macOS", "LittleOdy/macOS", "LiveFolders/macOS", "Media/macOS",
    "Navigation/macOS", "Optimizer/macOS", "Peek/macOS", "Presentation/macOS", "Profiles/macOS", "Settings/macOS",
    "Sidebar/macOS", "SidebarPreviews/macOS", "Spaces/macOS", "Storage/macOS", "Switcher/macOS", "Tabs/macOS",
    "Themes/macOS", "Toasts/macOS", "ToolTips/macOS", "Updates/macOS", "Windows/macOS",
]

let package = Package(
    name: "Ody",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "OdyLive", targets: ["OdyLive"]),
        .executable(name: "OdyStub", targets: ["OdyStub"]),
    ],
    dependencies: [
        .package(path: "../odk"),
        .package(url: "https://github.com/Dashlane/SwiftDomainParser", exact: "1.0.0"),
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1"),
        .package(url: "https://github.com/apple/swift-collections", exact: "1.7.8"),
        .package(url: "https://github.com/pointfreeco/swift-identified-collections", exact: "1.1.1"),
        .package(url: "https://github.com/groue/GRDB.swift", exact: "7.12.1"),
    ],
    targets: [
        .target(name: "OdyIdentity"),
        .target(
            name: "OdyDomain",
            dependencies: [
                "OdyIdentity",
                .product(name: "OrderedCollections", package: "swift-collections"),
                .product(name: "IdentifiedCollections", package: "swift-identified-collections"),
            ]
        ),
        .target(
            name: "OdyApplication",
            dependencies: [
                "OdyDomain", "OdyIdentity",
                .product(name: "IdentifiedCollections", package: "swift-identified-collections"),
            ] + applicationFeatureModules.map { .target(name: "Ody\($0)") },
            path: "Sources/Ody/Features",
            exclude: nativeFeatureFolders + featureModules.map(\.feature)
        ),
        .target(
            name: "OdyPersistence",
            dependencies: [
                "OdyApplication", "OdyDomain", "OdyIdentity", .product(name: "GRDB", package: "GRDB.swift"),
                .product(name: "IdentifiedCollections", package: "swift-identified-collections"),
            ]
        ),
        .target(
            name: "Ody",
            dependencies: [
                "OdyApplication",
                "OdyDomain",
                "OdyIdentity",
                "OdyPersistence",
                .product(name: "ODK", package: "odk"),
                .product(name: "DomainParser", package: "SwiftDomainParser"),
                .product(name: "IdentifiedCollections", package: "swift-identified-collections"),
                .product(name: "Sparkle", package: "Sparkle"),
            ] + featureModules.map { .target(name: "Ody\($0.feature)") },
            exclude: sharedFeatureSources.flatMap { feature, files in files.map { "Features/\(feature)/\($0)" } },
            resources: [
                .copy("Resources/ThemeTextures"), .copy("Resources/mark-github.svg"),
                .copy("Resources/web_content_behavior.json"), .copy("Resources/Credits.html"),
            ]
        ),
        .executableTarget(
            name: "OdyLive",
            dependencies: ["Ody", .product(name: "ODKLive", package: "odk")],
            linkerSettings: frameworksRunpath
        ),
        .executableTarget(
            name: "OdyStub",
            dependencies: ["Ody", .product(name: "ODKStub", package: "odk")],
            linkerSettings: frameworksRunpath
        ),
    ]
        + featureModules.map { feature, dependencies in
            .target(
                name: "Ody\(feature)",
                dependencies: dependencies,
                path: "Sources/Ody/Features/\(feature)",
                exclude: ["macOS"]
            )
        }
)
