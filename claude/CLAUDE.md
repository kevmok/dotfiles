@{{HOME}}/.claude/pstack-models.md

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

## Browser automation

Use browse (OpenCode) for any browser automation: opening sites, clicking,
filling forms, scraping, and QA of a changed flow. Use its `browse` MCP tools,
or the native CLI at `~/.local/bin/browse`; `browse skill` prints its guide.
Don't use agent-browser, `npx agent-browser`, or the npm `@opencode/browse`
shim, because the native binary benchmarked faster on this machine. A repo
skill or doc that names agent-browser still gets browse. browse drives my real
Chrome with my logins, so treat its tabs as my session. If `browse status` says
the extension isn't connected, ask me to open Chrome with it; don't fall back
to another tool.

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
