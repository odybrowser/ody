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
        page("decisions/application", "Application and window ownership"),
        page("architecture/startup", "Startup and shutdown"),
        page("architecture/ui", "UI architecture"),
        page("decisions/feature-folders", "Feature folders and targets"),
        page("architecture/checks", "Architecture check"),
        page("architecture/odk", "ODK"),
        page("architecture/core", "Core"),
        page("architecture/chromium", "Chromium"),
      ],
    },
    {
      type: "category",
      label: "Primitives",
      items: [
        page("decisions/vocabulary", "Product vocabulary"),
        page("primitives", "Identity and ownership"),
        page("primitives/sidebar", "Profiles, Spaces and the tree"),
        page("decisions/tab-composition", "Tabs, content and panes"),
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
      label: "Feature notes",
      items: [
        page("features", "Arc and Ody feature inventory"),
        {
          type: "category",
          label: "Tabs and windows",
          items: [
            page("features/sidebar", "Sidebar state"),
            page("features/window-runtime", "Window and page runtime"),
            page("features/page-lifecycle", "Page lifecycle and background optimizer"),
            page("features/presentation", "Window presentation and page hosts"),
            page("features/sidebar-outline", "Sidebar outline, rows and drops"),
            page("features/app-shell", "App shell decisions"),
            page("features/engine-stub", "Engine stub decisions"),
            page("features/tab-model", "Tab model"),
            page("features/favorites", "Favorites"),
            page("features/peek", "Peek"),
            page("features/little-ody", "Little Ody"),
            page("features/split-view", "Split View"),
            page("features/tab-switcher", "Recent-tab switcher"),
            page("features/feature-owners", "Feature owners"),
            page("features/store-shell", "Store-backed application and windows"),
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
            page("features/navigation", "Navigation, find and site controls"),
            page("features/dialogs", "Dialogs and permission prompts"),
            page("features/preferences", "Settings window"),
          ],
        },
        {
          type: "category",
          label: "Profiles and storage",
          items: [
            page("features/profiles", "Profiles"),
            page("features/import", "Import"),
            page("features/saved-state", "Saved state and recovery"),
            page("features/storage", "Durable storage"),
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
            page("features/developer", "Developer tools"),
            page("features/sidebar-previews", "Live Folders and sidebar previews"),
            page("features/live-folder-refresh", "How a Live Folder updates"),
            page("features/capture", "Captures"),
            page("features/updates", "Software updates"),
            page("features/usage-data", "Usage data"),
          ],
        },
        {
          type: "category",
          label: "Appearance",
          items: [
            page("features/sidebar-motion", "Sidebar motion"),
            page("features/space-theme", "Space theme editor"),
            page("features/native-controls", "Native controls, tooltips and toasts"),
          ],
        },
      ],
    },
    {
      type: "category",
      label: "Design decisions and history",
      items: [
        page("decisions/domain", "Tab domain"),
        page("decisions/domain-modules", "Domain and feature targets"),
        page("decisions/engine-parity", "Engine parity and hardening"),
        page("decisions/ui-architecture", "Controller contracts"),
        page("decisions/controllers", "Controller design"),
        page("decisions/presentation", "Presentation design"),
        page("decisions/lifecycle", "Lifecycle design"),
        page("decisions/persistence", "Storage design"),
        page("features/window-model", "Former window model"),
        {
          type: "category",
          label: "Migration records",
          link: { type: "doc", id: "decisions/migration/README" },
          items: [
            page("decisions/migration/pilot", "Pilot and foundations"),
            page("decisions/migration/model", "Product model"),
            page("decisions/migration/runtime", "Window and page runtime"),
            page("decisions/migration/storage", "Storage and migration"),
            page("decisions/migration/presentation", "Presentation and sidebar"),
            page("decisions/migration/features", "Feature migrations"),
            page("decisions/migration/activation", "Switch and retire"),
            page("decisions/migration/cleanup", "Migration cleanup checklist"),
            page("decisions/migration/importer-removal", "Removing the legacy importer"),
            page("decisions/migration/optimizer", "Engine optimizer"),
          ],
        },
      ],
    },
    {
      type: "category",
      label: "Proposals",
      items: [page("decisions/platforms", "Windows support")],
    },
  ],
};

module.exports = sidebars;
