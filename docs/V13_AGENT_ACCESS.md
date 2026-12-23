# NOOP v13 — Agent Access (MCP) module spec

Status: proposal, 24 Dec 2026. Primary consumer: Moe's Muse.
Goal: let Muse answer physiology questions from NOOP data — "am I fit to
fly tomorrow?", "what did Singapore trips do to my sleep?" — under Moe's
explicit, scoped, revocable consent. Read-only by default; no cloud relay
operated by NOOP.

## 1. What already exists

`Packages/NoopLocalAccess`: a local MCP server (`noop-local-access`,
protocol 2025-06-18) + CLI, read-only against the local store, with five
tools: `health_snapshot`, `metric_series`, `data_freshness`,
`sleep_summary`, `workout_summary`. Bounded arguments, tests present.

This spec extends that package; it does not replace it.

## 2. Sharing routes to Muse (in order of preference)

Muse runs off-device, so "local MCP" needs a transport Moe controls:

1. **Snapshot share (default).** NOOP exports a signed, scoped snapshot
   file (JSON, schema-versioned) via share sheet / Files. Moe sends it to
   Muse in chat. Zero standing access; every share is a deliberate act.
   Best for one-off questions.
2. **Tailscale HTTP MCP.** `noop-local-access` gains a Streamable HTTP
   transport bound to the tailnet interface only, bearer-token auth,
   token generated in NOOP and stored by Muse in its Secure Vault as a
   custom connector. Live queries, revocable by rotating the token or
   toggling the server off. Requires the Mac (or always-on host) running
   NOOP's store.
3. **iOS App Intents / Shortcuts export.** One-tap "Share health snapshot
   with Muse" shortcut producing the same snapshot file. Convenience
   wrapper over route 1.

Explicitly out of scope: NOOP-operated cloud, public internet exposure,
write access to health data, strap control via MCP.

## 3. Consent and scopes

Scopes are granted per route and shown in plain language in NOOP settings:

| Scope | Grants |
|---|---|
| `summary` | Daily scores, sleep/workout summaries, freshness |
| `series` | Metric time series (bounded ranges) |
| `signal` | Raw Signal Lab outputs: quality grades, protocol results, HRV sets |
| `raw` | Beat-level R-R / waveform windows (bounded, explicit per request) |
| `journal` | Journal/mood entries (off by default, separate toggle) |

Rules:

- Default grant: `summary` + `series`. `raw` and `journal` require
  separate opt-in.
- Every tool response carries provenance: source device, algorithm
  versions, quality grades, data-as-of timestamp.
- Audit log in NOOP: every MCP call (tool, scope, time, result size),
  viewable and exportable by Moe.
- Kill switch: one toggle stops the server and invalidates tokens.
- Snapshot files embed scope + expiry; Muse must treat expired or
  out-of-scope data as unavailable, not infer around it.

## 4. Tool surface v2

Existing five tools retained unchanged. Additions:

| Tool | Scope | Returns |
|---|---|---|
| `readiness_drivers` | summary | Readiness headline + driver z-scores vs baseline |
| `sleep_debt` | summary | Sleep need, banked, debt, regularity, circadian phase |
| `fit_to_fly_inputs` | summary+signal | IMSAFE pre-fill: sleep debt, time awake, HRV/RHR deviation, illness signal, circadian window |
| `signal_quality` | signal | Recent quality grades, artefact %, wear gaps |
| `protocol_results` | signal | Raw Signal Lab protocol history (resting/orthostatic/DFA) |
| `hrv_set` | signal | Full HRV set for a window, with gates and quality |
| `rr_window` | raw | Bounded beat-level R-R export for a stated window |
| `compare_periods` | series | Two date ranges, metric deltas with effect sizes |
| `data_gaps` | summary | Missing nights, sync gaps, decode limitations by metric |

All tools: bounded ranges, pagination, structured errors, no free-text
SQL, no arbitrary file access. Responses are JSON with units and
algorithm versions; large series downsampled with the method stated.

## 5. Resources and prompts

- Resources: `noop://schema` (metric catalogue + units),
  `noop://limitations` (5.0 decode limits, so the agent never overclaims),
  `noop://snapshot/manifest` for shared files.
- Prompts: `fit_to_fly_brief`, `trip_recovery_review`,
  `weekly_physiology_review` — templates that call the tools above and
  require citing quality/freshness in the answer.

## 6. Security

- Bearer token ≥256-bit, constant-time compare, per-route tokens.
- HTTP transport binds tailnet interface only; refuse non-tailnet binds.
- Rate limits and max response sizes; raw windows capped (e.g. 24 h).
- No identifiers beyond what Moe's store already holds; no location
  unless a future explicit scope adds it.
- Threat model documented in-repo: token theft = read access until
  rotation; snapshot file = bearer artefact, treat like a health record.

## 7. Muse integration

- Snapshot route: Muse reads the file in chat; no setup.
- Tailscale route: register as a Muse custom connector (MCP over HTTP,
  token in Secure Vault). Muse must state data-as-of and quality when
  answering, and must not present screening metrics as diagnosis.
- Standing rule for Muse: health answers cite NOOP provenance; if data
  is stale (>36 h) or quality grade C, say so before concluding.

## 8. Milestones

- M1: Snapshot export + schema + scopes UI (works with Muse day one).
- M2: Tool surface v2 on existing stdio server + audit log.
- M3: HTTP transport + token auth + Muse custom connector.
- M4: Prompts/resources polish; Shortcuts wrapper.

## 9. Validation

- Contract tests per tool (schema, bounds, scope denial).
- Scope-escalation tests: a `summary` token must fail `rr_window`.
- Snapshot round-trip test: export → parse → identical values.
- Red-team pass: path traversal, oversized ranges, token guessing,
  non-tailnet bind refusal.
