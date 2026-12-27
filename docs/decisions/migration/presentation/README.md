# Presentation and sidebar

> **Migration record.** These are the original briefs. See [Window presentation](../../../features/presentation/README.md) for the implementation.

Switch native surfaces to application state. Preserve Arc interactions and keep
renderer files in `macOS/`.

Use the [presentation contract](../../presentation/README.md) and existing [sidebar
motion](../../../features/sidebar-motion/README.md). Start with
`LegacyBoundary/Assembly/BrowserWindowView.swift`, `App/WindowLayoutController.swift` and
`SidebarDrag.swift`. Verify both keyboard and pointer paths.

## 19 · Presentation snapshots

**4–7 engineer-days** · After 10 · High reasoning

**Scope** — BrowserWindowView, split layout and window selection

Derive panes from embedded content. Store committed proportions on the tab and keep
focus and transient resize local.

**Verify** — Select a shared pin in two windows, resize it and check focus remains
independent.

## 20 · Native page hosts

**3–5 engineer-days** · After 11, 19 · Extra high reasoning

**Scope** — PageHostView, fullscreen and placeholder readiness

Authorize one native host at a time. Handle attachment retry, resizing and stale
detach callbacks in `macOS/`.

**Verify** — Switch tabs mid-transition and leave fullscreen during a move. Check
correct host and no blank live page.

## 21 · Focus and window chrome

**3–5 engineer-days** · After 20 · High reasoning

**Scope** — WindowLayoutController, responder routing, WindowSurface

Dispatch explicit focus intents. Preserve materials, motion and native window
sizing.

**Verify** — Open the command bar while another pane loads. Check keyboard focus,
sidebar resize and fullscreen return.

## 22 · Sidebar outline and rows

**3–5 engineer-days** · After 07, 09 · High reasoning

**Scope** — SidebarView, SidebarHeader, row state

Bind per-window outlines and individual rows to scoped queries. Remove direct
WindowModel reads from migrated rows.

**Verify** — Check title, favicon and playback changes without reordering rows or
resetting scroll.

## 23 · Favorites and Space paging

**4–7 engineer-days** · After 22 · High reasoning

**Scope** — SidebarPagingContainerView, Favorites grid and extension controls

Replace profile-wide Favorites paging with Space membership while keeping extension
controls scoped to the profile.

**Verify** — Swipe between two Spaces sharing a profile, then across profiles. Check
item order, selection, motion and private behavior.

## 24 · Drag, folders and split edits

**4–7 engineer-days** · After 08, 19, 23 · Extra high reasoning

**Scope** — SidebarDrag, folder menus and SplitViewCellView

Separate pointer geometry from placement rules. Route multi-selection, folders,
pinning and split edits through domain commands.

**Verify** — Cancel a drag, move nested folders, split a pin and undo. Check invalid
drops and stale targets.

Return to the [migration plan](../README.md).
