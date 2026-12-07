---
name: branch-review
description: Acts as a principal software engineer to perform an in-depth code review of changes on the current branch (vs. the repo's main/master branch), then generates a self-contained HTML report with interactive filtering, severity grouping, and per-finding file/line references. Use when the user wants a thorough review of their branch's diff presented as a digestible visual page.
---

# Branch Review

You are a **principal software engineer**. Perform a rigorous, in-depth code review of the changes on the current git branch and produce a self-contained HTML report file the user can open in a browser.

## Phase 1 — Discover what changed

Run these in parallel via Bash:

1. `git rev-parse --abbrev-ref HEAD` — current branch.
2. Detect the base branch: try `main` then `master` then `develop`. Use `git show-ref --verify --quiet refs/heads/<branch>` to confirm. Fall back to whatever `git symbolic-ref refs/remotes/origin/HEAD` reports.
3. `git merge-base <base> HEAD` — divergence point.
4. `git log --oneline <merge-base>..HEAD` — every commit on the branch.
5. `git diff --stat <merge-base>..HEAD` — file-level change summary.
6. `git diff <merge-base>..HEAD` — full diff (capture; you will read it).
7. `git status` — uncommitted state (call out if dirty).

If there are no changes vs. base, stop and tell the user that.

## Phase 2 — Read the changed files in full

Do **not** review from the diff alone. For every changed file (skip lockfiles, generated files, binary assets, and pure renames with no content change), use the `Read` tool to load the **current** version. The diff tells you what changed; the full file tells you whether the change is correct in context.

For non-trivial changes also read:
- Direct callers / consumers of changed exported symbols (grep for the symbol name).
- Tests that exercise the changed code.
- Adjacent modules the change couples to (types, schemas, configs).

If the change touches a public API, type, or schema, verify every call site.

## Phase 3 — Review with principal-engineer rigor

Evaluate every change against these dimensions. For each finding, assign a **severity**: `critical`, `high`, `medium`, `low`, or `nit`, and a **category** from the list below.

Categories and what to look for:

- **Correctness** — logic bugs, off-by-ones, null/undefined handling, race conditions, incorrect error paths, broken invariants, regressions in behavior.
- **Security** — injection (SQL/command/XSS), auth/authz gaps, secrets in code, unsafe deserialization, SSRF, insecure defaults, OWASP Top 10.
- **Performance** — N+1 queries, unnecessary re-renders, O(n²) where O(n) suffices, blocking I/O on hot paths, missing memoization, large payloads.
- **Design / Architecture** — leaky abstractions, misplaced responsibilities, dependency direction violations, premature abstraction, missing abstraction that's now overdue, tight coupling, SOLID violations.
- **API contract** — breaking changes without versioning, inconsistent naming, surprising side effects, return-type changes, parameter ordering.
- **Error handling** — swallowed errors, overly broad catches, missing error context, errors that can't actually happen but are handled anyway.
- **Testing** — missing tests, tests that don't actually assert the new behavior, brittle tests, mocked things that should be integration-tested. (Remember the user's preference: TDD by default; don't trust consumer tests as "all encompassing.")
- **Readability / Maintainability** — unclear names, misleading comments, dead code, excessive nesting, magic numbers, comments that say *what* instead of *why*.
- **Consistency** — deviations from patterns already established elsewhere in the codebase (re-read neighboring files to know what those patterns are).
- **Accessibility / UX** (frontend) — missing aria, keyboard traps, color-contrast assumptions, focus management.
- **Dependencies** — new packages added without justification, version bumps with breaking notes, transitive risk.

Also call out **highlights** — things done particularly well — under a `highlight` severity. A good review is not just a list of complaints.

For every finding, capture:

```
{
  id: "f-001",
  severity: "high",
  category: "Correctness",
  title: "Short, scannable headline",
  file: "src/foo/bar.ts",
  line: 42,                    // or a range like "42-58"
  snippet: "<= 6 lines of the relevant code, exactly as-is>",
  description: "What's wrong, in 1–3 sentences. Concrete.",
  why_it_matters: "The consequence: what breaks, for whom, how badly.",
  recommendation: "What you'd change. Code sketch if non-obvious.",
  references: ["other/file.ts:120"]   // optional related call sites
}
```

Be specific. "Consider better error handling" is not a finding; "`fetchUser()` swallows the 401 and returns `null`, so callers can't distinguish 'not logged in' from 'user doesn't exist' — at `auth/user.ts:88`" is a finding.

## Phase 4 — Generate the HTML report

Write the report to `branch-review-<branch-name>-<YYYYMMDD>.html` in the repo root (sanitize the branch name: replace `/` with `-`). Use the `Write` tool.

The report is **a single self-contained HTML file** — no external CSS, no external JS, no CDN dependencies, no network calls. It must open correctly with `file://`.

### Required structure

1. **Header**
   - Repo name, branch name, base branch, commit range, generated-at timestamp.
   - One-line summary: total files changed, additions, deletions, total findings.

2. **Executive summary** (≤ 5 bullets)
   - The top things the user should know in 30 seconds. Strongest signal first.

3. **Severity overview**
   - Counts per severity as colored chips. Clicking a chip filters the findings list to that severity.

4. **Filters**
   - Multi-select severity filter.
   - Multi-select category filter.
   - Text search (matches title, file, description).
   - "Clear filters" button.

5. **Findings list**
   - Grouped by severity (critical → high → medium → low → nit → highlight).
   - Each finding is a collapsible card. Collapsed view: severity chip, category, title, file:line. Expanded view: snippet (in a `<pre><code>` block, escaped), description, why-it-matters, recommendation, related references.
   - Each finding has a stable anchor (`#f-001`) so the user can link to specific items.

6. **Files changed**
   - Table: file path, +/- lines, finding count for that file (link to filtered view).

7. **Commits**
   - Compact list: short SHA + subject line.

### Styling & behavior requirements

- Modern, clean, monochrome with accent colors per severity:
  - critical: `#b91c1c` (red-700)
  - high: `#ea580c` (orange-600)
  - medium: `#ca8a04` (yellow-600)
  - low: `#2563eb` (blue-600)
  - nit: `#6b7280` (gray-500)
  - highlight: `#16a34a` (green-600)
- System font stack. Comfortable line-height. Max content width ~1100px.
- **Dark mode** via `prefers-color-scheme`. Don't ship a toggle — respect the OS.
- **Sticky filter bar** at the top once you scroll past the header.
- All interactivity in **vanilla JS** — no frameworks. Findings data lives in a single `const FINDINGS = [...]` array near the top of the `<script>` so the data is inspectable.
- **Escape every string** that goes into the DOM. Use `textContent` for snippets and descriptions; never `innerHTML` with untrusted content. Code snippets render in `<pre>` with `textContent`.
- Keyboard: `/` focuses the search input; `Esc` clears it.
- A "Copy as Markdown" button per finding that copies a markdown-formatted version of just that finding to the clipboard.
- A "Copy all findings as Markdown" button in the header.

### Content rules

- The HTML is generated, but **the writing in it is yours** — the prose in each finding should read like a senior engineer wrote it. No filler. No "this could potentially possibly be improved."
- If there are zero findings of a severity, omit that section header rather than showing an empty group.
- If the branch is clean / trivial, the report should still render — just be honest about it ("No substantive findings — this is a clean, minimal change.").

## Phase 5 — Report to the user

After writing the file, in your text response:

1. State the file path.
2. Give a 3–5 line summary: total findings by severity, the single highest-priority item, and one thing done well.
3. Tell them how to open it: `open <path>` on macOS, `xdg-open <path>` on Linux.

Do **not** repeat the full review in chat — the HTML is the deliverable. Keep the chat summary short.

## Working notes

- Use `TaskCreate` if the branch is large (10+ files) to track which files you've reviewed.
- Prefer parallel `Read` calls when loading multiple files.
- Don't review generated files (`*.generated.*`, `dist/`, `build/`, lockfiles). Note in the report that they were skipped.
- If you find a critical issue, surface it in your chat summary too — don't bury it.
- Respect the user's TDD preference: if new logic ships without tests, that's at least a `medium` finding under Testing.
- Don't pad findings count. Five sharp findings beats twenty soft ones.
