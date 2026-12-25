import React from "react";
import styles from "./MapWindow.module.css";

function StreetMap() {
  return (
    <svg viewBox="0 0 320 160" aria-hidden="true">
      <rect width="320" height="160" fill="#f5eddc" />
      <path fill="#badbb5" d="M0 0h99L52 53 0 60zm320 27-49 7-35 49 80 54zM66 160l-17-44 51-20 28 64z" />
      <g fill="none" stroke="white" strokeWidth="4">
        <path d="m-10 64 342-53M-4 94l334-60M0 130l334-75M18 166l272-75M22 2l64 162M71-17l73 180M112-10l70 185M-4 26l123-23M177-8l84 176M301-5l-79 172M230-11l95 120" />
        <path d="M-9 150 104 99l37-42 117-14L293 0" strokeWidth="9" />
        <path d="M-9 150 104 99l37-42 117-14L293 0" stroke="#eac476" strokeWidth="5" />
        <path d="M150 175c5-37 70-57 55-100S163 45 169-14" stroke="#8dcce8" strokeWidth="18" />
        <path d="m168 54 57-7M143 141l101-29" strokeWidth="7" />
        <path d="M16 87l65-11 9 27 21-8 31-38 22-3" stroke="#496adb" strokeWidth="5" strokeLinejoin="round" />
      </g>
      <circle cx="16" cy="87" r="6" fill="#496adb" stroke="white" strokeWidth="3" />
      <ellipse cx="162" cy="55" rx="10" ry="3" fill="#432947" opacity=".25" />
      <path d="M162 55q-17-17-17-28a17 17 0 1 1 34 0q0 11-17 28" fill="#df4b39" />
      <circle cx="162" cy="27" r="6" fill="white" />
    </svg>
  );
}

export default function MapWindow({ name, state, showCaption = true }) {
  const label = {
    live: "Holds page P",
    snapshot: "Last frame of P",
    waiting: "No live map",
    refused: "No live map",
  }[state];
  return (
    <div className={styles.window}>
      <div className={styles.bar}>Window {name}</div>
      {state === "live" || state === "snapshot" ? (
        <div className={state === "snapshot" ? styles.snapshot : undefined}><StreetMap /></div>
      ) : (
        <div className={styles.empty}>{state === "waiting" ? "Before selection" : "Move refused"}</div>
      )}
      {showCaption && <div className={styles.caption}>{label}</div>}
    </div>
  );
}
