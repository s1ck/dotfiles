# s1ck's dotfiles

Terminal setup for Pop!_OS (COSMIC, Wayland): zsh without a framework,
starship, atuin, fzf, zoxide, helix, zellij, alacritty, and the Claude Code
config. Linux only.

`home/` mirrors `$HOME`. `install.sh` symlinks every file in it into `~`, one
link per file (never a directory), so editing a config in `~` edits the repo.
`setup.sh` installs the tools.

## Fresh machine

```bash
git clone https://github.com/s1ck/dotfiles ~/Devel/dotfiles
cd ~/Devel/dotfiles
./setup.sh      # apt, font, rustup + cargo tools, helix, uv tools, sdkman, lazygit,
                # lazydocker, Claude Code + plugins, completions, gh, login shell
./install.sh    # link home/ into ~ (existing files are moved to <file>.bak)
```

Then fill in the local files (see below), import the shell history once, and
log out and back in:

```bash
atuin import zsh
```

`./setup.sh <section>...` runs single sections, e.g. `./setup.sh cargo_tools`.
`./setup.sh update_binaries` updates the GitHub release binaries in
`~/.local/bin` (fzf, lazydocker, ...), which topgrade does not cover.

Without root (e.g. a shared dev box), run `./setup.sh --no-sudo`: it skips apt,
the font and the login-shell change, installs direnv, shellcheck and fd into `~`, and
prints the apt packages still missing for someone with sudo to install. `cb`
copies via OSC 52 there, so the text lands in the local clipboard over ssh.

## Local files (not tracked)

| File | Holds |
|---|---|
| `~/.gitconfig.local` | git identity, included by `~/.gitconfig` |
| `~/.ssh/config.local` | private hosts and keys, included by `~/.ssh/config` |
| `~/.zsh_extra` | machine/work specifics: tool paths, gcloud, project aliases, gh aliases |

`install.sh` creates `~/.zsh_extra` and `~/.ssh/config.local` from the
`*.example` files once. `~/.gitconfig.local`:

```ini
[user]
    name = Your Name
    email = you@example.com
```

## Editing

- Edit files in `~` or in `home/`; they are the same file.
- A new config file goes into `home/` at its path relative to `~`; run
  `./install.sh` to link it.
- Some tools replace a file instead of writing into it, which turns the
  link into a plain copy. `./install.sh --check` lists those; copy the file
  back into `home/` and re-run `./install.sh`.
- `copy/` also mirrors `$HOME`, but its files are copied, not linked: the
  COSMIC shortcuts (COSMIC rewrites its files) and `~/.ssh/config` (ssh
  rejects a group-writable config, and git can leave the repo file that
  way). After changing a shortcut, copy it back by hand:
  `cp ~/.config/cosmic/com.system76.CosmicSettings.Shortcuts/v1/{custom,system_actions} copy/.config/cosmic/com.system76.CosmicSettings.Shortcuts/v1/`
- Tests: `./tests/run.sh` (runs against a temporary `$HOME`).

## Helix

Built from `master` in `~/Devel/Rust/helix`; `~/.config/helix/runtime` points
into that clone. `hx-update` pulls and rebuilds, grammars included. topgrade
does not touch it.

## Claude Code

`home/.claude/` holds the user-level setup: `CLAUDE.md`, `settings.json`,
output styles and the `bench`, `pr-review` and `recheck` skills. Memory,
projects and other runtime state in `~/.claude` stay local. `setup.sh`
installs Claude Code and the plugins enabled in `settings.json`.

## Worktrees and zellij

One branch, one sibling worktree, one zellij session:

```bash
gwt my-branch     # new branch off the remote default branch, in ../<repo>-my-branch
zj                # session "<repo>-my-branch": claude 50% | shell 25% | lazygit 25%
git wtrm my-branch  # remove worktree, delete branch if merged, delete the session
```

Use `gwt <branch>` (new) and `gswt <branch>` (existing) to land in the
worktree. `git wt` and `git swt` only create it and print its path; a git alias
cannot change the shell's directory.

In a worktree created by linear-agent, the claude pane attaches to the agent's
session (`~/bin/claude-here`).

`zj` reattaches if the session exists; inside zellij it opens a new tab
instead. Claude and lazygit start through `~/bin/envrun`, so they get the
worktree's direnv environment.

Untracked local files follow into new worktrees as symlinks to the main
checkout. List them once per clone, on every machine (stored in its
`.git/config`, not tracked):

```bash
git config --add wt.link devenv.local
git config --add wt.link .envrc   # also gets `direnv allow`ed
```

A listed file that is missing from the main checkout is skipped.
`git wtlink <absolute path>` links them into a worktree that already exists.

## Git helpers

| Command | Does |
|---|---|
| `git up` | fast-forward the default branch, also when a worktree has it checked out |
| `git remaster` | fetch, then rebase interactively onto `origin/<default>` |
| `git merged` | list branches merged into `origin/<default>`, except the default and those in a worktree |
| `git dm` | delete the branches `git merged` lists |
| `git pair` | pick co-authors with fzf and add them to the last commit |

## Not covered: GUI apps

Install by hand: JetBrains Toolbox, 1Password, Slack, browsers, Spotify,
Docker, aws-cli, gcloud.

## Credits

Started as a fork of [mathiasbynens/dotfiles](https://github.com/mathiasbynens/dotfiles)
via [knutwalker/dotfiles](https://github.com/knutwalker/dotfiles). MIT licensed.
