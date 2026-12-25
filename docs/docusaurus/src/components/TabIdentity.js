import React, { useState } from "react";
import styles from "./TabIdentity.module.css";

const panes = [
  { name: "Map", content: "C1" },
  { name: "Timetable", content: "C2" },
];

export default function TabIdentity() {
  const [focused, setFocused] = useState(0);
  const [commandBar, setCommandBar] = useState(false);
  const [pages, setPages] = useState([1, 2]);
  const background = 1 - focused;
  const other = panes[background];
  const loaded = pages[background] !== null;
  const [next, setNext] = useState(3);
  const [note, setNote] = useState("Select a pane to change the target of Back. Both destinations belong to Trip.");

  function focus(index) {
    const restoring = pages[index] === null;
    if (restoring) {
      setPages(pages.map((id, i) => i === index ? next : id));
      setNext(next + 1);
    }
    setFocused(index);
    setCommandBar(false);
    setNote(restoring
      ? "A new page P" + next + " serves the same content " + panes[index].content + ". Late events from its old page must be ignored."
      : "Back now targets " + panes[index].name + ". Trip stays selected and both content IDs stay in order.");
  }

  function unload() {
    setPages(pages.map((id, i) => i === background ? null : id));
    setNote(other.name + " keeps its saved address and content ID. Select its pane to give it a new page.");
  }

  function toggleCommandBar() {
    setCommandBar(!commandBar);
    setNote(commandBar
      ? "The window can request focus for the pane again after checking its current attachment."
      : "The command bar takes keyboard input. The selected tab and focused destination stay the same.");
  }

  return (
    <figure className={styles.example}>
      <figcaption>Redesign · One selected tab</figcaption>
      <div className={styles.tab}>
        <strong>Trip · T1</strong>
        <div className={styles.panes}>
          {panes.map(({ name, content }, i) => (
            <button key={content} type="button" aria-pressed={i === focused} onClick={() => focus(i)}>
              <strong>{name}</strong>
              <span>Content {content}</span>
              <span>{pages[i] === null ? "Load page" : "Page P" + pages[i]}</span>
            </button>
          ))}
        </div>
      </div>
      <div className={styles.actions}>
        <button type="button" onClick={toggleCommandBar}>{commandBar ? "Close" : "Open"} command bar</button>
        <button type="button" disabled={!loaded} onClick={unload}>Unload {other.name}</button>
      </div>
      <div aria-live="polite">
        <dl>
          <dt>Selected tab</dt><dd>Trip · T1</dd>
          <dt>Focused content</dt><dd>{panes[focused].name} · {panes[focused].content}</dd>
          <dt>Keyboard input</dt><dd>{commandBar ? "Command bar" : "Page P" + pages[focused]}</dd>
        </dl>
        <p>{note}</p>
      </div>
    </figure>
  );
}
