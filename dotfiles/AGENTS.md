# Project Instructions

## System & Package Management

### Elevation (`gsudo`)
- **Rule:** When a command needs administrator privileges, elevate that command with [`gsudo`](https://gerardog.github.io/gsudo/docs/usage). Do not use `Start-Process -Verb RunAs`, `runas`, or an unelevated retry.
- **Usage:** `gsudo [options] {command} [args]` runs one command elevated. `sudo` is the alias created by the installer. Usage reference: https://gerardog.github.io/gsudo/docs/usage
- **One-off work:** elevate just that one command (`gsudo {command}`). Do not use bare `gsudo` (no command) to elevate the current shell unless the user asks for an elevated session.
- **Many admin commands → one elevated session:** If you will likely run several commands that need admin rights, do not elevate each one separately. Start one elevated PowerShell with `gsudo pwsh` and run all of those commands inside that session, so the whole batch costs one UAC prompt.
- **Common options:**
  - `-n` / `--new` — start in a new console and return immediately
  - `-w` / `--wait` — with `--new`, wait until the command exits
  - `--loadProfile` — load the PowerShell user profile for the elevated command
  - `gsudo status` — show the current user and console status
- Input and output can be piped, for example `gsudo {command} | {filter}`.
- Do not put passwords on the command line. Do not use `--system`, `--ti`, or `--user` unless the user explicitly asks to run as SYSTEM, TrustedInstaller, or another account.
- **Example:**
  ```powershell
  gsudo choco upgrade all -y
  ```

### Chocolatey (`choco`)
- **Rule:** ALWAYS run `choco` commands elevated via `gsudo`.
- **Context:** Chocolatey requires administrator privileges to install, update, or uninstall packages. Running it without elevation will result in permission errors.
- **Rule (multi-command work):** Do not spawn one `gsudo choco ...` process per command — each spawn is its own elevation and can prompt again. Start one elevated PowerShell and run all Chocolatey commands there:
  ```powershell
  gsudo pwsh -NoLogo
  # inside the elevated session:
  choco upgrade all -y
  choco install git -y
  # ... any number of commands, one UAC prompt total
  exit
  ```
- **Usage Example:**
  ```powershell
  # Single command is fine
  gsudo choco install git -y

  # Several commands: one elevated session, not one gsudo per command
  gsudo pwsh -NoLogo

  # Incorrect (will fail without admin rights)
  choco install git -y
  ```

### Winget (`winget`)
- **Rule:** If you encounter error 1603 while doing `winget install`, re-launch the command with `gsudo`.
- **Context:** `winget` package installations can fail with error 1603 due to lack of administrative privileges. Elevating with `gsudo` resolves this.
- **Usage Example:**
  ```powershell
  gsudo winget install <package>
  ```

### Git Cloning
- **Rule:** Always clone `winget-pkgs` with Scalar using `scalar clone --no-src`.
- **Branch clone:** Add `--branch <branch> --single-branch` when cloning a specific branch.
- **Sparse checkout:** After cloning, check out only the needed files with `git sparse-checkout set path/to/needed/files`. See https://git-scm.com/docs/git-sparse-checkout
- **Usage Example:**
  ```powershell
  scalar clone --no-src https://github.com/microsoft/winget-pkgs.git
  scalar clone --no-src --branch <branch> --single-branch https://github.com/microsoft/winget-pkgs.git
  git sparse-checkout set path/to/needed/files
  ```

## Skills

Three skills are mandatory on every task. Load them with the skill tool; do not
work from memory of what they say.

- **`using-agent-skills`** — load first, before any other skill. It routes the
  task to the right skill and carries the operating behaviours that apply
  across all of them.
- **`git-workflow-and-versioning`** — load before the first edit. Every change
  ends in a commit, so its commit discipline binds every task.
- **`code-review-and-quality`** — load before the first commit and before
  declaring any change done. Its five axes are the definition of done here.

## Foundational Directives
- **ALWAYS** recursively search the workspace for the following files before initiating or executing any task:
  - `AGENTS.md`
  - `CODE_OF_CONDUCT.md`
  - `CONTRIBUTING.md`
  - `SUPPORT.md`
- **STRICTLY FOLLOW** all rules, guidelines, constraints, and workflows defined within these documents.
- **EXCEPTION**: This directive is absolute and applies to every interaction *unless* the user explicitly instructs you to ignore, bypass, or override these files in a specific prompt.

## Verification Protocol
After any build/deploy:
1. Run the built executable directly with `--version` to confirm it's the current build
2. Test the specific behavior under investigation (e.g., pipeline output)
3. Only then consider the task complete

## Pre-commit Checklist
- [ ] Build succeeds (`git diff --check` passes)
- [ ] Executable runs and shows expected version
- [ ] Target behavior verified (pipeline, encoding, etc.)
- [ ] Only intended files changed
