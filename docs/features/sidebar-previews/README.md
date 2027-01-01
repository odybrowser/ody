# Live Folders and sidebar previews

[Follow a Live Folder refresh](../live-folder-refresh/README.mdx) to see which tabs stay open when a read returns no items or fails.

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

A Live Folder lists what one source returns for its Space's profile: open
GitHub pull requests, open GitHub issues or the entries of an RSS or Atom
feed. A pinned Gmail, Outlook or Google Calendar tab shows a preview on
hover. Each refresh and each sign-in belongs to the profile it started for.

## Where it lives

- `Features/LiveFolders/` holds what the sources share: `LiveFolderSource`,
  the folder's view `LiveFolder`, `LiveFolderItem` and `LiveFolderListing`
  for what a read returned, `LiveFolderError` and its warning, the row
  plan, the fetch interval and the refresh policy. Beside them are the pull
  request values and searches, `GitHubIssueSearch`, and `Feed` with
  `FeedSettings` for a feed's entries, limits and address rules.
- `macOS/LiveFolderRefreshes` runs one job and one schedule per folder for
  the application and hands a read to the folder's source:
  `macOS/GitHubPullRequests` with `macOS/GitHubPullRequests+Page`,
  `macOS/GitHubIssues` or `macOS/FeedReader`. `macOS/GitHubPage` holds the
  checks both GitHub sources make of a page. `macOS/StoreLiveFolders`
  applies a read to the folder's rows and keeps its choices.
- `Features/SidebarPreviews/` holds the 60 s refresh gate, the per-profile
  registry and the sign-in flows keyed by tab. `macOS/AccountPreviews` keeps
  the application's registries, credentials and preferences, and
  `macOS/SidebarPreviewsController` decides what a window's row previews.
- A job or a sign-in whose profile changes or is deleted is cancelled. A
  result that arrives late is dropped.

## Sources and folders

