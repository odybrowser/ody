import React, { useState } from "react";
import Link from "@docusaurus/Link";
import Layout from "@theme/Layout";
import styles from "./index.module.css";

const chapters = [
  ["/architecture/", "Architecture", "Find the stores, window owners and engine adapters in the Swift packages."],
  ["/primitives/", "Primitives and ownership", "Learn which objects are shared, which belong to a window and which can disappear."],
  ["/programming/state/", "Programming model", "Follow a state change through observation, reconciliation and persistence."],
  ["/guides/first-change/", "Make your first change", "Add a command, build it locally and check it in two windows."],
];

const tasks = [
  ["/guides/ui/", "Add a SwiftUI component"],
  ["/guides/engine/", "Extend an ODK protocol"],
  ["/guides/chromium/", "Change Core or patch Chromium"],
  ["/guides/verification/", "Verify a change and open a PR"],
];

function BuildDiagram() {
  const [stub, setStub] = useState(false);
  return (
    <figure className={styles.diagram}>
      <fieldset aria-label="Choose a build">
        {["OdyLive", "OdyStub"].map((product, i) => (
          <label key={product}>
            <input type="radio" name="product" checked={stub === (i === 1)}
              onChange={() => setStub(i === 1)} />
            <span>{product}</span>
          </label>
        ))}
      </fieldset>
      <ol aria-label="Command path">
        <li><Link to="/architecture/ui/"><strong>Ody</strong>Native Mac UI</Link></li>
        <li><Link to="/architecture/odk/"><strong>ODK</strong>Swift protocols</Link></li>
        {stub ? (
          <li><Link to="/architecture/odk/#one-interface-two-builds"><strong>ODKStub</strong>Placeholder pages</Link></li>
        ) : (
          <>
            <li><Link to="/architecture/core/"><strong>ODKLive → Core</strong>Native bridge</Link></li>
            <li><Link to="/architecture/chromium/"><strong>Chromium</strong>Browser engine</Link></li>
          </>
        )}
      </ol>
      <figcaption aria-live="polite">
        {stub ? "The same stores and window controls run with placeholder pages." : "The live adapter calls Core inside Chromium Framework."}
      </figcaption>
    </figure>
  );
}

export default function Home() {
  return (
    <Layout title="Contributor handbook" description="Build Ody locally, understand its architecture and make your first change.">
      <main className={styles.home}>
        <header className={styles.hero}>
          <div>
            <div className={styles.kicker}>Contributor handbook</div>
            <h1>Build Ody</h1>
            <p>Ody stores tabs by browser context. Each window chooses what to show. Follow a command from the native Mac interface through ODK to Chromium.</p>
            <Link className={styles.start} to="/learn/">Get started <span aria-hidden="true">→</span></Link>
          </div>
          <BuildDiagram />
        </header>
        <div className={styles.columns}>
          <section>
            <h2>Understand the codebase</h2>
            {chapters.map(([to, title, description], i) => (
              <Link key={to} to={to} className={styles.chapter}>
                <span aria-hidden="true">0{i + 1}</span>
                <div><h3>{title}</h3>{description}</div>
              </Link>
            ))}
          </section>
          <section>
            <h2>Development guides</h2>
            {tasks.map(([to, title]) => (
              <Link key={to} to={to} className={styles.topic}>{title}<span aria-hidden="true">→</span></Link>
            ))}
            <h2>Look up a contract</h2>
            <p>Browse the <Link to="/reference/">ODK reference</Link> or filter <Link to="/reference/members/">Swift protocol members</Link> by name or type.</p>
            <p>Look up the <Link to="/decisions/vocabulary/">product vocabulary</Link>, trace <Link to="/learn/page-ownership/">a page handoff</Link> or check <Link to="/features/">feature behavior</Link>.</p>
          </section>
        </div>
      </main>
    </Layout>
  );
}
