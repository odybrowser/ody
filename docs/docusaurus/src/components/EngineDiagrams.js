import React, { useState } from "react";
import styles from "./EngineDiagrams.module.css";

const revision = "36c49aafb945f9b9cf6add4b524675eda47a73d6";
const source = path =>
  "https://github.com/odybrowser/ody/blob/" +
  (path.startsWith("main:") ? "main/" + path.slice(5) : revision + "/" + path);

export function EngineFlow({ label, routes }) {
  const [index, setIndex] = useState(0);
  const { steps, result } = routes[index];
  return (
    <figure className={styles.diagram}>
      <figcaption>{label}</figcaption>
      <div role="group" aria-label={label} className={styles.options}>
        {routes.map(({ name }, i) => (
          <button key={name} type="button" aria-pressed={i === index} onClick={() => setIndex(i)}>
            {name}
          </button>
        ))}
      </div>
      <ol className={styles.flow}>
        {steps.map(([owner, method, path], i) => (
          <li key={i}>
            <a href={path.startsWith("#") ? path : source(path)}>
              <span><b>{i + 1}</b>{owner}</span>
              <code>{method}</code>
            </a>
          </li>
        ))}
      </ol>
      <p aria-live="polite"><strong>{routes[index].name}.</strong> {result}</p>
    </figure>
  );
}

function Icon({ folder }) {
  return (
    <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor"
      strokeWidth="1.6" strokeLinejoin="round" strokeLinecap="round" aria-hidden="true">
      {folder ? <path d="M3 6a2 2 0 0 1 2-2h5l2 3h7a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM3 10h18" /> :
        <path d="M6 3h8l5 5v13H6zM14 3v6h5M10 13h5m-5 4h3" />}
    </svg>
  );
}

export function FolderMap({ root, files, groups, current }) {
  const fileLink = (dir, [file, note]) => (
    <a key={file} href={source((current ? "main:" : "") + dir + "/" + file)}>
      <Icon /><code>{file}</code><span>{note}</span>
    </a>
  );
  return (
    <figure className={styles.tree}>
      <figcaption><Icon folder />{root}/</figcaption>
      {files.map(file => fileLink(root, file))}
      {groups.map(([dir, description, entries], index) => (
        <details key={dir} open={index === 0}>
          <summary><Icon folder /><code>{dir}/</code><span>{description}</span></summary>
          <div>{entries.map(file => fileLink(root + "/" + dir, file))}</div>
        </details>
      ))}
    </figure>
  );
}

export function ControllerMap() {
  return (
    <figure className={styles.diagram}>
      <figcaption>Redesign · Who retains what?</figcaption>
      <div className={styles.owners}>
        <strong>ApplicationController</strong>
        <section>
          <strong>ProfileController</strong>
          <ul>
            <li>BrowserContextController
              <ul><li>TabStore</li></ul>
            </li>
          </ul>
          <p>Regular stores outlive windows. Private stores end with their last window.</p>
        </section>
        <section>
          <strong>WindowCoordinator</strong>
          <ul>
            <li>WindowController
              <ul>
                <li>WindowViewModel</li>
                <li>SidebarContainerController</li>
                <li>CommandBarController</li>
                <li>TabPresentationHostController</li>
                <li>WindowContextController
                  <ul>
                    <li>Browser integration</li>
                    <li>ContentController</li>
                    <li>TabPresentationController</li>
                  </ul>
                </li>
              </ul>
            </li>
          </ul>
          <p>One window can have several contexts in use.</p>
        </section>
      </div>
    </figure>
  );
}

export function ContextMap() {
  const [second, setSecond] = useState(false);
  return (
    <figure className={styles.diagram}>
      <figcaption>Two profiles in normal browsing mode</figcaption>
      <div className={styles.options}>
        <button type="button" aria-pressed={second} onClick={() => setSecond(!second)}>
          {second ? "Remove window B" : "Add window B"}
        </button>
      </div>
      <div className={styles.contexts}>
        <strong>BrowserApplication</strong>
        <div><strong>Work</strong>BrowserContext</div>
        <div><strong>Personal</strong>BrowserContext</div>
        <section>
          <strong>Window A</strong>
          <div><strong>Browser A1</strong>Page · Map</div>
          <div><strong>Browser A2</strong>Page · Timetable</div>
        </section>
        {second && (
          <section>
            <strong>Window B</strong>
            <div><strong>Browser B1</strong>No page yet</div>
            <div><strong>Browser B2</strong>No page yet</div>
          </section>
        )}
      </div>
      <p aria-live="polite">
        {second
          ? "Two contexts, four browsers. B uses the same profiles as A and gets its own browser for each. Both pages stay in A."
          : "Two contexts, two browsers. A can keep pages from both profiles alive while showing just one Space."}
      </p>
    </figure>
  );
}

export function PlatformSplit() {
  return (
    <figure className={styles.diagram}>
      <figcaption>Proposed · Shared and native layers</figcaption>
      <div className={styles.split}>
        <div><strong>macOS</strong>SwiftUI and AppKit</div>
        <div><strong>Windows</strong>Native controls</div>
        <div><strong>Shared application</strong>Domain records, controllers and view models</div>
        <div><strong>Engine capabilities</strong>Profile services, page commands and events</div>
        <div><strong>Mac adapter</strong>ODKLive and Objective-C++</div>
        <div><strong>Windows adapter</strong>Native bridge to be chosen</div>
        <div><strong>Core and Chromium</strong>Browser services and page rendering</div>
      </div>
    </figure>
  );
}
