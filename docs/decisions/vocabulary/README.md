# Product vocabulary

These terms describe Ody's intended browsing model. The
[tab composition decision](../tab-composition/README.mdx#split-representation) explains how it
differs from [Split View today](../../features/split-view/README.md).

## Tabs and content

| Term | Meaning |
| --- | --- |
| **Tab** | The item a user organizes and selects. A tab holds one or more independently identifiable pieces of content in order. |
| **Content** | One destination within a tab. Web content has its own address, page title and optional link to a navigation session. Its identity survives navigation, a change of pane and the release of its page. |
| **Page** | An engine object that loads web content and maintains its navigation history. A page has its own identity and belongs to the same browser context throughout its lifetime. |
| **Live content** | The runtime resources for one destination, including its page and any page-bound dialogs or permission requests. Saved content can exist without live content. |
| **Split View** | A layout that shows multiple destinations from one tab in separate panes, side by side or stacked. |
| **Peek** | A temporary preview anchored to a source, such as a tab or an Archive entry. Opening a Peek leaves the source in place. |

For example, a tab called *Trip* can hold a map and a timetable. The user
selects *Trip* and focuses the map pane. Following a link in the timetable
updates that destination alone. If Ody releases the map's page, the map
keeps its place in *Trip*. A new page can later show the same content.

## Organization and isolation

| Term | Meaning |
| --- | --- |
| **Application** | The running instance of Ody that coordinates profiles, windows and shared browsing state. |
| **Profile** | A user-facing separation of browsing data and preferences. Several Spaces can use one profile. |
| **Browser context** | The engine's isolation environment for a profile in regular or incognito mode. The same profile can have distinct regular and incognito contexts. |
| **Tab store** | The application's authoritative collection of Spaces, containers, tabs and content for one browser context. Multiple windows can use the same store. |
| **Space** | A named collection of browsing items [owned by one tab store](../tab-composition/README.mdx#space-ownership-and-membership) for its lifetime. Its store determines its profile and browsing mode. |
| **Container** | A root list of items, such as Favorites, pinned tabs or ordinary tabs. Its scope determines which Spaces and windows share it. |
| **Favorite** | A tab in [one Space's Favorites list](../tab-composition/README.mdx#space-ownership-and-membership). Windows showing that Space share the same Favorites in the same order. |
| **Pinned tab** | A tab in a Space's pinned section. Windows showing the Space share this section separately from Favorites. |
| **Ordinary tab** | An unpinned tab in the [list for one Space in one window](../tab-composition/README.mdx#space-ownership-and-membership). Its entire split, if any, belongs to the same list. |
| **Shared tab** | A tab whose container makes it available to multiple windows. Each window can select it independently. |
| **Item** | A tab or folder with one parent in the organizational hierarchy. The parent is a container or another folder. |
| **Folder** | An item that groups other items in order. Each tab in a folder remains independently selectable. |
| **Workspace** | Reserved. Use *Space* for the named collection and *presentation* for the layout a window shows. |

## Windows and presentation

| Term | Meaning |
| --- | --- |
| **Window** | A live top-level browsing surface with its own choice of Space, selected tab and focused pane. |
| **Browser** | The engine-side host for pages in one window and one browser context. A window can use several browsers as it visits different contexts. |
| **Presentation** | The way a particular window displays a tab's contents. Two windows can present the same shared tab differently. |
| **Pane** | A slot in a presentation that shows one destination. Rearranging panes preserves content identity. |
| **Placeholder** | A pane's temporary representation of content whose live page is unavailable there, for example a snapshot while another window holds the page. |
| **Selection** | The tab a window has chosen in a Space. A selected tab can be visible even while its page is elsewhere. |
| **Pane focus** | The pane a window targets for content commands. Keyboard focus can temporarily be in the address field or another control. |

## Ownership and handoff

Qualify *owner* by the relationship in question.

| Term | Question it answers |
| --- | --- |
| **Space ownership** | Which browser context's tab store holds the Space and its containers? |
| **Membership** | Which container or folder contains the tab? |
| **Logical owner** | Which tab contains this content? |
| **Holder** | Which window and browser context currently manage the [live content](../ui-architecture/README.mdx#content-and-page-lifetime) and receive its requests? |
| **Engine parent** | Which browser currently hosts the page? |

A **[handoff](../ui-architecture/README.mdx#handoff-and-close)** moves live content
between windows in the same browser context. It changes the holder and
engine parent while preserving the identities of the tab, content and page.
Moving to a different browser context requires a new page.

For example, when one window hands a shared tab's page to another, the
first can keep the tab selected and show a placeholder. The tab stays in
its original container or folder.

A **tab move within a browser context** changes membership while preserving
tab and content identities. Moving an ordinary tab to another window
changes its list. Any live content that follows the tab also changes holders.

A **[cross-profile tab move](../tab-composition/README.mdx#transfer-rules)**
recreates the tab and its ordered contents with new identities in the
destination profile. The new content has no link to the source profile's
live pages or navigation sessions.

## Saving and recovery

| Term | Meaning |
| --- | --- |
| **Window record** | A saved description of a window, such as its identity, kind, Space and selection. The record can outlive the window. |
| **Tab session ID** | The engine's identifier for a page's navigation session. It lets Ody match a restored page to the right web content. Two web destinations in a split can have different session IDs. |
| **Browser session ID** | An engine identifier for a browser's session, where the engine supports reopening a closed window's pages together. |
| **Closed-page session ID** | A handle for reopening a recently closed page during the current application run. It expires at quit. |
| **Archive entry** | A saved product record of closed browsing content. It can remain available after the engine's closed-page session expires. |

Use *frame* for a web frame and *document* for what the frame has loaded.
A navigation can replace a document while the page, content and tab retain
their identities.
