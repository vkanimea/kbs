# KBS Conventions — Read This Before Acting

**Why this file exists.** KBS is a long-lived knowledge system operated by *whatever
model the owner has wired*. Nothing here assumes a particular model, provider, or
vendor. These are the conventions a fresh model cannot infer from the files alone and
would otherwise have to rediscover by costly trial and error. Read this **first**, then
`agents.md`.

If a convention here ever conflicts with a specific session instruction, the session
instruction wins — but say so explicitly, because it means this file is stale.

---

## 1. System Repo vs Data Instance — the two-repo rule

There are **two** KBS repos, and confusing them is the single most common error:

| | System repo | Data instance |
|---|---|---|
| Path | `~/AIC/kbs` (source of truth) | `~/kbs` (synced copy + owner data) |
| Holds | `scripts/`, `templates/`, `docs/`, `VERSION` | wiki topics, INBOX, DECISIONS, ACTIONS, log |
| How to change | Edit **here** | Edited by the owner / by operations |
| Git | private GitHub (CI-validated) | private GitHub + offsite Gitea |

**The rule: fix upstream, sync down.** A *system-owned* file edited only in `~/kbs`
is overwritten by the next `kbs-sync.sh` run. So:

1. Edit system-owned files in `~/AIC/kbs`.
2. Run `scripts/kbs-sync.sh` to propagate down.
3. Never treat `~/kbs/scripts/…` as the place to make a system change.

**System-owned paths** are exactly the list in `scripts/kbs-sync.sh` (`SYSTEM_PATHS`) —
`templates/agents.md→agents.md`, `PROMPTS.md`, `VERSION`, `CHANGELOG.md`,
`templates/reference/*.md→reference/*.md`, and every file under `scripts/`. Everything
else in the instance (wiki, INBOX, DECISIONS, ACTIONS, FAILURES, SUCCESSES, log,
JOURNAL, model.conf) is **owner data** — never overwrite it from the system repo.

If the drift guard fires, check which repo you are in before assuming a false alarm.

---

## 2. Model wiring is configuration, not code

No script may hardcode a provider or model. Wiring resolves in this order:

1. **Environment** — `PI_PROVIDER` / `PI_MODEL` (per-invocation override)
2. **Instance config** — `$KBS/model.conf` (seed from `templates/model.conf.example`)
3. **Fail loudly** — with a message naming the fix; never silently default to one vendor

`scripts/model-config.sh` implements this (`kbs_resolve_model`). Scripts that need a
model source it and call it. Swapping models is then a one-line config edit, and the
absence of config is a clear error rather than a quiet assumption.

---

## 3. Output contracts are checked, not assumed

The pipeline (`Capture → Ingest → Build → Query → Improve`) depends on output *shape*,
not prose quality. When producing artefact for a stage, match the shape the pipeline
expects — do not invent a variant because it reads better:

- **Capture points:** `INBOX.md`, `CHAT_INBOX.md`, `FAILURES.md`, `SUCCESSES.md`.
- **Why vs what:** `DECISIONS.md` holds the *why*; `ACTIONS.md` holds dated commitments.
- **Wiki topics:** the typed-link format in `agents.md §Wiki Page Format`.
- **Close-out:** the 11-step routine in `reference/session-close.md`.

A model new to the system should **copy the existing shape** of a nearby entry rather
than derive a fresh one. If the shape seems wrong, propose a system change — do not
fork the format in one entry.

**Run the linter, then fix what it reports.** `scripts/kbs-lint.sh [instance]` is a
deterministic, offline shape checker (no LLM, no network). It reports `file:line`
problems for ACTIONS/DECISIONS/FAILURES/SUCCESSES/INBOX/CHAT_INBOX and exits non-zero
when any are found. Treat it as a required close-out step:

```
~/kbs/scripts/kbs-lint.sh ~/kbs      # 0 = clean, 1 = problems, 2 = usage error
```

This is what makes shape-correctness **model-agnostic**: you do not need to *notice*
your own malformation, only to follow a fix-list. Run it after writing entries and
again at session close. A clean lint is the objective evidence that the output
contract was met — prefer it over a claim that the format looks right.

---

## 4. Close-out must flip status

The recurring defect: work is completed but its `ACTIONS.md` row is never moved to
`Done: Yes`, so it reports as open forever. When closing a session, for every action
touched, set `Done:` and fill `Outcome:` — completed work with an unclosed row is a
bug, not a rounding error. (Observed 2026-10-11: two rows — offsite store and
pre-backup sync — were done on 2026-10-08 but still counted as open.)

Installer **seed rows** (the `20XX-01-01` examples byte-identical to `templates/…`)
are *not* real commitments; they show up in due-counts only because the template
ships them. Retire one with `Done: N/A — installer seed example` if it causes noise.

