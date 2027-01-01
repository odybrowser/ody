# Live Folders and sidebar previews

[Follow a Live Folder refresh](../live-folder-refresh/README.mdx) to see which tabs stay open when a read returns no items or fails.

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

A GitHub Live Folder lists a profile's open pull requests. A pinned Gmail,
Outlook or Google Calendar tab shows a preview on hover. Each refresh and
each sign-in belongs to the profile it started for.

## Where it lives

- `Features/LiveFolders/` holds the pull request values, the saved folder
  record, the searches and how their results combine, the row plan, the
  fetch interval and the refresh policy.
  `macOS/GitHubPullRequests` reads the pages of each search and
  `macOS/GitHubPullRequests+Page` parses one.
  `macOS/LiveFolderRefreshes` runs one job and one schedule per folder for
  the application.
- `Features/SidebarPreviews/` holds the 60 s refresh gate, the per-profile
  registry and the sign-in flows keyed by tab. `macOS/AccountPreviews` keeps
  the application's registries, credentials and preferences, and
  `macOS/SidebarPreviewsController` decides what a window's row previews.
- A job or a sign-in whose profile changes or is deleted is cancelled. A
  result that arrives late is dropped.

## What a refresh reads

Ody's own, decided on 2026-12-30. Until then a refresh read what Arc's
reads: the first page of each search over the last 14 days, with closed and
merged pull requests in it. An open pull request of the author's left its
folder that way. It was the third of three open ones and the 27th result,
behind merged ones, so the first page of 25 no longer held it and its row
was removed.

