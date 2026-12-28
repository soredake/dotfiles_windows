# Install PowerShell modules
# https://github.com/ralish/PSDotFiles
# https://github.com/RaphGL/tuckr https://github.com/RaphGL/Tuckr/issues/92
Set-PSRepository -Name 'PSGallery' -InstallationPolicy Trusted
# https://github.com/dahlbyk/posh-git/issues/891
Install-Module -Name posh-git

# Installing my scoop and packages from it
irm get.scoop.sh | iex
'extras', 'games', 'versions' | % { scoop bucket add $_ }
scoop bucket add bash "https://github.com/scillidan/scoop-bash"
scoop bucket add scillidan_scoop-bash "https://github.com/scillidan/scoop-bash"
scoop bucket add torokoshka-scoop "https://github.com/soredake/torokoshka-scoop"
# FFmpeg: workaround for https://github.com/microsoft/winget-cli/issues/3601 https://stackoverflow.com/questions/34491244/environment-variable-is-too-large-on-windows-10
scoop install refrenv bray-terminal syncthingtray windows-maintenance-tool magpie-ai-latest magpie-ai-cli-latest
scoop hold syncthingtray

# Developer Mode is needed to create symlinks without admin rights
# NOTE: https://github.com/microsoft/winget-cli/issues/3601 https://github.com/microsoft/winget-cli/issues/361
gsudo reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock" /t REG_DWORD /f /v "AllowDevelopmentWithoutDevLicense" /d "1"

# Enable gsudo caching
gsudo config CacheMode Auto

# Installing software
# TODO: winget is not installing fonts to $env:LOCALAPPDATA\Microsoft\Windows\Fonts, report
# https://github.com/microsoft/winget-cli/pull/6619
#winget source add --name winget-extras --type Microsoft.PreIndexed.Package --arg "https://winget.tplant.com.au/cache"
#winget install --force -h hack-nerd-font
winget install --no-upgrade -h --accept-package-agreements --accept-source-agreements --exact office WingetPathUpdater gsudo Stacher.Stacher yt-dlp-nightly Microsoft.Coreutils StefanSundin.Superf4 ente-auth openhashtab ayugram BillStewart.SyncthingWindowsSetup LocalSend.LocalSend topgrade-rs.topgrade uv telegram BitSum.ProcessLasso lycheeverse.lychee yt-dlp.FFmpeg itch.io taiga nomacs.nomacs dupeguru file-converter openrgb google-play-games unifiedremote sandboxie-classic Mozilla.Firefox NTKERNEL.WireSockVPNClient Chocolatey.Chocolatey steam AppWork.JDownloader google-drive Alibaba.Qwen OpenJS.NodeJS.LTS gog Ollama.Ollama OpenChamber.OpenChamber Google.Antigravity copilot wiztree eaapp protonvpn msedgeredirect afterburner rivatuner bcuninstaller everything shixinhuang99.Czkawka.Tauri.FFmpeg MoonshotAI.Kimi BurntSushi.ripgrep.MSVC sharkdp.fd MiniMax.MiniMaxCode RamenSoftware.Windhawk ente-photos quickshare opencode-desktop Anysphere.Cursor PowerSoftware.AnyBurn shinchiro.mpv Xanashi.Icaros ZhipuAI.ZCode HermannSchinagl.LinkShellExtension parsec codex volumelock syncplay warp DeepSeek.DeepSeekHarnessDesktop Stretchly.Stretchly gh PSerban93.Achievements qBittorrent.qBittorrent Anomaly.OpenCode Anomaly.OpenCode.Desktop vscode xp8k0hkjfrxgck 9nmqc2ssjx24 9n8g7tscl18r 9pm9dfqrdh3f xpfftq032ptphf 9p6k58ths811 9PPPSM6Q21Q6 xpfm11z0w10r7g xp8jrf5sxv03zm xpdp2qw12dfsfk xpdccppsk2xpqw xpdnx7g06blh2g 9nvjqjbdkn97 9nc73mjwhsww xpdc2rh70k22mn 9p8ltpgcbzxd 9plm9xgg6vks 9pmz94127m4g xpfm5p5kdwf0jp xp89dcgq3k6vld 9p4clt2rj1rs 9pc2t04g3v9c 9p78l5zxh06d 9PJSDV0VPK04

# https://github.com/SimoneAvogadro/android-reverse-engineering-skill
winget install --no-upgrade -h --accept-package-agreements --accept-source-agreements --exact EclipseAdoptium.Temurin.27.JDK Skylot.jadx

# https://rea.tools/get-started/#agent
npx rea-agents@latest setup --all-detected --yes # TODO: still asks for a confirmation

# Interactive tor browser installation
# NOTE: install silently when https://gitlab.torproject.org/tpo/applications/tor-browser-build/-/issues/41138 is implemented
# TODO: implement this
winget install --no-upgrade --interactive --accept-package-agreements --accept-source-agreements --exact TorProject.TorBrowser

