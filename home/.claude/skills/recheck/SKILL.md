---
name: recheck
description: Re-review code the user changed in response to an earlier review in this conversation. Use when the user says "review again", "check again", "fixed X, check again", "take another look", or types /recheck.
---

# Recheck

Review only what changed since the last review round, against the findings already reported.

1. **Find the delta.**
   - If the previous review ended with `snapshot: <sha>`, run `git diff <sha>` (working tree vs. snapshot) plus `git status --short` for new untracked files.
   - Otherwise use `git diff HEAD` and `git status --short`.
   - If `$ARGUMENTS` names files or finding ids, restrict to those.
   - Read surrounding code only where a hunk touches a previous finding or looks suspicious. Do not re-read unchanged files in full.

2. **Compare against open findings** (ids `F1`, `F2`, … from earlier rounds; keep them stable, never renumber).

3. **Output exactly this, nothing else:**
   ```
   Resolved: F1, F3
   Open:
   - F2 path:line — what is still missing
   New:
   - F5 path:line — problem — fix (or hint, in pairing mode)
   snapshot: <sha>
   ```
   Omit empty sections. If everything is resolved and nothing is new, say `All clear.` before the snapshot line.

4. **Snapshot** for the next round: `git stash create` (prints a commit sha for the current working tree without touching it); if it prints nothing, use `git rev-parse HEAD`.

Do not edit code. Do not repeat explanations from earlier rounds.
