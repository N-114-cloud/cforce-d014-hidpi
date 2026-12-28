#!/bin/zsh
set -eu
cd -- "${0:A:h}"
label=local.n114cloud.cforce810
root="$HOME/Library/Application Support/CFORCE810-Public"
plist="$HOME/Library/LaunchAgents/$label.plist"
domain="gui/$(id -u)"
[[ ! -L "$root" && -f "$root/$label.plist" && ! -L "$plist" ]] || { echo '未找到安全匹配的安装目录'; exit 1; }
if [[ -f "$plist" ]]; then
  cmp -s "$root/$label.plist" "$plist" || { echo '发现配置变化，已停止'; exit 1; }
  /bin/launchctl disable "$domain/$label"
  if /bin/launchctl print "$domain/$label" >/dev/null 2>&1; then
    /bin/launchctl bootout "$domain/$label"
  fi
  /usr/bin/trash "$plist"
fi
/usr/bin/trash "$root"
echo '已将本次安装的配置和程序移至废纸篓。'
