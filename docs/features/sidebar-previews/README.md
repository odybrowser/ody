# Live Folders and sidebar previews

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

A GitHub Live Folder lists a profile's open pull requests. A pinned Gmail,
Outlook or Google Calendar tab shows a preview on hover. Each refresh and
each sign-in belongs to the profile it started for.

## Where it lives

- `Features/LiveFolders/` holds the pull request values, the saved folder
  record, the row plan and the refresh policy.
  `macOS/LiveFolderRefreshes` runs one job per folder for the application.
- `Features/SidebarPreviews/` holds the 60 s refresh gate, the per-profile
  registry and the sign-in flows keyed by tab. `macOS/AccountPreviews` keeps
  the application's registries, credentials and preferences, and
  `macOS/SidebarPreviewsController` decides what a window's row previews.
- A job or a sign-in whose profile changes or is deleted is cancelled. A
  result that arrives late is dropped.

## Decisions that moved with their members

Kept from the files briefs 25–38 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Live Folder views and native code

From `LiveFolders/GitHubPullRequests.swift`, now `Features/LiveFolders/macOS/GitHubPullRequests.swift`.

- **`GitHubPullRequest`**: Arc's `PullRequest` live item, with the fields its folder reads.
- **`GitHubPullRequest.Source`**: The searches Arc's `FetchType` names.
- **`GitHubPullRequest.updatedAt`**: GitHub's `updatedAt`, which Arc takes as the date a PR was closed or merged.
- **`GitHubPullRequest.lastModified`**: Arc's `LiveItem.lastModified`: when a refresh first saw the PR, or saw it change.
- **`GitHubPullRequest.isAwaitingMyReview`**: Arc's parsers leave `isAwaitingMyReview` false; a PR its review-request search returns is the only source left for it, so this reads that search.
- **`GitHubPullRequest.isResolved`**: As Arc's `isResolved`: such a PR is never added, only kept while it already has a row.
- **`GitHubPullRequest.mayAppear`**: As Arc's `mayAppearInSidebar`: two minutes from GitHub's date for a closed or merged PR, fifteen from the last change Ody saw for one that is neither yours nor waiting for your review.
- **`GitHubPullRequest.matches`**: Ody's own: Arc's filter predicate wasn't traced, so a PR of yours follows Created by Me and any other the review filters.
- **`GitHubPullRequest.subtitle`**: As Arc's PR row: the author, then Merged, Closed, or Approved for a PR no longer waiting for your review.
- **`GitHubPullRequests.fetch`**: As Arc's refresh: one page of each search over the last 14 days, closed and merged PRs included. A folder with no rows yet asks only for yours and your review requests.
- **`GitHubPullRequests.day`**, at `if response.url.host == github.host,`: Older dashboards serve these searches at /pulls. Reissue the query if a redirect dropped it.
- **`GitHubPullRequests.login`**, at `return try content.results.compactMap { result in`: As Arc's dashboard parser, which skips a row without a date.
- **`GitHubPullRequests.parse`**, at `guard !hasDashboardLayout, path == "/pulls" else { throw GitHubFolderError.unavailab …`: The Inbox also renders a blankslate. Only a legacy results page can use it as an empty search.
- **`GitHubPullRequests.line`**: As Arc's legacy list parser: the row's state icon, and its one relative time.
- **`GitHubPullRequests.parse`**, at `if items.isEmpty {`: An unfamiliar page must not empty a folder that was fetched successfully.
- **`GitHubPullRequests.list`**, at `or contains(concat(' ',normalize-space(@class),' '),' js-active-navigation-container …`: *[@id='js-issues-toolbar' or contains(concat(' ',normalize-space(@class),' '),' js-navigation-container ')

### Sidebar preview views and native code

From `SidebarUI/OutlookPreview.swift`, now `Features/SidebarPreviews/macOS/OutlookPreview.swift`.

- **`OutlookMailbox.credentialKey`**: Keep the existing default mailbox connections when grouping pins by account type.

From `SidebarUI/PreviewCredentials.swift`, now `Features/SidebarPreviews/macOS/PreviewCredentials.swift`.

- **`PreviewCredentials.template`**: mkstemp creates the file with mode 0600 before any token bytes are written.

### Live Folder rows

From `LiveFolders/GitHubLiveFolder.swift`, which is gone. Its members are in `Features/LiveFolders/macOS/StoreLiveFolders.swift`, where the entries named on `SidebarState` went, `Features/LiveFolders/LiveFolderRows.swift`, `Features/LiveFolders/GitHubLiveFolder.swift`, `Features/LiveFolders/macOS/LiveFolderRefreshes.swift`.

- **`SidebarState.cachedPullRequests`**, at `return tree.tabs(under: folderID).compactMap { tab in`: Older snapshots hold the last results only in the managed tabs.
- **`SidebarState.pullRequest`**: The PR behind a Live Folder's row.
- **`SidebarState.applyPullRequests`**: `current` are the windows' current tabs, which keep their rows as Arc's do.
- **`SidebarState.requests`**: As Arc's upsert: a PR keeps the date it was first seen until its data changes.
- **`SidebarState.fetched`**: Arc keeps every PR it has seen; a row the refresh left out keeps its PR here for its subtitle.
- **`SidebarState.reconcilePullRequests`**: As Arc's Live Folder diff: the PRs that may still show, new ones first in the order GitHub gave them, then the rows already there in their order. A row that is a window's current tab stays even when its PR doesn't.
- **`SidebarState.reconcilePullRequests`**, at `for (url, id) in existing where !urls.contains(url) && !current.contains(id) { tree. …`: Arc deletes the row and leaves its page as it is. Ody's own: the page goes with the row, as a tab without a row has no page here.

Return to the [feature inventory](../README.md).
