import React, { useId, useState } from "react";
import MapWindow from "./MapWindow";
import styles from "./PageHandoff.module.css";

const outcomes = [
  { label: "Before", a: "live", b: "waiting", text: "A holds page P. A receives the next dialog." },
  { label: "Move succeeds", a: "snapshot", b: "live", text: "B receives the next dialog. A can still show a picture of the map." },
  { label: "Move fails", a: "live", b: "refused", text: "In this example P is still alive in A. A receives the next dialog, even though B selected the pin." },
];

export default function PageHandoff() {
  const group = useId();
  const [current, setCurrent] = useState(outcomes[0]);
  return (
    <figure className={styles.figure}>
      <fieldset className={styles.controls} aria-label="Page handoff outcome">
        {outcomes.map(outcome => (
          <label key={outcome.label}>
            <input type="radio" name={group} checked={current === outcome}
              onChange={() => setCurrent(outcome)} />
            <span>{outcome.label}</span>
          </label>
        ))}
      </fieldset>
      <div className={styles.windows}>
        <MapWindow name="A" state={current.a} />
        <MapWindow name="B" state={current.b} />
      </div>
      <figcaption aria-live="polite">{current.text}</figcaption>
    </figure>
  );
}
