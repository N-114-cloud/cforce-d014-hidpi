#!/bin/zsh
set -eu
domain="gui/$(/usr/bin/id -u)"
label=local.n114cloud.cforce810
bin="$HOME/Library/Application Support/CFORCE810-Public/CFORCE810"
[[ -x "$bin" ]] || { echo '未找到已安装的程序。'; exit 1; }
/bin/launchctl disable "$domain/$label"
if /bin/launchctl print "$domain/$label" >/dev/null 2>&1; then
  /bin/launchctl bootout "$domain/$label"
fi
echo '已关闭 CFORCE 登录自动启动。'
for i in {1..10}; do
  /bin/sleep 0.6
  if "$bin" --check >/dev/null 2>&1; then
    "$bin" --check
    exit 0
  fi
done
echo '未核对到此前的两屏布局。请在系统设置的显示器页面查看当前模式。'
exit 1