# https://github.com/SpotX-Official/SpotX
iex "& { $(iwr -useb 'https://raw.githubusercontent.com/SpotX-Official/SpotX/refs/heads/main/run.ps1') } -confirm_spoti_recomended_over -confirm_uninstall_ms_spoti -new_theme -topsearchbar -newFullscreenMode -podcasts_on -block_update_on -cache_limit 5000 -defender_exclusions_off"

# Chocolatey stuff
# https://github.com/shinchiro/mpv-winbuild-cmake/issues/317
# https://github.com/shinchiro/mpv-winbuild-cmake/issues/793
# Moved to winget's shinchiro.mpv
# gsudo choco install -y mpvio.install
gsudo choco install -y rustdesk.install

# gh extensions
gh extension install seachicken/gh-poi

# Install skills
.\skills.ps1

# Local models
# https://github.com/Helweg/open-codebase-index/blob/main/docs/configuration.md#choosing-an-ollama-embedding-model
ollama pull nomic-embed-text
ollama pull qwen3-embedding:0.6b

# https://opencode.ai/product/browse
& ([ScriptBlock]::Create((irm "https://opencode.ai/browse/install.ps1"))) --agent none # TODO: it's interactive
~/.local/bin/browse install -a opencode claude claude-desktop cursor codex vscode antigravity dsh copilot grok

# https://github.com/Dicklesworthstone/destructive_command_guard/blob/main/docs/windows.md#verified-release-installation
. .\dcg.ps1
winget install jedisct1.minisign # TODO: (install cosign for stronger authenticity checks)
Install-DcgRelease -Mode Easy
refrenv.ps1
dcg install
dcg install --opencode
dcg install --agy
dcg install --grok

# Installing Hack font
# https://github.com/microsoft/winget-pkgs/issues/17547
# NOTE: win+r `conhost cmd`
oh-my-posh font install hack

# Installing python tools packages
'shiradl', 'dploy' | % { uv tool install --managed-python $_ }
# https://github.com/iamkroot/trakt-scrobbler/issues/354
# uv tool install --managed-python --prerelease allow trakt-scrobbler
uv tool install --managed-python 'git+https://github.com/soredake/trakt-scrobbler@fix/mpv-retry-logic'

# Add uv bin dir to PATH
# https://github.com/PowerShell/PowerShell/issues/28458
uv tool update-shell

# Refreshing PATH env
# . "$HOME/refrenv.ps1"
refrenv.ps1

# Dotfiles preparations
# https://github.com/microsoft/terminal/issues/2933 https://github.com/microsoft/terminal/issues/14730 https://github.com/microsoft/terminal/issues/17455
Remove-Item -Path $env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json; New-Item -ItemType SymbolicLink -Path $env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json -Target $HOME\git\dotfiles_windows\dotfiles\AppData\Local\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json
# https://github.com/microsoft/intelligent-terminal
Remove-Item -Path $env:LOCALAPPDATA\Packages\Microsoft.IntelligentTerminal_8wekyb3d8bbwe\LocalState\settings.json; New-Item -ItemType SymbolicLink -Path $env:LOCALAPPDATA\Packages\Microsoft.IntelligentTerminal_8wekyb3d8bbwe\LocalState\settings.json -Target $HOME\git\dotfiles_windows\dotfiles\AppData\Local\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json
# Linking dotfiles
gsudo dploy stow --no-folding $HOME\git\dotfiles_windows\dotfiles $HOME

# mpv plugins installation
curl -L --create-dirs --remote-name-all --output-dir $env:APPDATA\mpv\scripts "https://codeberg.org/jouni/mpv_sponsorblock_minimal/raw/branch/master/sponsorblock_minimal.lua" "https://raw.githubusercontent.com/zenwarr/mpv-config/master/scripts/russian-layout-bindings.lua" "https://github.com/CogentRedTester/mpv-sub-select/raw/master/sub-select.lua"

# Misc
trakts autostart enable

# Set static IP
$env:currentNetworkInterfaceIndex = (Get-NetRoute | Where-Object { $_.DestinationPrefix -eq "0.0.0.0/0" -and $_.NextHop -like "192.168*" } | Get-NetAdapter | Where-Object { $_.Status -eq "Up" }).InterfaceIndex
gsudo {
  # https://stackoverflow.com/a/53991926
  New-NetIPAddress -InterfaceIndex $env:currentNetworkInterfaceIndex -IPAddress 192.168.0.145 -AddressFamily IPv4 -PrefixLength 24 -DefaultGateway 192.168.0.1
  Get-NetAdapter -Physical | Get-NetIPInterface -AddressFamily IPv4 | Set-DnsClientServerAddress -ServerAddresses 1.1.1.1, 1.0.0.1
}

