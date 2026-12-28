# cmds

A personal collection of system-wide CLI commands. Add `~\cmds` to your `PATH` and use these commands from any terminal.

## Prerequisites

- **[PowerShell 7+ (pwsh)](https://learn.microsoft.com/en-us/powershell/scripting/install/installing-powershell-on-windows)** — required. Every command's `.bat` file launches its script with `pwsh`, not Windows PowerShell (`powershell.exe`) or cmd.exe alone.
- **[Git for Windows](https://git-scm.com/download/win)** — optional. Without it, the Claude Code status line just omits the git branch segment; everything else works fine.
- **[Windows Terminal](https://aka.ms/terminal)** — recommended. The status line's clickable folder/VS Code/model/branch links (OSC 8 hyperlinks) need a terminal that supports them; older consoles show the plain text instead.
- **[Claude Code](https://claude.com/claude-code)** — only needed if you want the status line feature; the other commands don't depend on it.

## Setup

Add the `cmds` directory to your system PATH:

```powershell
# Run once in an elevated PowerShell session
$cmdsPath = "$HOME\cmds"
$currentPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($currentPath -notlike "*$cmdsPath*") {
    [Environment]::SetEnvironmentVariable("Path", "$currentPath;$cmdsPath", "User")
}
```

Restart your terminal for the change to take effect.

## Architecture

```
cmds\
├── _run.ps1          # Single entry point for all commands
├── scripts\          # PowerShell implementation for each command
│   ├── _common.ps1   # Shared helpers (colors, hyperlinks, git status, config files); not a command itself
│   ├── _statusline-settings.ps1  # Status line item list and ON/OFF state; not a command itself
│   ├── _prices.ps1   # Cached BTC/ETH/gold/silver prices; not a command itself
│   ├── ls.ps1
│   ├── cdwork.ps1
│   ├── repos.ps1
│   ├── port.ps1
│   ├── openrepo.ps1
│   └── setup.ps1
├── .dotfiles\        # User configuration files
│   ├── .cdwork       # Work directory path(s) for cdwork and repos
│   └── .statusline   # Status line item ON/OFF state (created by claude-statusline-config)
├── ls.bat
├── cdwork.bat
├── repos.bat
├── port.bat
├── openrepo.bat
└── setup.bat
```

Each command is a `.bat` file that delegates to `_run.ps1`, which:
1. Prints the command name in magenta
2. Logs the invocation with a timestamp to `logs\commands.log`
3. Calls the matching script under `scripts\`

To add a new command:
1. Create `scripts\mycommand.ps1`
2. Create `mycommand.bat` using an existing `.bat` as a template

## Note on directory-changing commands in PowerShell

Commands like `cdwork` that change the current directory work in **CMD** but not in PowerShell, because the `.bat` subprocess cannot modify the parent shell's directory. For PowerShell, run `setup` once to add the required wrapper function to your `$PROFILE`:

```powershell
function cdwork { Set-Location (& "$HOME\cmds\scripts\cdwork.ps1") }
```

## Commands

### `ls`

Lists directory contents using `Get-ChildItem`. Allows `ls` to work in CMD.

```
ls [path]
```

### `cdwork`

Changes the current directory to the configured work directory. If more than one is configured, it lists them and asks which one to go to.

```
cdwork
```

Configure the work directory by editing `~\cmds\.dotfiles\.cdwork` — put each full path on its own line. Lines starting with `#` are ignored. With one path, `cdwork` goes straight there. With several, it shows a numbered list; type a number, or press Enter to stay where you are:

```
Work directories
 1. C:/dev/mygithub/
 2. ~/Documents/code
Number to go to (Enter to cancel):
```

Paths support `~` shorthand for your home directory (e.g. `~\Documents\code`); it's resolved to a full absolute path before use, since `cmd.exe`'s `cd /d` doesn't understand `~` itself.

### `repos`

Lists every git repo under the directories in `~\cmds\.dotfiles\.cdwork`, with its branch, changed files (`*`), and commits ahead of (`↑`) and behind (`↓`) its upstream. A repo with nothing after its branch is clean and in sync. Names are Ctrl+clickable links to the folder.

```
C:/dev/mygithub/
  api      main       *3 ↑1
  website  new-theme  (no upstream)
```

It looks up to three folders deep and doesn't look inside repos it finds. It never fetches, so `↑` and `↓` are as of each repo's last `git fetch`. `(no upstream)` means the branch hasn't been pushed, or its branch on the remote is gone.

### `port`

Shows which program is listening on a TCP port, including its command line, and offers to stop it.

```
port 3000
```

It won't offer to stop Windows itself, or the processes that forward ports for Docker and WSL, since that would take down more than the one program. Stopping a program that runs as administrator needs an administrator terminal.

### `openrepo`

Opens the current repo's GitHub page in your default browser, at the current branch. If that branch isn't on GitHub yet, it opens the repo's main page. Only works when the `origin` remote is on github.com.

```
openrepo
```

### `setup`

Adds PowerShell wrapper functions for directory-changing commands (currently just `cdwork`) to your `$PROFILE`, creating the profile file if it doesn't exist yet. Safe to run repeatedly; it skips any wrapper already present.

```
setup
```

### `cmds`

Lists every available command in a table: its name (Ctrl+click to open that command's script), its description (from the `# DESCRIPTION:` line in its script), and — for a command like `cdwork` that reads a `.dotfiles\.<name>` file — the value it's currently configured to (the first one, plus a count such as `(+2 more)`, if there are several). Any command following that `.dotfiles\.<name>` convention picks up this column automatically, with no changes needed to `cmds.ps1` itself.

```
cmds
```

## Claude Code plugins

This repo also publishes a Claude Code plugin marketplace — see
[`plugins/README.md`](plugins/README.md) for installation and the
`notifywhen` command family (background condition watcher with a windowed
chime notification).

## Claude Code status line

![Status line example](images/statusline-example.png)

`scripts\claude-statusline.ps1` renders a Claude Code status line showing the session's launch directory, active model, effort level (`🧠 high effort`), git branch, context window usage, 5-hour/7-day rate-limit usage, lines added/removed this session (`✏️ +120 -34`, green/red), and current date/time, plus optional live BTC/ETH and gold/silver prices. The model, context, lines, and rate-limit fields only appear once Claude Code has sent that data (they're absent on the very first render of a session), the effort level only appears for models that support it, and the rate-limit fields only appear at all for Pro/Max subscribers. The folder shown is `workspace.project_dir` (where the session was launched from), not `workspace.current_dir` (the live working directory) — so it stays put even after Claude `cd`s elsewhere internally; the git branch still reflects wherever the session currently is. A `%USERPROFILE%` prefix on the shown folder is collapsed to `~` (e.g. `C:\Users\you\cmds` → `~\cmds`). The folder is also an OSC 8 hyperlink to a `file://` URI, so Ctrl+click (Cmd+click on macOS) opens it in File Explorer on terminals that support clickable links, such as Windows Terminal. Next to it, the `💻 VS Code` link opens the same folder in VS Code through a `vscode://file/` URI (see below for skipping Windows Terminal's confirmation prompt). The model name links to that model's page on platform.claude.com, and the git branch links to that branch on github.com (only when the repo's `origin` remote is a GitHub URL). After the branch name come the number of changed files (including untracked ones) and the commits ahead of/behind the upstream as of the last fetch (e.g. `🌿 master *3 ↑1 ↓2`); parts that are zero are left out. This runs `git status` on every refresh, so turn off "Git changes and ahead/behind" if that's slow in a very large repo. The context, 5-hour (session), and 7-day (weekly) usage percentages are green below 50%, yellow from 50%, and red from 80%. The 5-hour and 7-day items also show the time left until the limit resets (e.g. `⏳ 82% 5h (1h12m)`). The context segment's icon fills in from an empty circle (○) to a full one (●) as usage climbs toward 100%.

Run `claude-statusline-config` to see every status line item with its current state (ON/OFF) and toggle any of them by number. The choices are saved to `.dotfiles\.statusline` (`key=on|off` lines) and take effect on the next status line refresh. Items without a saved entry default to ON, except the price items and the optional "Rounded border" (see below).

Turning on "Rounded border" draws a rounded box (`╭╮╰╯`) around the whole status line, with the column separators drawn as `│` and joined to its top and bottom edges (`┬┴`). The border takes 4 columns, so the layout wraps a little sooner to make room for it.

The price items (BTC/ETH and gold/silver) are OFF by default. When enabled, prices come from Yahoo Finance's keyless chart endpoint (gold and silver are front-month futures, not spot). The status line never waits on the network: it reads a cache at `%TEMP%\_statusline_prices.json` (prices plus `fetchedAt` and `attemptedAt` Unix timestamps) and, when the last attempt is more than 5 minutes old, starts a hidden background refresh. The cache and a lock file (`%TEMP%\_statusline_prices.lock`) are shared by every Claude Code session, so any number of open sessions make at most one round of Yahoo Finance requests per 5 minutes; renders in between, including the status line's frequent refreshes, just read the cache. A segment appears once its prices have been fetched at least once. A failed fetch keeps the last known values and is retried after the next 5 minutes, not on every render.

When the segments don't fit on one line, the status line wraps into an aligned grid, trying layouts in this order and using the first that fits: (1) related items stacked into columns (dir over clock, the VS Code link over context, model over effort level, branch over lines changed, 5h over 7d, BTC/ETH over gold/silver), which gives two rows when everything is enabled; (2) the same stacks, with items whose partner is missing paired up to save width; (3) a plain row-by-row grid of three or more rows, using the fewest that fit. Each column is padded to its widest cell so the `|` separators line up across rows. Items that are toggled off or have no data are skipped, and the stacks are defined in `scripts\_statusline-settings.ps1`. The width comes from the `COLUMNS` environment variable Claude Code sets before running the script, minus a 4-column margin because the status line area is slightly narrower than `COLUMNS` reports (each line the script writes renders as its own status-line row).

To enable it, add this to `~\.claude\settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "pwsh -NoProfile -File C:/Users/<you>/cmds/scripts/claude-statusline.ps1",
    "refreshInterval": 15
  }
}
```

Fully quit and relaunch `claude` afterward — the `statusLine` setting is only read at startup.

**Windows gotchas:**

- Windows Terminal asks for confirmation before opening links that aren't `http`, `https`, or `file`, which includes the VS Code link. To skip the prompt, add `"safeUriSchemes": ["vscode"]` at the top level of Windows Terminal's `settings.json`.
- Claude Code runs `statusLine` commands through Git Bash when it's installed, and Git Bash treats unquoted backslashes as escape characters. A `command` path written with backslashes (e.g. `C:\Users\...\claude-statusline.bat`) gets silently mangled and the status line never appears, with no visible error. Always use forward slashes in the `command` path, as shown above.
- When `pwsh -File` is invoked from a Git Bash pipe (as Claude Code does here), `[Console]::In.ReadToEnd()` does not see the piped JSON even though the pipe is real — it silently reads empty. The script reads stdin via the `$input` pipeline variable instead, which works in both this piped scenario and when the script is run standalone by hand.
