import React, { useState } from "react";
import Heading from "@theme/Heading";
import protocols from "@generated/ody-odk-members/default/protocols.json";
import styles from "./MemberIndex.module.css";

const words = text => text.toLowerCase().split(/\W+/).filter(word => word && word !== "_");

export default function MemberIndex() {
  const [query, setQuery] = useState("");
  const terms = words(query);
  const matches = protocols.map(protocol => ({
    ...protocol,
    members: protocol.members.filter(({ signature }) => {
      const entry = (protocol.name + " " + signature).toLowerCase();
      return terms.every(term => entry.includes(term));
    }),
  })).filter(protocol => protocol.members.length);

  return (
    <>
      <label className={styles.filter}>
        Filter declarations
        <input type="search" placeholder="Try Page.move(toWindow:) or URL"
          value={query} onChange={event => setQuery(event.target.value)} />
      </label>
      <nav className={styles.links} aria-label="Matching protocols" aria-live="polite">
        {matches.length === 0 && "No matching declarations. Try a shorter name."}
        {matches.map(({ name }) => <a key={name} href={"#" + name}>{name}</a>)}
      </nav>
      {matches.map(({ name, file, members }) => (
        <React.Fragment key={name}>
          <Heading as="h2" id={name}>{name}</Heading>
          <ul className={styles.members}>
            {members.map(member => (
              <li key={member.line} id={name + "." + member.name}>
                <a href={`https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/${file}#L${member.line}`}>
                  <code>{member.signature}</code>
                </a>
              </li>
            ))}
          </ul>
        </React.Fragment>
      ))}
    </>
  );
}
