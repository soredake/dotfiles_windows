# Project Instructions

## System & Package Management

### Elevation (`gsudo`)
- **Rule:** When a command needs administrator privileges, elevate that command with [`gsudo`](https://gerardog.github.io/gsudo/docs/usage). Do not use `Start-Process -Verb RunAs`, `runas`, or an unelevated retry.
- **Usage:** `gsudo [options] {command} [args]` runs one command elevated. `sudo` is the alias created by the installer. Usage reference: https://gerardog.github.io/gsudo/docs/usage
- **Cache (required):** Before the first `gsudo` command in a task, run `gsudo cache on` so later elevations reuse one UAC prompt. When that work or prompt is finished — success, failure, cancellation, or partial completion — ALWAYS run `gsudo cache off`. Do not leave the cache enabled.
- **Prefer a single elevated command** over elevating the whole shell. Bare `gsudo` (no command) elevates the current shell and should not be used unless the user asks for an elevated session.
- **Common options:**
  - `-n` / `--new` — start in a new console and return immediately
  - `-w` / `--wait` — with `--new`, wait until the command exits
  - `--loadProfile` — load the PowerShell user profile for the elevated command
  - `gsudo status` — show the current user, cache, and console status
- Input and output can be piped, for example `gsudo {command} | {filter}`.
- `gsudo cache on` expects one UAC prompt. Do not put passwords on the command line. Do not use `--system`, `--ti`, or `--user` unless the user explicitly asks to run as SYSTEM, TrustedInstaller, or another account.
- **Example:**
  ```powershell
  gsudo cache on
  gsudo choco upgrade all -y
  gsudo cache off
  ```

### Chocolatey (`choco`)
- **Rule:** ALWAYS use `gsudo` to elevate `choco` commands.
- **Context:** Chocolatey requires administrator privileges to install, update, or uninstall packages. Running it without elevation will result in permission errors.
- **Usage Example:**
  ```powershell
  # Correct
  gsudo choco install git -y
  gsudo choco upgrade all -y

  # Incorrect (will fail without admin rights)
  choco install git -y
  ```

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
