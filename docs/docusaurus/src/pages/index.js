import React from "react";
import Link from "@docusaurus/Link";
import Layout from "@theme/Layout";
import MapWindow from "../components/MapWindow";
import styles from "./index.module.css";

const chapters = [
  ["/learn/", "Run Ody locally", "Start with the stub and see where the native app meets Chromium."],
  ["/learn/page-ownership/", "Two windows, one live page", "Move a pinned map between windows and follow its next dialog."],
  ["/guides/go-back/", "Trace the Back command", "Find out when Back navigates a page and when it closes a tab."],
];

const topics = [
  ["/reference/", "ODK reference", "Look up Swift protocols, events and return values."],
  ["/architecture/", "Architecture", "Explore the four layers and their source files."],
  ["/decisions/tab-composition/", "Design decisions", "Compare Split View today with the proposed tab model."],
  ["/features/", "Features", "Find implementation notes and verification limits."],
];

export default function Home() {
  return (
    <Layout title="Contributor handbook" description="Learn how Ody’s native Mac interface works with Chromium, from a sidebar selection to a live page.">
      <main className={styles.home}>
        <header className={styles.hero}>
          <div>
            <div className={styles.kicker}>Contributor handbook</div>
            <h1>Inside Ody</h1>
            <p>Follow a tab from the Mac sidebar into Chromium. Learn where its state lives, how a page moves and which layer to change.</p>
            <Link className={styles.start} to="/learn/">Start reading <span aria-hidden="true">→</span></Link>
          </div>
          <div className={styles.art} aria-hidden="true">
            <MapWindow showCaption={false} name="A" state="snapshot" />
            <MapWindow showCaption={false} name="B" state="live" />
          </div>
        </header>
        <div className={styles.columns}>
          <section>
            <h2>Learn by following a tab</h2>
            {chapters.map(([to, title, description], i) => (
              <Link key={to} to={to} className={styles.chapter}>
                <span aria-hidden="true">0{i + 1}</span>
                <div><h3>{title}</h3>{description}</div>
              </Link>
            ))}
          </section>
          <section>
            <h2>Find an answer</h2>
            {topics.map(([to, title, description]) => (
              <Link key={to} to={to} className={styles.topic}>
                <h3>{title} <span aria-hidden="true">→</span></h3>{description}
              </Link>
            ))}
          </section>
        </div>
      </main>
    </Layout>
  );
}
