import React, { useState } from "react";
import styles from "./LiveFolderFlow.module.css";

const sources = [
  {
    name: "Pull requests", origin: "GitHub",
    icon: <><circle cx="6" cy="5" r="2.5" /><circle cx="6" cy="19" r="2.5" /><circle cx="18" cy="19" r="2.5" /><path d="M6 8v8 M18 16V9q0-4-4-4h-2m3-3-3 3 3 3" /></>,
    reader: "GitHub PR reader", query: "Authored PRs and review requests",
    result: "Pull request records", fields: "URL, title, draft and review state",
    previous: "PR #42 · New menu", active: "PR #41 · Tab fix", added: "PR #43 · Import",
  },
  {
    name: "Issues", origin: "GitHub",
    icon: <><circle cx="12" cy="12" r="9" /><circle cx="12" cy="12" r="2" fill="currentColor" /></>,
    reader: "GitHubIssues", query: "Assigned to me or created by me",
    result: "Issue items", fields: "URL, title, author and repository",
    previous: "Issue #8 · Crash", active: "Issue #7 · Search", added: "Issue #9 · Icons",
  },
  {
    name: "RSS / Atom", origin: "Feed URL",
    icon: <><path d="M4 4a16 16 0 0 1 16 16M4 10a10 10 0 0 1 10 10" /><circle cx="5.5" cy="18.5" r="1.5" fill="currentColor" /></>,
    reader: "FeedReader", query: "Read XML and apply age and item limits",
    result: "Feed items", fields: "URL and title in feed order",
    previous: "Ody 1.2.0", active: "Ody 1.1.0", added: "Ody 1.3.0",
  },
  {
    name: "Custom API", origin: "Proposed", proposed: true,
    icon: <path d="M9 3Q6 3 6 6v3q0 3-3 3 3 0 3 3v3q0 3 3 3M15 3q3 0 3 3v3q0 3 3 3-3 0-3 3v3q0 3-3 3" />,
    reader: "Proposed JSON reader", query: "GET /tickets → results[]",
    result: "Mapped items", fields: "web_url → URL · summary → title",
    previous: "T-81 · Pricing", active: "T-80 · Login", added: "T-82 · Checkout",
  },
];

const outcomes = {
  "New item": "One new link arrives. The first old link drops out of the results. The active tab stays open.",
  Empty: "A confirmed empty list removes the inactive row. The current tab stays open.",
  Failed: "A failed read records an error. Both existing tabs stay in the folder.",
};

function Branches({ source, reverse }) {
  const center = (sources.indexOf(source) + 0.5) * 100;
  return (
    <svg className={styles.branches} viewBox="0 0 400 30" preserveAspectRatio="none" aria-hidden="true">
      <g transform={reverse ? "translate(0 30) scale(1 -1)" : undefined}>
        <path d="M200 0V15H50V30 M150 15V30 M200 15H250V30" />
        <path d="M250 15H350V30" strokeDasharray="4 4" />
        <path className={styles.selected} d={`M200 0V15H${center}V30`} strokeDasharray={source.proposed ? "5 4" : undefined} />
      </g>
    </svg>
  );
}

function Example({ source }) {
  const [outcome, setOutcome] = useState("New item");
  return (
    <div className={styles.example}>
      <div className={styles.bar}>
        <strong>{source.proposed ? "Proposed API example" : "Example refresh"}</strong>
        <div role="group" aria-label="Example response">
          {Object.keys(outcomes).map(name => (
            <button key={name} type="button" aria-pressed={name === outcome} onClick={() => setOutcome(name)}>
              {name}
            </button>
          ))}
        </div>
      </div>
      <div aria-live="polite" aria-atomic="true">
        <div className={styles.diff}>
          <div><small>Before</small><span>{source.previous}</span><span>{source.active} · active</span></div>
          <span aria-hidden="true">→</span>
          <div>
            <small>After</small>
            {outcome === "New item" && <strong>+ {source.added}</strong>}
            {outcome === "Failed" && <span>{source.previous}</span>}
            <span>{source.active} · active</span>
          </div>
        </div>
        <small>{outcomes[outcome]}</small>
      </div>
    </div>
  );
}

export default function LiveFolderFlow() {
  const [source, select] = useState(sources[2]);
  return (
    <figure className={styles.flow} data-proposed={source.proposed} aria-label="Live Folder refresh">
      <figcaption>
        <svg width="21" height="21" viewBox="0 0 24 24" aria-hidden="true">
          <path d="M2 7V5a1 1 0 0 1 1-1h6l3 3h9a1 1 0 0 1 1 1v11a1 1 0 0 1-1 1H3a1 1 0 0 1-1-1Z M2 10h20" />
        </svg>
        <strong>Space → Live Folder</strong><small>Manual or scheduled refresh · Space’s profile</small>
      </figcaption>
      <Branches source={source} />
      <div className={styles.sources} role="group" aria-label="Source to trace">
        {sources.map(option => (
          <button key={option.name} type="button" aria-pressed={option === source}
            data-proposed={option.proposed} onClick={() => select(option)}>
            <svg width="22" height="22" viewBox="0 0 24 24" aria-hidden="true">{option.icon}</svg>
            <strong>{option.name}</strong><small>{option.origin}</small>
          </button>
        ))}
      </div>
      <Branches source={source} reverse />
      <div className={styles.read} aria-live="polite" aria-atomic="true">
        <div><strong>{source.reader}</strong><small>{source.query}</small></div>
        <span aria-hidden="true">→</span>
        <div><strong>{source.result}</strong><small>{source.fields}</small></div>
      </div>
      <svg className={styles.down} width="14" height="24" viewBox="0 0 14 24" aria-hidden="true">
        <path d="M7 2v19m-4-5 4 5 4-5" />
      </svg>
      <div className={styles.steps}>
        <div><strong>Apply filters</strong><small>Skip hidden links</small></div>
        <span aria-hidden="true">→</span>
        <div><strong>Match by URL</strong><small>Protect active tabs</small></div>
        <span aria-hidden="true">→</span>
        <div><strong>Update sidebar</strong><small>Add, rename, remove</small></div>
      </div>
      <Example source={source} />
    </figure>
  );
}
