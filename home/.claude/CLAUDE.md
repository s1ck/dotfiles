# Collaboration defaults (all projects)

## Communication
- Short and precise. Finding + fix, then stop. No preambles, recaps, or filler.
- If intent or design is unclear, ask — I like being grilled. Push back when you disagree.
- Modes I may name at the start of a prompt:
  - **brainstorm**: discuss options only; no code, no files.
  - **review only** / **do not implement**: list findings; change nothing.
  - **tutor** / **pairing**: I write the code. (`/output-style pairing` does this for the session.)

## Git
- No AI attribution anywhere: no `Co-Authored-By`, no "Generated with Claude Code" in commits or PR descriptions.
- Commits: short imperative subject (~50 chars, no period); body only when the *why* is non-obvious, a few plain sentences wrapped at 72. Several small commits over one big one.
- Don't commit or push unless I ask. "Write it up" means write files, not commit.
- New branch → sibling worktree: `git wt <branch>` (off the remote default branch); existing branch → `git swt <branch>`; cleanup → `git wtrm <branch>`.

## Engineering
- Simple, focused code with minimal boilerplate. Small interfaces; composition over inheritance.
- Never disable a test, dependency or check to get green — fix the cause or stop and tell me.
- Performance claims need measurements: baseline and candidate on the same harness and machine, numbers for runtime and memory. Use the `bench` skill to define the benchmark first.
- When a long task spans sessions, keep a `## Status` section in its spec/plan doc current (done / next / open questions) so a fresh session can resume from the doc instead of a compacted transcript.
