# Ody metrics Worker

The Cloudflare Worker that receives Ody's
[usage data](../docs/features/usage-data/README.md) at
`metrics.odybrowser.com` and passes it to PostHog. It stores nothing.

**It is not deployed.** Nothing in this folder has run on Cloudflare or
sent an event to PostHog. Everything below about them comes from their
documentation, read on 2026-12-30, and from a local run against a stand-in.

## What it does

`POST /v1/events` with `Content-Type: application/json`, at most 8 KB and
20 events. The body is the one the
[usage data page](../docs/features/usage-data/README.md#what-is-sent) shows.

1. Limits requests by address, 30 a minute.
2. Checks the body against `src/schema.js`. An unknown event, property,
   value or key at any level refuses the whole request, as does a day more
   than 14 days old or more than one day ahead. An event name has to be a
   string that is one of the six names themselves, so an array, a number
   and names every object inherits, such as `constructor`, are refused
   before anything is looked up.
3. Limits requests by installation, 6 a minute.
4. Replaces the installation ID with `HMAC-SHA256(INSTALLATION_SECRET, id)`
   in hex.
5. Builds a new request to PostHog and answers by its result.

| Answer | Means | The app then |
| --- | --- | --- |
| 202 | PostHog answered `ok`, `warning` or `drop` for every event sent | Drops them from its queue |
| 400, 404, 405, 415 | The request is malformed | Drops them. A retry cannot succeed |
| 429 | A limit was reached. `Retry-After: 60` | Retries later |
| 502 | PostHog refused the request with a status it does not retry, or answered with one the Worker does not expect | Retries later |
| 503 | A setting is missing, PostHog failed, throttled or asked for a retry, or its answer does not account for every event | Retries later, honoring `Retry-After` |

Answers have no body.

## What goes to PostHog

`POST <POSTHOG_HOST>/i/v1/analytics/events`, PostHog's Capture v1.

```json
{
  "created_at": "2026-12-30T14:03:11.512Z",
  "batch": [
    {
      "event": "browser.active",
      "uuid": "5b0e7a0a-93c1-4f55-8f5c-0f3b1d0f6a52",
      "distinct_id": "3f1c…64 hex characters",
      "timestamp": "2026-12-30T12:00:00.000Z",
      "options": { "process_person_profile": false, "disable_skew_correction": true },
      "properties": {
        "spaces": "3-5",
        "app_version": "1.0.2",
        "app_build": "1234",
        "schema": 1,
        "$geoip_disable": true
      }
    }
  ]
}
```

Headers: `Authorization: Bearer <POSTHOG_TOKEN>`, `Content-Type`,
`User-Agent: ody-metrics/1`, `PostHog-Sdk-Info: ody-metrics/1`,
`PostHog-Request-Id`, `PostHog-Attempt: 1` and `PostHog-Request-Timestamp`.
Cloudflare adds `cf-worker: odybrowser.com` to every request a Worker
makes.

The request is built from nothing but the checked events. The app's
address, headers, cookies, user agent and the installation ID are not in
it. PostHog sees Cloudflare's address.

`timestamp` is noon UTC on the event's day. The app sends no time of day,
and a fixed time makes a retry identical to the first attempt.

## What Cloudflare and the Worker see

- Cloudflare terminates the connection, so it sees the app's IP address and
  the request, as for any site on the zone.
- The Worker reads `CF-Connecting-IP` as the key of the address limit and
  for nothing else. The limit's counters live in Cloudflare for the minute
  they count.
- The Worker writes no logs: `observability`, Logpush, `workers.dev` and
  preview addresses are off in `wrangler.jsonc`, and the code has no
  `console` call. Zone-level HTTP logs and security analytics are separate
  Cloudflare settings and are on the [checklist](#operator-checklist).
- The app sends `User-Agent: Ody`, `Accept-Language: en` and no cookie.

## PostHog's retry and duplicate rules

From PostHog's Capture v1 reference.

- The answer is 200 with a `results` object keyed by each event's `uuid`,
  giving `ok`, `warning`, `drop` or `retry`. The Worker answers 202 only
  when that object has an entry for every `uuid` it sent and each is `ok`,
  `warning` or `drop`. `drop` is final in PostHog's reference, and
  `warning` means stored: sending either again changes nothing.
- Everything else from a 200 is 503, and the app sends the batch again
  later: a `retry`, a missing entry, a result the Worker does not know, a
  `results` that is empty, absent or not an object, and a body that is not
  JSON. PostHog's own libraries treat a 200 without `results` as failed and
  do not send it again. The Worker is stricter on purpose, since it cannot
  tell from such an answer that anything was stored.
- A batch with one `retry` is sent again whole. The events that were stored
  the first time keep their `uuid`, so PostHog merges them.
- 404, 408, 429, 500, 502, 503 and 504 are retryable in the reference. The
  Worker answers 503 and passes a numeric `Retry-After` on.
- 400, 401, 402, 413 and 415 are final in the reference: the same request
  will be refused again. The Worker answers 502, as it does for a 204, a
  redirect or any other status. It never follows a redirect. The app
  retries a 502 too, so events wait up to their seven days for an operator
  to fix the token, the plan or the host. That is this Worker's choice and
  not PostHog's rule.
- The Worker does not retry. The app does, with the same event IDs. Each
  attempt is a new upstream request with a new `PostHog-Request-Id` and
  `PostHog-Attempt: 1`. The reference asks for the same request ID and a
  rising attempt number on a retry. The Worker keeps no state between
  requests and the app sends neither, so PostHog sees every attempt as a
  first one. Duplicate handling rests on `uuid` alone.
- PostHog merges events that share `uuid`, `event`, `distinct_id` and the
  UTC date of `timestamp`. A retry from the app shares all four. The merge
  happens some time after ingestion, so a query can see both copies for a
  while. Every query below counts distinct values for that reason.
- A token that is well formed but belongs to no project still gets 200 and
  `ok`, and nothing is stored. A 202 from this Worker is therefore not
  proof. The smoke check looks in PostHog.

## Settings

All three are secrets. A Worker missing any of them answers 503 and sends
nothing.

| Secret | Value |
| --- | --- |
| `POSTHOG_HOST` | `https://us.i.posthog.com` or `https://eu.i.posthog.com`. The region is not chosen yet |
| `POSTHOG_TOKEN` | The project token, `phc_…`. It can write events and read nothing |
| `INSTALLATION_SECRET` | 32 random bytes: `openssl rand -hex 32`. Keep a copy in the password manager |

`INSTALLATION_SECRET` is what makes `distinct_id` useless outside PostHog
and stable inside it. Changing or losing it gives every installation a new
`distinct_id`: counts of unique installations double for the periods that
span the change, and retention breaks there. Do not rotate it on a
schedule.

## Run it locally

```sh
cd metrics
printf 'POSTHOG_HOST=http://127.0.0.1:8799\nPOSTHOG_TOKEN=phc_local_fake\nINSTALLATION_SECRET=local-fake\n' > .dev.vars
npx wrangler@4 dev --local --port 8798
```

`.dev.vars` is ignored by git. Point `POSTHOG_HOST` at a stand-in to see
what the Worker sends. For a 202 it has to answer 200 with
`{"results":{"<uuid>":{"result":"ok"}}}` for each `uuid` in the batch.
Rate limits need Wrangler 4.36 or newer and are simulated locally.

```sh
curl -i http://127.0.0.1:8798/v1/events -H 'Content-Type: application/json' -d '{
  "schema": 1,
  "installation": "8c1f0c3e-6c0b-4f0e-9b61-2f6f4f6f0a11",
  "events": [{
    "id": "5b0e7a0a-93c1-4f55-8f5c-0f3b1d0f6a52", "name": "browser.active",
    "day": "'"$(date -u +%F)"'", "app_version": "1.0.2", "app_build": "1234",
    "properties": { "spaces": "1" }
  }]
}'
```

## Operator checklist

Nothing here has been done. Work through it in order, and do not build a
release with an endpoint before the last step.

**PostHog**

1. Create the project in the chosen region. Record the region, the plan's
   event retention and who has access on the
   [usage data page](../docs/features/usage-data/README.md#not-settled-yet).
2. Project settings: turn on **Discard client IP data**. Disable the GeoIP
   transformation. Leave autocapture, session replay, heatmaps, surveys and
   exception capture off: the Worker sends none of them and no web snippet
   is installed anywhere.
3. Set the project's time zone to UTC, so a day in a chart is the app's
   day.
4. Copy the project token. Create no personal API key for the Worker.

**Cloudflare**

5. Confirm `odybrowser.com` is a zone in the account. The custom domain in
   `wrangler.jsonc` creates the DNS record and certificate for
   `metrics.odybrowser.com` on deploy.
6. If the account already uses rate limit namespaces `4101` or `4102`,
   change them in `wrangler.jsonc`.
7. Check what the zone logs: Logpush jobs, Log Explorer and any analytics
   that keep client addresses. Record it on the usage data page.
8. Set the secrets and deploy.

   ```sh
   cd metrics
   npx wrangler@4 deploy
   npx wrangler@4 secret put POSTHOG_HOST
   npx wrangler@4 secret put POSTHOG_TOKEN
   npx wrangler@4 secret put INSTALLATION_SECRET
   ```

**Smoke check**

9. Send the `curl` request above to
   `https://metrics.odybrowser.com/v1/events` with a new random
   `installation` and `id`. Expect 202. A 502 means PostHog refused the
   Worker's request: check the token and the host.
10. Find the event in PostHog's activity view. Check that `distinct_id` is
    64 hex characters and not the UUID you sent, that it has no `$ip` and no
    `$geoip_*` property, and that no person profile was created.
11. Send it again and confirm one event remains after PostHog's merge. Send
    a body with an extra key and expect 400. Send a `GET` and expect 405.
12. Delete the test events, or filter that `distinct_id` out of the
    dashboards.

**Disclosure**

13. Fill in every point under
    [Not settled yet](../docs/features/usage-data/README.md#not-settled-yet),
    then follow that page's [rollout](../docs/features/usage-data/README.md#rollout).

**Rollback**

- Stop delivery now: `npx wrangler@4 delete`, or remove the custom domain.
  Each app keeps at most 100 events for at most seven days, retries with a
  delay that grows to six hours and then drops them.
- Stop collection: publish a release built without
  `ODY_ANALYTICS_ENDPOINT`.
- Remove what was collected: delete the events, or the project, in
  PostHog.

## A deletion request

Someone who sends their installation ID, as the usage data page describes,
is asking for the events under one `distinct_id`.

```sh
printf %s '<installation id, lower case>' | openssl dgst -sha256 -hmac "$INSTALLATION_SECRET" -hex
```

Delete the events with that `distinct_id` in PostHog. Without the ID there
is nothing to look up: the app deletes it when usage data is turned off.

## Dashboard queries

PostHog SQL. They were written from PostHog's SQL reference and have not
run against a project, since none exists. Each counts an installation
once, by `DISTINCT distinct_id` or by one row for each installation, so a
duplicate that PostHog has not merged yet changes nothing.

Daily, weekly and monthly active installations. Weeks start on Monday, as
the app's do.

```sql
SELECT toDate(timestamp) AS day, count(DISTINCT distinct_id) AS installations
FROM events
WHERE event = 'browser.active' AND timestamp >= today() - INTERVAL 90 DAY
GROUP BY day ORDER BY day
```

```sql
SELECT toMonday(timestamp) AS week, count(DISTINCT distinct_id) AS installations
FROM events
WHERE event = 'browser.active'
GROUP BY week ORDER BY week
```

```sql
SELECT toStartOfMonth(timestamp) AS month, count(DISTINCT distinct_id) AS installations
FROM events
WHERE event = 'browser.active'
GROUP BY month ORDER BY month
```

Share of a week's active installations that used a second Space, beside
the share that had one. The inner query makes one row for each
installation and week, so an installation is in the numerator only when it
is in the denominator: a `space.multiple_used` whose `browser.active` never
arrived is left out. A week in which nobody used a second Space shows 0.

`had_second_space` reads `spaces` from `browser.active`. That is the number
of Spaces at the first activity of a day, a snapshot and not the day's
highest: a Space made later that day shows on the next active day.

```sql
SELECT week,
       count() AS active_installations,
       sum(used_second_space) AS used_second_space,
       round(sum(used_second_space) / count(), 3) AS used_share,
       sum(had_second_space) AS had_second_space,
       round(sum(had_second_space) / count(), 3) AS had_share
FROM (
  SELECT toMonday(timestamp) AS week,
         distinct_id,
         max(if(event = 'browser.active', 1, 0)) AS was_active,
         max(if(event = 'space.multiple_used', 1, 0)) AS used_second_space,
         max(if(event = 'browser.active' AND properties.spaces IN ('2', '3-5', '6+'), 1, 0)) AS had_second_space
  FROM events
  WHERE event IN ('browser.active', 'space.multiple_used')
  GROUP BY week, distinct_id
) AS installation_weeks
WHERE was_active = 1
GROUP BY week
ORDER BY week
```

Weekly retention by the week an installation was first active.

```sql
SELECT first.week AS cohort,
       dateDiff('week', first.week, seen.week) AS weeks_later,
       count(DISTINCT seen.distinct_id) AS installations
FROM (
  SELECT distinct_id, toMonday(timestamp) AS week
  FROM events WHERE event = 'browser.active' GROUP BY distinct_id, week
) AS seen
JOIN (
  SELECT distinct_id, min(toMonday(timestamp)) AS week
  FROM events WHERE event = 'browser.active' GROUP BY distinct_id
) AS first ON first.distinct_id = seen.distinct_id
GROUP BY cohort, weeks_later
ORDER BY cohort, weeks_later
```

Cohorts by how the installation enrolled. Use the inner query as a filter
for any query above.

```sql
SELECT properties.kind AS kind, count(DISTINCT distinct_id) AS installations
FROM events
WHERE event = 'installation.enrolled'
GROUP BY kind
```

```sql
SELECT toMonday(timestamp) AS week, count(DISTINCT distinct_id) AS installations
FROM events
WHERE event = 'browser.active'
  AND distinct_id IN (
    SELECT distinct_id FROM events
    WHERE event = 'installation.enrolled' AND properties.kind = 'new'
  )
GROUP BY week ORDER BY week
```

Feature adoption: installations that used each feature in a week. For a
share, build it as the second-Space query does, one row for each
installation and week. Dividing by a separate count of active
installations can count an installation that is not in it.

```sql
SELECT toMonday(timestamp) AS week,
       properties.feature AS feature,
       count(DISTINCT distinct_id) AS installations
FROM events
WHERE event = 'feature.used'
GROUP BY week, feature
ORDER BY week, installations DESC
```

Versions in use, and how fast an update spreads.

```sql
SELECT toDate(timestamp) AS day,
       properties.app_version AS version,
       count(DISTINCT distinct_id) AS installations
FROM events
WHERE event = 'browser.active' AND timestamp >= today() - INTERVAL 30 DAY
GROUP BY day, version
ORDER BY day, version
```

Spaces created. This one counts events, so it counts `uuid`.

```sql
SELECT toMonday(timestamp) AS week, properties.source AS source, count(DISTINCT uuid) AS created
FROM events
WHERE event = 'space.created'
GROUP BY week, source
ORDER BY week
```

## Limits

- **An installation is not a person.** A reset, a second data directory or
  turning usage data off and on makes a new one. Installations that have
  usage data off are in no count, and their number is unknown.
- **Days are UTC.** Someone active across midnight UTC is active on two
  days, and a week starts at 00:00 UTC on Monday.
- **A day can arrive up to seven days late**, when a Mac was offline. Past
  that the app drops it. Recent days in a chart keep growing for a week.
- **`feature.used` is one per feature, installation and day**, and only on
  days with activity. It measures reach, not how often.
- **The limits are approximate.** Cloudflare counts per location and
  eventually. They bound abuse and do not meter.
- **Anyone can post a valid body.** The endpoint is public and the app
  holds no secret. The schema and the limits bound what a forger can add:
  counts of allowed events under invented installations, and nothing else.
- **Not checked:** a deployed Worker, real PostHog ingestion and its merge
  of duplicates, the project settings, and Cloudflare's own limiter. The
  smoke check is where they get checked.
