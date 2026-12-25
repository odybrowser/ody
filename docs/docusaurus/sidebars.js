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
    {
      type: "category",
      label: "Learn Ody",
      collapsed: false,
      items: [
        page("learn", "Start here"),
        page("learn/page-ownership", "Two windows, one live page"),
      ],
    },
    {
      type: "category",
      label: "Guides",
      items: [page("guides/go-back", "Trace the Back command")],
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
      label: "Architecture",
      link: { type: "doc", id: "architecture/README" },
      items: [
        page("architecture/ui", "UI"),
        page("architecture/odk", "ODK"),
        page("architecture/core", "Core"),
        page("architecture/chromium", "Chromium"),
      ],
    },
    {
      type: "category",
      label: "Design decisions",
      items: [page("decisions/tab-composition", "Tab composition · Proposal")],
    },
    {
      type: "category",
      label: "Features",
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
