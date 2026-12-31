# Installing software
# TODO: winget is not installing fonts to $env:LOCALAPPDATA\Microsoft\Windows\Fonts, report
# https://github.com/microsoft/winget-cli/pull/6619
#winget source add --name winget-extras --type Microsoft.PreIndexed.Package --arg "https://winget.tplant.com.au/cache"
#winget install --force -h hack-nerd-font
# Keep one package ID per line so additions and removals stay reviewable.
$packages = @(
  'office'
  'WingetPathUpdater'
  'gsudo'
  'Stacher.Stacher'
  'yt-dlp-nightly'
  'Microsoft.Coreutils'
  'StefanSundin.Superf4'
  'ente-auth'
  'openhashtab'
  'ayugram'
  'BillStewart.SyncthingWindowsSetup'
  'LocalSend.LocalSend'
  'topgrade-rs.topgrade'
  'uv'
  'telegram'
  'BitSum.ProcessLasso'
  'lycheeverse.lychee'
  'yt-dlp.FFmpeg'
  'itch.io'
  'taiga'
  'nomacs.nomacs'
  'dupeguru'
  'file-converter'
  'openrgb'
  'google-play-games'
  'unifiedremote'
  'sandboxie-classic'
  'Mozilla.Firefox'
  'NTKERNEL.WireSockVPNClient'
  'Chocolatey.Chocolatey'
  'steam'
  'AppWork.JDownloader'
  'google-drive'
  'Alibaba.Qwen'
  'OpenJS.NodeJS.LTS'
  'gog'
  'Ollama.Ollama'
  'OpenChamber.OpenChamber'
  'Google.Antigravity'
  'copilot'
  'wiztree'
  'eaapp'
  'protonvpn'
  'msedgeredirect'
  'afterburner'
  'rivatuner'
  'bcuninstaller'
  'everything'
  'shixinhuang99.Czkawka.Tauri.FFmpeg'
  'MoonshotAI.Kimi'
  'BurntSushi.ripgrep.MSVC'
  'sharkdp.fd'
  'MiniMax.MiniMaxCode'
  'RamenSoftware.Windhawk'
  'ente-photos'
  'quickshare'
  'opencode-desktop'
  'Anysphere.Cursor'
  'Anthropic.ClaudeCode' # Claude Code
  'KiloCode.Kilo' # Kilo
  'PowerSoftware.AnyBurn'
  'shinchiro.mpv'
  'Xanashi.Icaros'
  'ZhipuAI.ZCode'
  'HermannSchinagl.LinkShellExtension'
  'parsec'
  'codex'
  'volumelock'
  'syncplay'
  'warp'
  'DeepSeek.DeepSeekHarnessDesktop'
  'Stretchly.Stretchly'
  'gh'
  'Tencent.WorkBuddy.Global'
  'PSerban93.Achievements'
  'qBittorrent.qBittorrent'
  'Anomaly.OpenCode'
  'Anomaly.OpenCode.Desktop'
  'vscode'
  'xp8k0hkjfrxgck' # oh-my-posh
  '9nmqc2ssjx24' # Intelligent Terminal
  '9n8g7tscl18r' # NanaZip
  '9pm9dfqrdh3f' # Armoury Crate
  'xpfftq032ptphf' # UniGetUI
  '9p6k58ths811' # Claude
  '9PPPSM6Q21Q6' # Llama App
  'xpfm11z0w10r7g' # Plex Media Server
  'xp8jrf5sxv03zm' # Ready For Assistant
  'xpdp2qw12dfsfk' # Ubisoft Connect - PC
  'xpdccppsk2xpqw' # TeraCopy
  'xpdnx7g06blh2g' # DeepL Translate
  '9nvjqjbdkn97' # Dolby Digital Plus decoder for PC OEMs
  '9nc73mjwhsww' # SyncFolder
  'xpdc2rh70k22mn' # Discord
  '9p8ltpgcbzxd' # Wintoys
  '9plm9xgg6vks' # ChatGPT
  '9pmz94127m4g' # FBReader
  'xpfm5p5kdwf0jp' # Viber
  'xp89dcgq3k6vld' # Microsoft PowerToys
  '9p4clt2rj1rs' # MusicBee
  '9pc2t04g3v9c' # Currency Converter for Command Palette
  '9p78l5zxh06d' # Achievements Overlay by JokerVerse
  '9PJSDV0VPK04' # Bitwarden Password Manager
)

winget install --no-upgrade -h --accept-package-agreements --accept-source-agreements --exact @packages
