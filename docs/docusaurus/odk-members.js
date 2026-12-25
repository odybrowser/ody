const fs = require("node:fs");
const path = require("node:path");

const directory = path.resolve(__dirname, "../../odk/Sources/ODK");

// Read the formatted protocol requirements directly so the Linux docs build needs no macOS SDK.
function protocolsIn(file) {
  const lines = fs.readFileSync(path.join(directory, file), "utf8").split("\n");
  const protocols = [];
  let current;
  for (const [index, line] of lines.entries()) {
    const protocol = line.match(/^public protocol (\w+).*\{$/);
    if (protocol) {
      current = { name: protocol[1], file, members: [] };
      protocols.push(current);
    } else if (line === "}") {
      current = undefined;
    } else if (current && line.trim() && !line.trimStart().startsWith("//")) {
      const declaration = line.trim();
      if (declaration === "@discardableResult") continue;
      const signature = lines[index - 1]?.trim() === "@discardableResult"
        ? "@discardableResult " + declaration
        : declaration;
      const match = signature.match(/^(?:@discardableResult )?(?:var|func) (\w+)/);
      if (!match) throw new Error(`Check ODK member formatting at ${file}:${index + 1}`);
      current.members.push({ name: match[1], signature, line: index + 1 });
    }
  }
  return protocols;
}

module.exports = function odkMembers() {
  return {
    name: "ody-odk-members",
    getPathsToWatch: () => [path.join(directory, "*.swift")],
    loadContent() {
      return fs.readdirSync(directory)
        .filter(file => file.endsWith(".swift"))
        .flatMap(protocolsIn)
        .sort((a, b) => a.name.localeCompare(b.name));
    },
    async contentLoaded({ content, actions }) {
      await actions.createData("protocols.json", content);
    },
  };
};
