trakts stop
# 'powershell' 'node' 'scoop' 'chocolatey' moved to unigetui
# uv/pipx: https://github.com/Devolutions/UniGetUI/issues/1301 https://github.com/Devolutions/UniGetUI/issues/3696
topgrade --no-ask-retry --cleanup --yes --only 'uv' 'ollama' 'github_cli_skills'
# uv tool upgrade --all
trakts start --restart

# Clean 0install cache, it is not cleared automatically and can grow significantly over time
# https://docs.0install.net/details/cache/#windows
# TODO: add to topgrade?
0install update-all --clean

# https://github.com/Dicklesworthstone/destructive_command_guard
dcg update --verify
