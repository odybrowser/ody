// @ts-check

/**
 * @param {string} path
 * @param {string} label
 */
function page(path, label) {
  return /** @type {const} */ ({ type: "doc", id: path + "/README", label });
}

/** @type {import('@docusaurus/plugin-content-docs').SidebarsConfig} */
const sidebars = {
  docs: [
    page("learn", "Get started"),
    {
      type: "category",
      label: "Architecture",
      items: [
        page("architecture", "System overview"),
        page("architecture/startup", "Startup and shutdown"),
        page("architecture/ui", "UI architecture"),
        page("architecture/odk", "ODK"),
        page("architecture/core", "Core"),
        page("architecture/chromium", "Chromium"),
      ],
    },
    {
      type: "category",
      label: "Primitives",
      items: [
        page("primitives", "Identity and ownership"),
        page("primitives/sidebar", "Profiles, Spaces and the tree"),
        page("primitives/windows", "Windows, selection and pages"),
        page("learn/page-ownership", "Example · Page handoff"),
      ],
    },
    {
      type: "category",
      label: "Programming model",
      items: [
        page("programming/state", "Shared state and mutations"),
        page("programming/events", "Events and concurrency"),
        page("programming/persistence", "Persistence and recovery"),
      ],
    },
    {
      type: "category",
      label: "Development guides",
      items: [
        page("guides", "Choose a guide"),
        page("guides/first-change", "Make your first change"),
        page("guides/ui", "Add a SwiftUI component"),
        page("guides/ui-examples", "UI code examples"),
        page("guides/go-back", "Trace the Back command"),
        page("guides/engine", "Add an ODK capability"),
        page("guides/chromium", "Extend Core or patch Chromium"),
        page("guides/verification", "Verification and pull requests"),
      ],
    },
    {
      type: "category",
      label: "ODK reference",
      items: [
        page("reference", "Protocol index"),
        page("reference/browser", "Application, context and browser"),
        page("reference/page", "Page"),
        page("reference/services", "Services"),
        page("reference/members", "All protocol members"),
      ],
    },
    {
      type: "category",
      label: "Design decisions",
      items: [
        page("decisions/tab-composition", "Tab composition · Redesign"),
        page("decisions/ui-architecture", "UI redesign · Target architecture"),
        page("decisions/platforms", "Platform support · Proposal"),
      ],
    },
    {
      type: "category",
      label: "Feature notes",
      items: [
        page("features", "Arc and Ody feature inventory"),
        {
          type: "category",
          label: "Tabs and windows",
          items: [
            page("features/sidebar", "Sidebar state"),
            page("features/favorites", "Favorites"),
            page("features/peek", "Peek"),
            page("features/little-ody", "Little Ody"),
            page("features/split-view", "Split View"),
            page("features/tab-switcher", "Recent-tab switcher"),
          ],
        },
        {
          type: "category",
          label: "Navigation and input",
          items: [
            page("features/command-bar", "Command bar and history"),
            page("features/key-bindings", "Shortcuts over a page"),
            page("features/context-menu", "Page context menu"),
            page("features/copy-url", "Copy URL"),
            page("features/undo", "Undo and redo"),
          ],
        },
        {
          type: "category",
          label: "Profiles and storage",
          items: [
            page("features/profiles", "Profiles"),
            page("features/saved-state", "Saved state and recovery"),
            page("features/passwords", "Saved passwords"),
            page("features/autofill", "Saved cards and addresses"),
          ],
        },
        {
          type: "category",
          label: "Page services",
          items: [
            page("features/downloads", "Downloads"),
            page("features/extensions", "Extensions"),
            page("features/ad-blocker", "Ad blocker"),
            page("features/picture-in-picture", "Picture-in-picture"),
            page("features/protected-media", "Protected media and codecs"),
          ],
        },
        {
          type: "category",
          label: "Appearance",
          items: [
            page("features/sidebar-motion", "Sidebar motion"),
            page("features/space-theme", "Space theme editor"),
          ],
        },
      ],
    },
  ],
};

module.exports = sidebars;