# https://remontka.pro/wake-timers-windows/
# https://www.elevenforum.com/t/enable-or-disable-to-allow-wake-timers-in-windows-11.7010/
powercfg /SETDCVALUEINDEX SCHEME_CURRENT 238c9fa8-0aad-41ed-83f4-97be242c8f20 bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d 0
powercfg /SETACVALUEINDEX SCHEME_CURRENT 238c9fa8-0aad-41ed-83f4-97be242c8f20 bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d 0

# Various settings & tasks
gsudo {
  # Disable hypervisor boot
  # https://stackoverflow.com/a/35812945
  # https://github.com/microsoft/WSL/issues/9695
  # https://bytejams.com/help/hvci.html
  # https://learn.microsoft.com/en-us/windows/security/hardware-security/enable-virtualization-based-protection-of-code-integrity?tabs=security
  # https://learn.microsoft.com/en-us/windows/deployment/windows-autopatch/manage/windows-autopatch-hotpatch-updates
  bcdedit /set hypervisorlaunchtype off

  # Upgrade everything with topgrade task
  Unregister-ScheduledTask -TaskName "Upgrade everything" -Confirm:$false
  Register-ScheduledTask -Principal (New-ScheduledTaskPrincipal -UserID "$env:USERDOMAIN\$env:USERNAME" -RunLevel Highest) -Action (New-ScheduledTaskAction -Execute (where.exe /R "$env:LOCALAPPDATA\Microsoft\WindowsApps" pwsh.exe)[0] -Argument "-WindowStyle Minimized $HOME\git\dotfiles_windows\scripts\upgrade-all.ps1") -TaskName "Upgrade everything" -Settings (New-ScheduledTaskSettingsSet -StartWhenAvailable -RunOnlyIfNetworkAvailable) -Trigger (New-ScheduledTaskTrigger -Weekly -DaysOfWeek Friday -At 12:00)
}

# Backup settings (Process Lasso, Magpie, opencode, OpenChamber) task
Unregister-ScheduledTask -TaskName "Backup settings" -Confirm:$false
Register-ScheduledTask -Principal (New-ScheduledTaskPrincipal -UserID "$env:USERDOMAIN\$env:USERNAME") -Action (New-ScheduledTaskAction -Execute (where.exe /R "$env:LOCALAPPDATA\Microsoft\WindowsApps" pwsh.exe)[0] -Argument "-WindowStyle Minimized $HOME\git\dotfiles_windows\scripts\backup-settings.ps1") -TaskName "Backup settings" -Settings (New-ScheduledTaskSettingsSet -StartWhenAvailable) -Trigger (New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 12:00)

# https://github.com/Jorman/Scripts?tab=readme-ov-file#addqbittorrenttrackerssh
# https://github.com/Jorman/Scripts/blob/master/AddqBittorrentTrackers/AddqBittorrentTrackers.sh.readme.md
git clone "https://github.com/Jorman/Scripts" "$HOME/git/Jorman-Scripts"
New-Item -ItemType Directory -Force -Path "$HOME/.local/bin" | Out-Null
(Get-Content "$HOME/git/Jorman-Scripts/AddqBittorrentTrackers/AddqBittorrentTrackers.py" -Raw) `
  -replace 'qbt_host\s*=.*', 'qbt_host = "http://127.0.0.1"' `
  -replace 'qbt_port\s*=.*', 'qbt_port = "8080"' `
  -replace 'qbt_username\s*=.*', 'qbt_username = "admin"' `
  -replace 'qbt_password\s*=.*', 'qbt_password = "adminadmin"' | Set-Content "$HOME/.local/bin/AddqBittorrentTrackers.py"

# Temp cleanup task
Remove-Item -Path "$HOME\Downloads\Sophia*" -Recurse -Force
gsudo powershell {
  iwr script.sophia.team -useb | iex
  . ~\Downloads\Sophia*\Import-TabCompletion.ps1
  Sophia -Functions "TempTask -Register"
}

# https://github.com/rtk-ai/rtk
# TODO: asks about telemetry
winget install --no-upgrade -h --accept-package-agreements --accept-source-agreements --exact rtk-ai.rtk
rtk telemetry enable
rtk init --agent kimi --auto-patch
rtk init --global --agent antigravity --auto-patch
rtk init --global --agent claude --auto-patch
rtk init --global --codex --auto-patch
rtk init --global --copilot --auto-patch
rtk init --global --gemini --auto-patch
rtk init --global --opencode --auto-patch

# https://github.com/iHildy/opencode-synced
opencode plugin add opencode-synced

# https://github.com/mksglu/context-mode
opencode plugin add context-mode

# https://github.com/Helweg/open-codebase-index#quick-start-with-opencode
opencode plugin add open-codebase-index

# https://github.com/ranxianglei/billion-context
npm install --global billion-context
bili plugin install claude
bili plugin install codex
bili plugin install dsh
bili plugin install kimi
bili plugin install opencode --with-mcp

# Sync AGENTS.md after dotfiles checkout
.\dotfiles\sync-agents.ps1 -ToConfig

# 
gh auth setup-git
