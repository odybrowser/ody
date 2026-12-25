import React, { useState } from "react";
import styles from "./MutationTrace.module.css";

const steps = [
  ["TabRow.commitRename", "Submit the draft", "The row passes the edited title and its own tab ID to the window model."],
  ["WindowModel.renameTab", "Route the command", "The window requests a store edit for that ID. Its current selection does not choose the target."],
  ["SidebarStore.edit", "Open a shared edit", "The store passes its SidebarState into the edit closure as an inout value."],
  ["SidebarState.renameTab", "Update the record", "The state trims the input and writes the resulting custom title into the tree. An empty name removes the override."],
  ["WindowModel.reconcile", "Reconcile each window", "Each registered window checks its local state against the edited tree. The windows keep independent selections."],
  ["SidebarStore.scheduleSave", "Schedule a save", "For an active store, this cancels the previous pending save and starts a 2.8-second delay. The edit is already in memory."],
  ["SidebarPersistence.write", "Write the snapshot", "After the delay, the store saves the latest state. Here the write succeeds, so sidebar.json now contains the new name."],
];

export default function MutationTrace() {
  const [step, setStep] = useState(0);
  return (
    <figure className={styles.trace}>
      <figcaption>Rename a tab from “Draft” to “Notes”</figcaption>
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
          <dt>On disk</dt><dd>{step < 5 ? "Draft" : step === 5 ? "Draft · save pending" : "Notes"}</dd>
        </dl>
      </div>
    </figure>
  );
}
