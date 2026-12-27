import React, { useState } from "react";
import styles from "./MutationTrace.module.css";

const steps = [
  ["TabRow", "Submit the draft", "The row sends a rename command with the edited title and its own content ID."],
  ["WindowSidebarCommands", "Route the command", "perform(_:) passes the row’s content ID to TabEditing. Selection can stay on another tab."],
  ["TabEditing.rename", "Find the tab and its store", "The window resolves the tab that holds the content and commits the rename in its context store."],
  ["TabStore.commit", "Replace the record", "The store trims the input on a copy of its records, checks the invariants and replaces the records. An empty name removes the override."],
  ["StorageCoordinator.committed", "Queue the write", "The change joins the write queue of the profile's database. A rename only replaces a tab's values, so it waits up to half a second for more of the same."],
  ["WindowScope.reconcile", "Reconcile each window", "Each open window checks its local state against the new records. The windows keep independent selections."],
  ["ContextDatabase.write", "Write the change", "The queue writes the change in one transaction. Here the write succeeds, so the database now contains the new name."],
];

export default function MutationTrace() {
  const [step, setStep] = useState(0);
  return (
    <figure className={styles.trace}>
      <figcaption>Rename a pinned tab from “Draft” to “Notes”</figcaption>
      <ol>
        {steps.map(([method], index) => (
          <li key={method}>
            <button type="button" aria-pressed={step === index} onClick={() => setStep(index)}>
              <span>{index + 1}</span>
              <code>{method}</code>
            </button>
          </li>
        ))}
      </ol>
      <div aria-live="polite" className={styles.detail}>
        <strong>{steps[step][1]}</strong>
        <p>{steps[step][2]}</p>
        <dl>
          <dt>In memory</dt><dd>{step < 3 ? "Draft" : "Notes"}</dd>
          <dt>On disk</dt><dd>{step < 4 ? "Draft" : step < 6 ? "Draft · save pending" : "Notes"}</dd>
        </dl>
      </div>
    </figure>
  );
}
