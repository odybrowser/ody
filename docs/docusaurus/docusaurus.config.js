// @ts-check
const { themes: prismThemes } = require("prism-react-renderer");

const sections = ["learn", "architecture", "primitives", "programming", "guides", "reference", "decisions", "features"];
const repoUrl = "https://github.com/odybrowser/ody";

/** @type {import('@docusaurus/types').Config} */
const config = {
  title: "Ody",
  tagline: "Contributor handbook for a native macOS browser built on Chromium",
  favicon: "img/ody.png",
  url: "https://odybrowser.github.io",
  baseUrl: "/ody/",
  organizationName: "odybrowser",
  projectName: "ody",
  trailingSlash: true,

  onBrokenLinks: "throw",
  markdown: {
    // Plain .md files are parsed as CommonMark, not MDX, so they stay GitHub-compatible.
    format: "detect",
    hooks: { onBrokenMarkdownLinks: "throw" },
  },

  i18n: { defaultLocale: "en", locales: ["en"] },

  plugins: [require.resolve("./odk-members")],

  themes: [
    [
      require.resolve("@easyops-cn/docusaurus-search-local"),
      {
        // The multilingual tokenizer splits Swift calls like Page.move(toWindow:) on punctuation in both the index and the query.
        language: ["en", "zh"],
        hashed: "filename",
        docsDir: sections.map(section => "../" + section),
        docsRouteBasePath: "/",
        indexBlog: false,
      },
    ],
  ],

  presets: [
    [
      "classic",
      /** @type {import('@docusaurus/preset-classic').Options} */
      ({
        docs: {
          // Docs are read in place, so they still render on GitHub as before.
          path: "..",
          include: sections.map(section => section + "/**/README.{md,mdx}"),
          exclude: ["**/.local/**"],
          routeBasePath: "/",
          sidebarPath: require.resolve("./sidebars.js"),
          editUrl: ({ docPath }) => `${repoUrl}/edit/main/docs/${docPath}`,
          showLastUpdateTime: true,
        },
        blog: false,
        theme: { customCss: require.resolve("./src/css/handbook.css") },
      }),
    ],
  ],

  themeConfig:
    /** @type {import('@docusaurus/preset-classic').ThemeConfig} */
    ({
      colorMode: { respectPrefersColorScheme: true },
      navbar: {
        title: "Ody",
        logo: { alt: "", src: "img/ody.png" },
        items: [
          { to: "/learn/", label: "Get started", position: "left", activeBaseRegex: "^/ody/learn/$" },
          { to: "/architecture/", label: "Architecture", position: "left", activeBaseRegex: "^/ody/(architecture/|decisions/(application|feature-folders)/)" },
          { to: "/primitives/", label: "Primitives", position: "left", activeBaseRegex: "^/ody/(primitives/|learn/page-ownership/|decisions/(vocabulary|tab-composition)/)" },
          { to: "/programming/state/", label: "Programming", position: "left", activeBasePath: "/programming/" },
          { to: "/guides/", label: "Guides", position: "left" },
          { to: "/reference/", label: "ODK reference", position: "left" },
          { href: repoUrl, label: "GitHub", position: "right" },
        ],
      },
      footer: {
        style: "dark",
        copyright: "Ody contributor handbook",
      },
      prism: {
        additionalLanguages: ["swift"],
        theme: prismThemes.github,
        darkTheme: prismThemes.dracula,
      },
    }),
};

module.exports = config;