- **Open only.** Each search is `is:pr is:open archived:false
  sort:updated-desc` and its filter, the query
  [Zen's provider](https://github.com/zen-browser/desktop/blob/9db948aac6b7e7603a5917913749954d9f650f26/src/zen/live-folders/providers/GithubLiveFolder.sys.mjs#L264-L319)
  sends. A merged or closed pull request can no longer take an open one's
  place. Arc builds the same query without `archived:false` for its own
  open-only reads.
- **No age limit.** None of the four searches has `updated:>=` any more, so
  an open pull request shows however long ago it changed. `archived:false`
  leaves out the ones in archived repositories, which nobody can merge or
  close.
- **Every page, up to ten.** A search is read with `page=N` until the
  dashboard's `totalPages`, or until a legacy page has no Next link. It
  stops at ten pages, 250 pull requests, the limit of Arc's paged reader,
  and at a page that brings nothing new. A search that stopped early is
  incomplete: a row its results lack stays as it was last read. That holds
  for a row saved before a relaunch too. Nothing was read about it, so
  `GitHubPullRequest.wasRead` is false, and neither the filters nor the
  fifteen minutes of a resolved row apply to it until a refresh reads it or
  a complete search lacks it.
- **A row whose pull request left.** It is looked up in the first page of
  the same searches with `is:closed` in place of `is:open`: one of yours in
  Created by Me, another's in the review searches. Found there, it takes
  GitHub's state and date, and its row reads Merged or Closed for two
  minutes as before. Not found, the row is removed and no state is recorded:
  a missing result is not taken as a closed pull request. A row already
  known as merged or closed is kept without a lookup, and no lookup runs
  while every row is still in the results. A window's current row whose
  pull request is in neither result is looked up at each refresh.
- **A failed page fails the refresh.** A page that does not load, answers
  with an error, lands on the sign-in or SSO page or cannot be parsed ends
  the refresh with that error, for an open search and for the lookup alike.
  The rows stay as they are. A cancelled refresh asks for no further page
  and applies nothing.
- **Requests.** A folder with rows and at most 25 pull requests in each
  search costs four requests, as before, one more for each further page,
  and one to three more on a refresh where a row left. Once a search is
  answered at `/pulls` instead of its own view, the rest of the refresh
  asks `/pulls` directly.
- **Legacy rows.** The tidy pass that reads a page drops `svg` and
  `relative-time` elements, so a legacy row's state icon and date were
  never read: every row was open and undated. The two tags are renamed
  before parsing. Without that a legacy row could not read Merged, Closed
  or draft.

## Fetch interval and drafts

Two items of Zen's Live Folder menu, added on 2026-12-30 by the author's
choice. Both are saved per folder in `ManagedFolderChoices`, as
`fetchMinutes` and `includesDrafts`. A folder saved before them has
neither and behaves as 30 minutes with drafts included.

- **Fetch Interval** is a submenu between the Last fetch line and Refresh:
  15 or 30 minutes, 1, 2, 4 or 8 hours, 30 minutes when nothing is saved.
  `LiveFolderRefreshes` keeps one schedule per folder. It fetches once the
  interval has passed since the folder's last fetch, whichever kind that
  was, so a manual Refresh or a Space change moves the next one. A folder
  not fetched since launch counts from launch. The schedule calls the same
  `refresh` as a Space change, so it starts nothing while a job runs.
  Choosing another interval restarts the schedule from the last fetch: an
  interval shorter than the fetch's age fetches at once. The schedule ends
  with the folder or its profile. The wait is a plain task sleep with the
  system's own leeway: in verification a 15 or 30 minute wait ran up to a
  minute over, never under.
- **A schedule fetches only while a window shows the folder's Space.**
  Ody's own. A Space no window shows is refreshed when a window turns to
  it, and a timer should not load a profile that no window has opened.
- **The refreshes Arc has stay.** A window becoming key and a Space coming
  into view still refresh, ten seconds apart at most. Arc has no timer.
- **Include Draft Pull Requests** follows Team Review Requests and is on by
  default. Off, a draft from any search gets no row. It is still fetched,
  so its repository stays in Repositories, nothing is added to the hidden
  links, and it shows when it is marked ready or the item is turned on
  again. The choice applies to the last results at once and then
  refreshes.

## Verification limits

- No real GitHub page was read for this change. The searches, `page=N` on
  a view's address and the closed lookup ran against fixtures in both page
  formats. The author's own GitHub session was not used.
- The legacy page was only a fixture shaped after the selectors Arc reads.
- The menu and the rows' subtitles were not looked at in a running app. The
  menu was built and its items chosen as objects against the real stores,
  and the rows were read from the copy's database.

## Decisions that moved with their members

Kept from the files briefs 25–38 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Live Folder views and native code

From `LiveFolders/GitHubPullRequests.swift`, now `Features/LiveFolders/macOS/GitHubPullRequests.swift`,
`Features/LiveFolders/macOS/GitHubPullRequests+Page.swift` for one page's parsing, and
`Features/LiveFolders/GitHubPullRequestSearch.swift` for the searches.

- **`GitHubPullRequest`**: Arc's `PullRequest` live item, with the fields its folder reads.
- **`GitHubPullRequest.Source`**: The searches Arc's `FetchType` names.
- **`GitHubPullRequest.updatedAt`**: GitHub's `updatedAt`, which Arc takes as the date a PR was closed or merged.
- **`GitHubPullRequest.lastModified`**: Arc's `LiveItem.lastModified`: when a refresh first saw the PR, or saw it change.
- **`GitHubPullRequest.isAwaitingMyReview`**: Arc's parsers leave `isAwaitingMyReview` false; a PR its review-request search returns is the only source left for it, so this reads that search.
- **`GitHubPullRequest.isResolved`**: As Arc's `isResolved`: such a PR is never added, only kept while it already has a row.
- **`GitHubPullRequest.mayAppear`**: As Arc's `mayAppearInSidebar`: two minutes from GitHub's date for a closed or merged PR, fifteen from the last change Ody saw for one that is neither yours nor waiting for your review. Ody's own: a row no refresh has read does not age.
- **`GitHubPullRequest.matches`**: Ody's own: Arc's filter predicate wasn't traced, so a PR of yours follows Created by Me and any other the review filters. A row no refresh has read matches until one does.
- **`GitHubPullRequest.subtitle`**: As Arc's PR row: the author, then Merged, Closed, or Approved for a PR no longer waiting for your review.
- **`GitHubPullRequests.fetch`**: Ody's own since 2026-12-30, see [what a refresh reads](#what-a-refresh-reads). Arc's refresh reads one page of each search over the last 14 days, closed and merged PRs included.
- **`GitHubPullRequestSearch.all`**: Arc's four searches and their filters. A folder with no rows yet asks only for yours and your review requests, as Arc's.
- **`GitHubPullRequests.Reader.page`**, at `if !legacy, response.url.host == github.host,`: Older dashboards serve these searches at /pulls. Reissue the query if a redirect dropped it.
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
