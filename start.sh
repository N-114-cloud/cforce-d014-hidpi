#!/bin/zsh
set -eu
domain="gui/$(/usr/bin/id -u)"
label=local.n114cloud.cforce810
bin="$HOME/Library/Application Support/CFORCE810-Public/CFORCE810"
root="${bin:h}"
plist="$HOME/Library/LaunchAgents/$label.plist"
[[ -x "$bin" && -f "$root/$label.plist" ]] || { echo '请先运行 zsh install.sh'; exit 1; }
if [[ -e "$plist" || -L "$plist" ]]; then
  [[ ! -L "$plist" ]] && cmp -s "$root/$label.plist" "$plist" || { echo '登录配置冲突，已停止。'; exit 1; }
else
  "$bin" --check
  /usr/bin/install -m 600 "$root/$label.plist" "$plist"
fi
function cforce_810_is_active {
  local info=$("$bin" --status)
  [[ "$info" == *"12434.53268 mode="*"810x1440 @60.0 pixels 1620x2880 rot=270.0 frame=(2560.0, 0.0, 810.0, 1440.0) mirror=1"* && "$info" == *"CFORCE 810 HiDPI"* ]]
}
/bin/launchctl enable "$domain/$label"
if ! /bin/launchctl print "$domain/$label" >/dev/null 2>&1; then
  /bin/launchctl bootstrap "$domain" "$HOME/Library/LaunchAgents/$label.plist"
else
  /bin/launchctl kickstart "$domain/$label"
fi
echo '已开启 CFORCE 登录自动启动。'
for i in {1..14}; do
  /bin/sleep 0.7
  if cforce_810_is_active; then echo '已确认 CFORCE 副屏 810×1440 HiDPI、60 Hz。';exit 0;fi
done
echo '暂未确认副屏模式。请核对屏幕是否连接以及原有分辨率和方向。'
exit 1
