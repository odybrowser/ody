export const SCHEMA = 1;
export const MAX_BODY_BYTES = 8192;
export const MAX_EVENTS = 20;
export const OLDEST_DAY = 14;

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DAY = /^\d{4}-\d{2}-\d{2}$/;
const VERSION = /^\d{1,4}\.\d{1,4}\.\d{1,4}$/;
const BUILD = /^\d{1,10}$/;

const FEATURES = [
  "peek", "split_view", "spaces", "profiles", "favorites", "pinned_tabs", "folders", "command_bar", "little_ody",
  "import", "ad_blocker", "memory_saver",
];

const EVENTS = {
  "installation.enrolled": {
    required: { kind: ["new", "existing", "unknown"] },
    optional: { previous_build: BUILD },
  },
  "browser.updated": { required: { previous_build: BUILD } },
  "browser.active": { required: { spaces: ["1", "2", "3-5", "6+"] } },
  "space.created": { required: { source: ["editor", "moved_items", "folder"] } },
  "space.multiple_used": {},
  "feature.used": { required: { feature: FEATURES } },
};

const isRecord = (value) => typeof value === "object" && value !== null && !Array.isArray(value);
const hasOnly = (record, keys) => Object.keys(record).every((key) => keys.includes(key));
const matches = (value, rule) =>
  typeof value === "string" && (Array.isArray(rule) ? rule.includes(value) : rule.test(value));

function isDay(value, now) {
  if (typeof value !== "string" || !DAY.test(value)) return false;
  const time = Date.parse(`${value}T00:00:00Z`);
  if (Number.isNaN(time) || new Date(time).toISOString().slice(0, 10) !== value) return false;
  const today = Date.parse(`${new Date(now).toISOString().slice(0, 10)}T00:00:00Z`);
  const days = (time - today) / 86_400_000;
  return days <= 1 && days >= -OLDEST_DAY;
}

function propertiesOf(event) {
  const properties = event.properties;
  if (typeof event.name !== "string" || !Object.hasOwn(EVENTS, event.name) || !isRecord(properties)) return null;
  const rules = EVENTS[event.name];
  const required = rules.required ?? {};
  const optional = rules.optional ?? {};
  if (!hasOnly(properties, [...Object.keys(required), ...Object.keys(optional)])) return null;
  for (const [key, rule] of Object.entries(required)) {
    if (!Object.hasOwn(properties, key) || !matches(properties[key], rule)) return null;
  }
  for (const [key, rule] of Object.entries(optional)) {
    if (Object.hasOwn(properties, key) && !matches(properties[key], rule)) return null;
  }
  return { ...properties };
}

function eventOf(event, now) {
  if (!isRecord(event) || !hasOnly(event, ["id", "name", "day", "app_version", "app_build", "properties"])) {
    return null;
  }
  const properties = propertiesOf(event);
  if (!properties || typeof event.id !== "string" || !UUID.test(event.id) || !isDay(event.day, now)) return null;
  if (!matches(event.app_version, VERSION) || !matches(event.app_build, BUILD)) return null;
  return {
    id: event.id.toLowerCase(),
    name: event.name,
    day: event.day,
    appVersion: event.app_version,
    appBuild: event.app_build,
    properties,
  };
}

export function parse(body, now) {
  if (!isRecord(body) || !hasOnly(body, ["schema", "installation", "events"]) || body.schema !== SCHEMA) return null;
  if (typeof body.installation !== "string" || !UUID.test(body.installation)) return null;
  if (!Array.isArray(body.events) || body.events.length === 0 || body.events.length > MAX_EVENTS) return null;
  const events = body.events.map((event) => eventOf(event, now));
  if (events.includes(null) || new Set(events.map((event) => event.id)).size !== events.length) return null;
  return { installation: body.installation.toLowerCase(), events };
}
