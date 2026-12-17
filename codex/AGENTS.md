<!-- pstack model configuration -->
# pstack model configuration

Canonical cross-harness model overrides for pstack skills. Edit this file and run `~/.agents/sync-pstack-models.sh` to sync the separate copies in `~/.claude/pstack-models.md`, `~/.gemini/config/pstack-models.md`, `~/.codex/pstack-models.md`, and the pstack block in `~/.codex/AGENTS.md`.

Each pstack SKILL.md names its defaults; the values here override those defaults. Delete a line to fall back to the skill default. A value of `inherit-parent` or `auto` runs that role on the parent session's model. A model may carry a reasoning effort (`@low`, `@medium`, `@high`, `@xhigh`, `@max`) and an optional `(fast)` tag for Claude `fastMode: true`. `default effort` sets the level for a value without one. `session hook: off` disables supported pstack SessionStart routing hooks; `on` leaves them enabled.

# defaults: 3
# budget: medium (high)

Split: Gemini 4 Neon (Antigravity) handles planning, grilling, hillclimb loops, judgment/prose (`@high`), and the Google panel seat. Opus 5.5 (Claude) handles implementation (`feature, refactoring` at `@medium`, UI/visual at `@xhigh`), `no-comments reviewer` (`@high (fast)`), escalation from Astra or DeepSeek, and the Anthropic panel seat. DeepSeek V4.1 Flash 1214 (OpenCode) handles `swarm workers` (`@high`) as a fast trial seat. GPT-6.3 Astra (Codex) handles code review, `bug-fix`, `perf-issue`, `thermos reviewers` (`@high`), `strongest judgment` (`@xhigh`), and the OpenAI panel seat. Fable 5.2 is reserved as a final escalation if both Astra and Opus fail.

## Routing across T3 Code providers

- **`antigravity:<model> @<effort>`:**
  - In an Antigravity parent already running `<model>` at the same effort when no separate worktree or background thread is needed: use native `invoke_subagent` (`TypeName: "self"` for writes/shell/MCP, `"research"` for read-only, omit `Model` to inherit).
  - In an Antigravity parent needing a different effort, worktree, or background thread, or in a **Codex or Claude Code parent**: call T3 Code `delegate_task` with `target: {providerInstanceId: "antigravity", model: "<model>", options: {thought_level: "<effort>"}}`.
- **`codex:<model> @<effort>`:**
  - In a Codex parent already running `<model>` at the same effort when no separate worktree or background thread is needed: use native `spawn_agent`.
  - In a Codex parent needing a different effort, worktree, or background thread, or in an **Antigravity or Claude Code parent**: call T3 Code `delegate_task` with `target: {providerInstanceId: "codex", model: "<model>", options: {reasoningEffort: "<effort>"}}`. Always pass `reasoningEffort` explicitly (`gpt-6.3-astra` defaults to `low`).
- **`opus @<effort>` / `fable @<effort>` (optional `(fast)`):**
  - In a Claude Code parent: use the native `Agent` tool with `model: "opus"` (or `"fable"`) and that `effort` (omit `(fast)` on native `Agent`), or `delegate_task` when a worktree, background run, or `fastMode` is needed.
  - In an **Antigravity or Codex parent**: call T3 Code `delegate_task` with `target: {providerInstanceId: "claudeAgent", model: "claude-opus-5-5" | "claude-fable-5-2", options: {effort: "<effort>"}}`. Pass `fastMode: true` only on roles tagged `(fast)`.
- **`opencode:<model> @<variant>`:**
  - Call T3 Code `delegate_task` with `target: {providerInstanceId: "opencode", model: "<model>", options: {variant: "<variant>"}}`. For `opencode/deepseek-v4.1-flash-free`, valid `variant` values are `low`, `high`, and `max` (no `medium`).
- **UI & visual design exception:** For UI or visual-design `feature, refactoring` work, route to `opus @xhigh` instead of `opus @medium`.
- **Trivial edits:** Keep trivial two-line mechanical, doc, or config edits on the native parent model rather than paying cross-provider child-thread startup.
- **Escalation:** If `opus @medium` fails verification twice on a feature or refactor, retry once on `opus @high` (or `codex:gpt-6.3-astra @high` for non-UI logic). If DeepSeek V4.1 Flash fails verification twice on `swarm workers` (or OpenCode rate-limits), retry on `opus @medium`. If Neon fails verification twice on hillclimb, retry once on `codex:gpt-6.3-astra @high`. If Astra fails twice on `bug-fix` or `perf-issue`, retry once on `opus @xhigh` (and `fable @xhigh` only if both fail).
- **Fallback:** If `delegate_task` is unavailable or a target provider reports a usage cap, run that role on the parent's native model at the same effort and say so. Do not stall waiting for a cap to reset.

## Roles

feature, refactoring: opus @medium
bug-fix: codex:gpt-6.3-astra @high
perf-issue: codex:gpt-6.3-astra @high
hillclimb: antigravity:gemini-4-neon @high
judgment and prose: antigravity:gemini-4-neon @high
strongest judgment: codex:gpt-6.3-astra @xhigh
swarm workers: opencode:opencode/deepseek-v4.1-flash-free @high
arena runners: antigravity:gemini-4-neon @high, codex:gpt-6.3-astra @high, opus @xhigh
arena cross-judge pool: codex:gpt-6.3-astra @high, opus @xhigh, antigravity:gemini-4-neon @high
interrogate reviewers: codex:gpt-6.3-astra @high, opus @high, antigravity:gemini-4-neon @high
code reviewer: codex:gpt-6.3-astra @high
thermos reviewers: codex:gpt-6.3-astra @high
no-comments reviewer: opus @high (fast)

default effort: high
<!-- end pstack model configuration -->

## T3 Code

This section applies only when the t3-code MCP tools are available. Their names
may carry a prefix such as `mcp__t3-code__`. In any other harness, ignore it.

- Waiting on CI: after pushing to a PR, call `watch_pull_request` with the PR
  URL and end your turn. T3 Code wakes the thread when checks finish, someone
  else comments, or the branch conflicts. Don't poll with `sleep` loops,
  `gh pr checks --watch` or `gh run watch`. Call `unwatch_pull_request` when
  you hand the work back. In a delegated child task, don't wait on CI; report
  the PR URL to the parent.
- Browser previews: before `preview_open`, check for an open preview with
  `t3_preview_list` or `preview_status` and reuse it with `preview_navigate`.
  Each new preview takes about 10 seconds to open.

## Checks

While iterating, run the narrowest check that covers the change, such as one
test file or one package's typecheck. Run the project's full validation (for
example `bun run validate`) once before pushing or handing off, not after every
edit.

Send the output of a long check to a file and read the failures, not the whole
log: `<command> > /tmp/check.log 2>&1 || tail -n 60 /tmp/check.log`. A passing
run needs only its exit code.

## Screenshots

Read a screenshot once; a second read of the same file adds nothing. Capture at
viewport size. Crop a full-page capture to the region in question before reading
it, because a tall page scaled to fit is unreadable. Shrink a high-density
capture with `sips -Z 1600 in.png --out /tmp/small.png`.