Ody's own, decided on 2027-01-01 after a look at
[Zen's Live Folders](https://github.com/zen-browser/desktop/tree/9db948aac6b7e7603a5917913749954d9f650f26/src/zen/live-folders).
Arc has one GitHub folder per Space and no other source.

- **A GitHub source is on or off in a Space.** The Space menu's Live
  Folders submenu lists GitHub Pull Requests, GitHub Issues and RSS Feed….
  As Arc's GitHub item, each GitHub choice is a toggle of its own: it has a
  checkmark while the Space's pinned section holds a folder of that source,
  renamed or inside another folder, and choosing it then asks with the
  Live Folder's delete dialog. Cancel keeps the folder and Delete Folder
  removes it. Without such a folder the choice adds one. Arc's checkmark
  is confirmed by a static read of Arc 1.174.3. Whether Arc asks before it
  removes the folder from this menu was not traced, so asking is Ody's
  own, decided on 2027-01-01.
- **A feed is added each time.** RSS Feed… has no checkmark and always
  asks for an address, so a Space can follow several feeds.
- **Folders doubled earlier stay.** A Space that already holds two folders
  of one GitHub source keeps both with their choices. The checked item
  asks about the first in sidebar order and stays checked while another is
  left.
- **A folder's menu.** Every source has the Last fetch line, Fetch
  Interval and Refresh. Created by Me, the two review filters and Include
  Draft Pull Requests belong to pull requests only. Issues have Assigned
  to Me and Created by Me. Both GitHub sources have Repositories. A feed
  has Edit Feed URL…, Item Limit and Time Range.
- **A row's menu.** A pull request row has Copy PR # and an issue row Copy
  Issue #, both copying the number. A feed row has neither.
- **What is saved.** The source is the folder's `management`, and its
  choices are in `ManagedFolderChoices` as before, with `feedAddress`,
  `feedTitle`, `itemLimit` and `maxAgeHours` added for feeds. The storage
  schema is unchanged, so a pull request folder saved by an earlier
  version keeps its rows, filters, hidden links and hidden repositories.
  An earlier version that meets an Issues or feed folder sets that
  profile's Spaces aside as unreadable until Ody is updated again.
- **An item is its link.** A row is a tab whose `liveLink` is the item's
  address, unique within its folder. A GitHub item's link is built from
  its repository and number. A feed entry's is its own link, not its GUID
  or Atom id, which would need a new column.
- **Dismissals belong to one folder.** Closing a row adds its link to that
  folder's `hiddenLinks`, and only a close by the user does. A row that a
  refresh removes because its item left the results is not hidden and
  comes back with the item. The same item in another folder is untouched.
  A GitHub folder keeps its hidden links for as long as it lives. A feed
  folder forgets one once a read no longer lists its entry, so a busy feed
  does not grow the list without end.
- **A failed read is not an empty one.** A read that fails, lands on a
  sign-in page or cannot be parsed sets the folder's error and leaves its
  rows alone. Only a read that succeeded with nothing in it empties the
  folder. The warning under the folder shows at once for a sign-in, an SSO
  wall or an address that is not a feed, and after 30 seconds of failures
  for a source that does not answer.

## GitHub issues

- **One search.** `is:issue is:open archived:false sort:updated-desc` with
  `assignee:@me`, `author:@me` or both joined by `OR`, read at
  `/issues/assigned` in the Space's profile, the query Zen sends. Assigned
  to Me is on and Created by Me off in a new folder.
- **Pages.** Up to ten, as for pull requests. A page is read from the
  dashboard's embedded results, or from its list links when those are
  missing. A search that stopped early, or a page with a row that could
  not be read, keeps the rows it did not see.
- **Signed out.** GitHub answers this address with a 404 when nobody is
  signed in, so a 404 here reads as signed out.
- **Empty.** Only embedded results with no rows count as no issues. A page
  with neither results nor links is a failed read.
- A row's subtitle is the issue's author. Issues have no Merged or Closed
  line: an issue that is no longer open leaves with the next complete read.

## Feeds

- **Formats.** RSS 2.0, RSS 1.0 and Atom. An entry needs a link with an
  `http` or `https` address and no user name in it. A relative link is
  resolved against the `xml:base` it inherits, or the feed's address when
  none is set. An RSS `guid` stands in for a missing link when it is a
  permalink. Entries with the same link count once.
- **One address per folder.** The prompt takes an `http` or `https`
  address, a bare host or a `feed:` address. Edit Feed URL… changes it,
  clears the folder's dismissals and reads the new feed.
- **Read through the engine, in the folder's profile,** with
  `BrowserContext.loadDocument`, so a feed behind a sign-in reads with that
  profile's cookies. That loader reads `https` only, so an `http` address
  is read at its `https` form. Plain `http` feeds need a change in Core.
- **Title.** A new folder is named after the feed's host and takes the
  feed's title at the first read. A name the user gave is kept.
- **Item Limit** is 5, 10, 25 or 50 and 10 by default: the newest entries
  in the feed's order. **Time Range** is All Time by default, or 1, 6, 12
  or 24 hours or 3 days. An entry with no date shows under All Time only.
- **Rows.** A new entry's row goes after the entry before it in the feed,
  and at the top when it is the newest. A row's icon is the one the
  profile already has for the entry's page or the feed's site. Otherwise
  the row gets its icon when it is opened. The lookup ends after the row
  is drawn, so `SavedFavicons` publishes a content's first saved icon.
- **Untrusted text.** A feed is parsed off the main thread with external
  entities off. A feed over 4 MiB, in an unknown encoding or with an
  entity declaration is refused, which rules out entity expansion. Titles
  lose their tags and are cut at 300 characters. A feed's links are only
  ever opened as tabs.
- The folder's icon is a symbol, since a folder icon is drawn as a tinted
  mask and cannot show a site's icon.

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
- The Space menu's Live Folders submenu, its checkmarks, a folder's menu
  for Issues and feeds, the feed address prompt and the delete dialog were
  not seen or used in a running app. The toggle's checkmark state, the
  add, the refusal to add a second folder and the removal ran as commands
  against the real stores on the stub engine with no window, so the dialog
  itself, its Cancel and its Delete Folder button were never pressed.
- No signed-in GitHub issues dashboard was read. The issues parser ran on a
  real repository issues page and on fixtures, and the shape of the
  dashboard's own embedded results is taken from that page.
- Closing a row was replayed as the two edits a close commits, not by
  closing a tab in a window.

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
- **`GitHubPullRequests.parse`**, at `return try content.results.compactMap { result in`: As Arc's dashboard parser, which skips a row without a date.
- **`GitHubPullRequests.parse`**, at `guard !hasDashboardLayout, path == "/pulls" else { throw LiveFolderError.unavailab …`: The Inbox also renders a blankslate. Only a legacy results page can use it as an empty search.
- **`GitHubPullRequests.line`**: As Arc's legacy list parser: the row's state icon, and its one relative time.
- **`GitHubPullRequests.parse`**, at `if items.isEmpty {`: An unfamiliar page must not empty a folder that was fetched successfully.
- **`GitHubPullRequests.list`**, at `or contains(concat(' ',normalize-space(@class),' '),' js-active-navigation-container …`: *[@id='js-issues-toolbar' or contains(concat(' ',normalize-space(@class),' '),' js-navigation-container ')

From the move to shared sources:

- **`GitHubLiveFolder`** is `LiveFolder` in `Features/LiveFolders/LiveFolder.swift`, with the folder's source, and **`GitHubFolderError`** is `LiveFolderError`. The legacy importer keeps the shape it reads as `LegacyGitHubFolder` in `Features/LegacyImport/macOS/`.
- **`GitHubPullRequests.document`**, **`login`**, **`ssoURL`** and the embedded JSON scan are in `Features/LiveFolders/macOS/GitHubPage.swift`, shared with `GitHubIssues`.
- **The rule for which pull requests show** moved from `LiveFolderRows.plan` to `LiveFolderListing.visible`, unchanged.
- **`StoreLiveFolders.request(for:)`** is `subtitle(for:)`, and **`OutlineCommand.toggleGitHubFolder`** is `toggleLiveFolder`.
- **`FolderEditing.managed(in:)`**, **`hasManaged(in:)`** and **`toggleManaged(in:)`** are `FolderEditing.live(_:in:)`, which finds a source's folder in a Space, and `toggleLive`. `FolderEditing.createLive` creates a folder.

### Sidebar preview views and native code

From `SidebarUI/OutlookPreview.swift`, now `Features/SidebarPreviews/macOS/OutlookPreview.swift`.

- **`OutlookMailbox.credentialKey`**: Keep the existing default mailbox connections when grouping pins by account type.

From `SidebarUI/PreviewCredentials.swift`, now `Features/SidebarPreviews/macOS/PreviewCredentials.swift`.

- **`PreviewCredentials.template`**: mkstemp creates the file with mode 0600 before any token bytes are written.

### Live Folder rows

From `LiveFolders/GitHubLiveFolder.swift`, which is gone. Its members are in `Features/LiveFolders/macOS/StoreLiveFolders.swift`, where the entries named on `SidebarState` went, `Features/LiveFolders/LiveFolderRows.swift`, `Features/LiveFolders/LiveFolder.swift`, `Features/LiveFolders/macOS/LiveFolderRefreshes.swift`.

- **`SidebarState.cachedPullRequests`**, at `return tree.tabs(under: folderID).compactMap { tab in`: Older snapshots hold the last results only in the managed tabs.
- **`SidebarState.pullRequest`**: The PR behind a Live Folder's row.
- **`SidebarState.applyPullRequests`**: `current` are the windows' current tabs, which keep their rows as Arc's do.
- **`SidebarState.requests`**: As Arc's upsert: a PR keeps the date it was first seen until its data changes.
- **`SidebarState.fetched`**: Arc keeps every PR it has seen; a row the refresh left out keeps its PR here for its subtitle.
- **`SidebarState.reconcilePullRequests`**: As Arc's Live Folder diff: the PRs that may still show, new ones first in the order GitHub gave them, then the rows already there in their order. A row that is a window's current tab stays even when its PR doesn't.
- **`SidebarState.reconcilePullRequests`**, at `for (url, id) in existing where !urls.contains(url) && !current.contains(id) { tree. …`: Arc deletes the row and leaves its page as it is. Ody's own: the page goes with the row, as a tab without a row has no page here.

Return to the [feature inventory](../README.md).
