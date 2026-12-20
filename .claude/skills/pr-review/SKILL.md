---
name: pr-review
description: Review pull requests, branches or local changesets. Use when asked to review a PR, a diff, a branch, "my changeset" or "the current branch against master".
---

# PR review

* Read the intent and the full diff before commenting.
  * PR: `gh pr view <n>` and `gh pr diff <n>`.
  * Branch: `git diff origin/master...HEAD` (plus the tracking PR's description if one is named).
  * Local changeset: `git diff HEAD` and `git status --short` for untracked files.
* Check correctness first, then performance-sensitive paths, then API/naming.
* Check that changed behavior and new code are covered by tests.
* Evaluate added complexity; propose simpler options that achieve the same outcome.
* Flag `unsafe` Rust without a `// SAFETY:` comment, and any use of `sun.misc.Unsafe` in Java.
* Never post anything: no `gh pr review`, `gh pr comment`, or API calls. Output the review in the session only.

## Output format
1. **Summary**: what the change is trying to achieve (2-3 sentences).
2. **Verdict**: does it achieve that goal? (one line)
3. **Findings**, grouped by severity, each as `F<n> path/to/file:line — problem — fix`:
   - **Blocking**: correctness, soundness, missing tests for changed behavior
   - **Should fix**: performance, API/naming, missing tests for new code
   - **Nit**: style, minor simplifications
4. Last line: `snapshot: <sha>` from `git stash create` (or `git rev-parse HEAD` if it prints nothing).

Finding ids stay stable for the rest of the conversation. Follow-up rounds ("review again", "fixed F2") use the `recheck` skill.
