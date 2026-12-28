#!/bin/zsh
set -eu
umask 077
cd -- "${0:A:h}"
bin="$PWD/build/CFORCE810"
"$bin" --check
echo '副屏即将试用 810×1440 HiDPI。保持约 60 秒后自动恢复，按 Control+C 可提前退出。'
rc=0
"$bin" --preview || rc=$?
for i in {1..12}; do
  /bin/sleep 0.6
  if "$bin" --check 2>/dev/null; then exit "$rc"; fi
done
echo '未确认恢复，请在系统设置中检查显示器排列和分辨率。' >&2
exit 1
