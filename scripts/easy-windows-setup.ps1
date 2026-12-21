# winget installation
# https://github.com/asheroto/winget-install
irm winget.pro | iex # TODO: requires admin
winget install -h gsudo

# Microsoft Store installation
wsreset.exe -i

# Windows 10
Remove-Item -Path "$HOME\Downloads\Sophia*" -Recurse -Force
gsudo powershell {
  iwr script.sophia.team -useb | iex
  . ~\Downloads\Sophia*\Import-TabCompletion.ps1
  Sophia -Functions "CreateRestorePoint", "WindowsTips -Disable", "WhatsNewInWindows -Disable", "Win32LongPathsSupport -Enable", "UpdateMicrosoftProducts -Enable", "ReservedStorage -Enable", "ThumbnailCacheRemoval -Disable", "SaveRestartableApps -Enable", "Install-VCRedist", "Install-DotNetRuntimes -Runtimes NET8, NET9, NET10", "Install-HEVC", "BackgroundUWPApps -Disable", "XboxGameBar -Disable", "BingSearch -Disable", "TempTask -Register"
}

# Installing software
winget install --no-upgrade -h --accept-package-agreements --accept-source-agreements --exact nomacs.nomacs BitSum.ProcessLasso Google.Chrome Notepad++.Notepad++ Discord.Discord LocalSend.LocalSend Telegram.TelegramDesktop qBittorrent.qBittorrent Cloudflare.Warp XPFM5P5KDWF0JP Rakuten.Viber Xanashi.Icaros 9N8G7TSCL18R office 9PMZ94127M4G 9PMZ94127M4G

winget install --no-upgrade --interactive --accept-package-agreements --accept-source-agreements --exact CodecGuide.K-LiteCodecPack.Standard

# https://github.com/SpotX-Official/SpotX
iex "& { $(iwr -useb 'https://raw.githubusercontent.com/SpotX-Official/SpotX/refs/heads/main/run.ps1') } -confirm_spoti_recomended_over -confirm_uninstall_ms_spoti -new_theme -topsearchbar -newFullscreenMode -podcasts_on -block_update_on -cache_limit 5000 -defender_exclusions_off"

# Windows Search (indexing)
Stop-Service -Name WSearch -Force
Set-Service -Name WSearch -StartupType Disabled

# SysMain (Superfetch / Prefetch)
Stop-Service -Name SysMain -Force
Set-Service -Name SysMain -StartupType Disabled

# Reclaim disk space from the old index
Remove-Item "$env:ProgramData\Microsoft\Search\Data\Applications\Windows\Windows.edb" -Force
sudo dd iflag=direct if=/dev/oracleoci/oraclevda of=/dev/null count=1
echo "1" | sudo tee /sys/class/block/`readlink /dev/oracleoci/oraclevda | cut -d'/' -f 2`/device/rescan
