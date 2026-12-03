# New AI Model Onboarding Checklist

Use this checklist when evaluating or promoting a new AI model for **KBS + pi**.

## 1. Model Selection & Smoke Test
- [ ] **Tier & cost**: Verify price, context window, and quality (AA Intelligence Index) against the 3-tier ladder (workhorse / budget reasoning / heavy reasoning). Exclude free-tier models.
- [ ] **Provider ID**: Confirm exact format (e.g. `openrouter/deepseek/<model>`, `google/<model>`, `openai/<model>`).
- [ ] **Live API smoke test**: Test a real call with enough `max_tokens` (reasoning models can return `content: None` if reasoning tokens exhaust `max_tokens`).
- [ ] **Tool-calling & JSON**: Confirm the model reliably emits valid tool calls and structured output (required for pi and `kbs_capture`).

## 2. Configuration Wiring
- [ ] **`~/kbs/model.conf`**: Update `PI_PROVIDER` / `PI_MODEL` (or add as a documented tier override) and verify with `scripts/model-config.sh`.
- [ ] **`~/.pi/agent/settings.json`**: Ensure the model pattern is in `enabledModels` and (if becoming default) update `defaultProvider` / `defaultModel`.
- [ ] **Jev route ladder**: Update `TYPESAFE_ROUTE_MODELS` in `~/kbs/scripts/pi-jev-boot.sh` (and mirror upstream to `kbs-system` so `kbs-sync.sh` doesn't overwrite it).
- [ ] **Auxiliary scripts**: Check if OpenViking VLM or `graphify-index.sh` need updating.

## 3. KBS Environment & Guardrails
- [ ] **Read order at session start**: `CONVENTIONS.md` -> `SYSTEM.md` -> `agents.md` -> `reference/model-onboarding.md` (plus `~/.pi/agent/AGENTS.md` / `SKILLS-AND-EXTENSIONS.md`) so the model understands the KBS workflow, tool behavior, and approval rules.
- [ ] **Two-repo rule**: System files (`scripts/`, `docs/`, `reference/`, templates) belong in `kbs-system` first, then sync to `kbs-data` (`~/kbs`).
- [ ] **Privacy gate (`kbs-data`)**: Never commit SPC personal names, staff emails, or org-internal data to `~/kbs` (pushes to external GitHub). Scan diffs before committing.
- [ ] **Credentials & vault encryption (`SECURITY.md`)**:
  - **Acceptable:** Store secrets in `ansible-vault` encrypted files; decrypt only at runtime inside a script/subshell without printing, logging, or passing them on CLI args.
  - **Unacceptable:** Running `ansible-vault view` into the transcript, echoing/printing secrets, exporting plaintext tokens into shell history/logs/reports, or committing unencrypted credentials.
- [ ] **No fabricated dates/sources**: Cite real tool output or files; validate with `scripts/kbs-provenance.sh`.

## 4. Pi Harness & Memory Workflow
- [ ] **Skills**: Match tasks against `SKILL.md` descriptions and read the full `SKILL.md` before executing.
- [ ] **Memory before acting**: Query `viking_search` / `memory_search` / `session_search` before making architectural or config changes.
- [ ] **Batching**: Use `codemode` for independent parallel tool calls.
- [ ] **Capture**: Route new observations/decisions to `kbs_capture` (`INBOX.md`) or `DECISIONS.md` rather than leaving them only in chat.
- [ ] **Tool behavior & approval**: Confirm the model uses `read`/`edit`/`write`/`bash` per pi rules and respects local filesystem approval (soft rule in `~/.pi/agent/AGENTS.md` + hard `tool_call` confirmation via `~/.pi/agent/extensions/confirm-fs-tools/`).

## 5. Acceptance Verification
- [ ] **Config resolution**: Run `scripts/model-config.sh` and confirm it resolves cleanly.
- [ ] **Output shape**: Run a canonical KBS task in a sandbox and validate with `scripts/kbs-lint.sh`.
- [ ] **Interactive check**: Open `/model` in pi (press `Tab` if in `scoped` view to see `all`) and confirm the model responds cleanly.
