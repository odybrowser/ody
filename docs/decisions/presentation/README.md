# Presentation and native UI

This design record explains the original responsibilities and constraints.
See [native presentation and page hosts](../../features/presentation/README.md) for the implementation.

The window decides what to show. The content controller manages the page.
The native host attaches an available page view. Rebuilding a SwiftUI view
or replacing a split layout must leave the page and its event stream intact.

## What a window remembers

- One selected Space, a remembered tab per Space and a preferred content ID
  per tab. Resolve the focused pane from that content in the current layout.
- Local overlays, sidebar reveal, drag state and transient split sizes.
- A presentation for a tab while needed. Its snapshot identifies the tab,
  the ordered panes and their destinations, the focused pane and layout.
  Each pane has a stable pane ID for its lifetime.

The tab stores committed orientation, order and proportions. A resize changes
a local preview until commit. Cancel returns to the latest committed values.
After a pane disappears, keep the preferred destination if it survives.
Otherwise choose an adjacent survivor and repair that window's focus.

`Trip` is a shared pin with two contents. Both windows select it. After one
successful handoff and one refusal their snapshots might look like this.

| Window | Map (C1) | Timetable (C2) | Focused destination |
| --- | --- | --- | --- |
| A | Placeholder, held by B | Live page P2 | C2 |
| B | Live page P1 | Placeholder, held by A | C1 |

A pane can also be unloaded, waiting for creation, loading, failed or showing
a crashed page. Show the appropriate action for its state. A placeholder can
request a [handoff](../lifecycle/README.md#handoff). Drawing it cannot take
ownership. Keep snapshots isolated to their browsing context.

## Page hosts and focus

Give the renderer the previous and current presentation, transition reason,
generation and focus intent. Native code chooses the animation, materials
and geometry. It can retry attachment when the view becomes ready. Check the
current holder, page, pane and generation on completion. A late detach for
the previous host cannot clear a newer attachment.

1. Resolve the command target from the active surface. A presented Peek can
   take precedence over the focused pane. Keep its source available on return.
2. Authorize one native host for each page. When entering fullscreen or
   moving a page, relinquish the previous attachment and recheck readiness.
3. Reconcile engine visibility and activation independently. Multiple split
   panes can be visible at once.
4. Apply a focus request only if the window and responder are still eligible.
   A page becoming ready must never steal typing from the command bar.
   Cancel pending requests on replacement, dismissal or window closure.

## Sidebar and other native surfaces

The outline contains ordered identities, hierarchy and expansion relevant
to a window. Row projections supply titles, icons, playback, selection and
availability. A title update should leave list order, scroll position and
drag state intact. Revalidate a drop when committing it, since another
window can have removed the target.

The [Space pager](../../features/sidebar-motion/README.md) previews motion
locally and commits a Space on completion. Page Favorites by Space even when
the profile stays the same. Extension controls follow the profile. Keep the
existing interaction details of [Peek](../../features/peek/README.md),
[Little Ody](../../features/little-ody/README.md) and
[Split View](../../features/split-view/README.md) in their feature guides.

Use SwiftUI for declarative surfaces and AppKit where native control over
hosting, gestures, keyboard routing or window transitions is needed. Both
consume the same feature state. Follow the [folder rules](../feature-folders/README.md)
when moving either kind of renderer.