---

## 5. Provenance and verification

- Assert only what the files support; when asked "where did you get that from",
  the answer must be a path, a line, or a captured entry — not recollection.
- Do not present a plausible reconstruction as fact. If a claim is inferred, mark it.
- Verify before asserting, especially about *this* system's structure (which repo,
  which path is authoritative) — the two-repo rule in §1 exists because this is
  easy to get wrong.
- This is **rule 11** in `agents.md`, global since 2026-10-12: factual/technical claims
  are grounded in a named source, or the agent says it could not verify the claim and stops —
  it does not assert unsourced facts. Opinions, plans, and proposals are exempt.

---

## 6. Posture

Passive by default (Activity Level 0): the owner approves all changes. Read-only
operations are always safe and never need approval. Destructive or outward-facing
actions (pushes, deletes, sends, edits to owner data) wait for explicit instruction.
Never change configuration to work around a problem unless asked.

---

## 7. Worked exemplars — copy, don't derive

Each operation has a canonical real example in `reference/`. When producing a new
entry, open the matching exemplar and mirror its shape. Copying is faster and more
reliable than reconstructing the format from the rules, and it is exactly the kind of
task a weaker model does well.

| You are writing | Exemplar |
|---|---|
| An action | `reference/actions.md` (end: a complete worked entry) |
| A failure | `reference/failures.md` (a real, resolved failure) |
| A success | `reference/successes.md` (a real, validated success) |
| A chat-insight capture | `reference/chat-input.md` |
| A close-out | `reference/session-close.md` |

If the exemplar and the prose rules ever disagree, the exemplar wins — it is the
shape the pipeline actually consumed. Report the disagreement so the rules get fixed.

---

---

## 8. Recency, retrieval hooks, freshness

A model treats everything in its context as equally important — a two-year-old
price ranks equal to today's. KBS makes recency explicit instead of trusting
the reader to notice:

- **Supersede, do not delete.** When an entry is replaced, keep it and add
  `**Superseded by:** <YYYY-MM-DD entry or wiki topic>`; answer from the
  current entry and cite the pointer. Never silently delete history.
- **Write the retrieval hook.** Knowledge entries carry `**Query:**` — the
  literal question a future agent would type to find this. Keyword search over
  these hooks is the primary retrieval path; plain-text retrieval beats
  embeddings at this scale, so the hooks do the work embeddings would.
- **Atoms.** Exact error / exact fix / working command / why — see
  `reference/atoms.md`; the most reusable knowledge is the smallest.
- **Freshness is watched, not assumed.** `scripts/ingest-freshness.sh` warns
  when a connector stops producing (rotated keys, changed permissions, dead
  routes); `scripts/staleness-sweep.sh` reports entries past their shelf life
  (it marks, never deletes). Detail: `docs/connector-hygiene.md`.

The linter enforces the markers: `**Query:**` / `**Superseded by:**` / atom
fields that are present but empty are errors — a marker either carries
content or does not exist.

---

## 9. Atomic Logs & The Brain-Writing Lifecycle

For high-value events (architecture changes, key decisions, project milestones), favor
**atomic log files** over single-line entries in `ACTIONS.md`.

1. **Path:** `kb/<project>/logs/YYYY-MM-DD-<slug>.md`.
2. **Backlinks:** Every log must link to a Parent Topic (MOC) at the bottom.
3. **Snapshots:** Always include an `## Old State` block when changing something.
4. **Ideas:** Store unactioned ideas as `kb/<project>/wiki/topics/idea-<slug>.md`.

This enables "Digital Brain" style queries: "what have I tried?", "what is the before/after
of this config?", and "which ideas for this project are still waiting?".

---

## Changelog

- **V0.130 (2026-12-03)** — §9 added (Atomic Logs, Idea-to-Action lifecycle,
  MOC linking, state snapshots) from the Ardit Sulce "Digital Brain" implementation.
  Moves from monolithic ACTIONS.md to dated log files for high-value events.
- **V0.128 (2026-10-19)** — §8 added (recency/supersession markers, `**Query:**`
  retrieval hooks, atoms, connector freshness) from the Nick Saraev PKB video
  evaluation (LP7bfT4vOlo); BM25-over-vectors validated the existing design,
  these four gaps were adopted owner-approved.
- **V0.119 (2026-10-11)** — created. Names the two-repo rule, model wiring, output
  contracts, close-out status flipping, and provenance expectations, so a model new
  to KBS does not have to rediscover them by trial and error. Added §7 (worked
  exemplars) and the `kbs-lint.sh` close-out step in §3 — the two levers that make
  entry *shape* model-agnostic.
