<p align="center">
  <a href="https://odybrowser.com/">
    <img src=".github/ody-share.png" width="100%" alt="Ody — Sail the web. An open-source browser inspired by Arc. Work, Studio and Weekend Spaces beside a sailboat at sunset.">
  </a>
</p>

<p align="center">
  <strong><a href="https://github.com/odybrowser/ody/releases/latest">Download for Mac</a></strong> ·
  <a href="https://odybrowser.com/features/">Features</a> ·
  <a href="https://github.com/odybrowser/ody/issues">Issues</a>
  <br>
  Apple silicon · macOS 14 or later
</p>

## Help shape Ody

Ody is an open-source browser inspired by Arc and built on Chromium.
Give work and weekends their own Spaces, then tell us what you’d change.

- **[Report a bug](https://github.com/odybrowser/ody/issues/new)** — Tell us what happened and how to reproduce it.
- **[Read the contributor handbook](https://odybrowser.github.io/ody/)** — Explore the architecture, learn the core types and make your first change.
- **[Improve the docs](CONTRIBUTING.md#edit-the-documentation)** — Pick a [feature](docs/features/README.md) you use and fill in a missing step.
- **[Work on the UI](#run-the-ui-locally)** — Try a sidebar change without building Chromium.

## From work to the weekend

- **[Spaces](docs/features/space-theme/README.md)** — Keep your pull requests in Work and ferry times in Weekend. Give each Space its own color.
- **[Peek](docs/features/peek/README.md)** — Shift-click a link to check the ferry schedule without leaving your trip notes.
- **[Split View](docs/features/split-view/README.md)** — Drag a map tab to the edge of the page to see it alongside your notes.

## Run the UI locally

You’ll need an Apple silicon Mac and [Xcode 27 or later](https://developer.apple.com/xcode/).
Open Xcode once to finish setup, then run these commands in Terminal.

```sh
git clone https://github.com/odybrowser/ody.git
cd ody
scripts/run.sh --stub
```

The stub opens Ody with placeholder pages. Try changing a sidebar label in
[`ui/`](ui/), quit the app and run `scripts/run.sh --stub` again.

For real web pages, follow the [full build guide](CONTRIBUTING.md#build-and-run).
The first Chromium build downloads roughly 100 GB and can take several hours.

## Explore the code

- [`ui/`](ui/) — Shared browser logic and the macOS interface built with SwiftUI and AppKit.
- [`odk/`](odk/) — Swift protocols, with the stub engine and the Chromium adapter as separate libraries.
- [`core/`](core/) — Ody’s integration with Chromium.
- [`chromium/`](chromium/) — The pinned Chromium version, build flags and patches.
- [`scripts/`](scripts/) — Tools to build, run and package Ody.

Read the [architecture guide](docs/architecture/README.md) to see how the layers
fit together, or browse the [documentation site](https://odybrowser.github.io/ody/).
