#!/bin/zsh
# Stage a per-user installation. Nothing runs at login until start.sh is requested.
set -eu
umask 077
cd -- "${0:A:h}"
label=local.n114cloud.cforce810
root="$HOME/Library/Application Support/CFORCE810-Public"
plist="$HOME/Library/LaunchAgents/$label.plist"
if [[ -e "$root" || -L "$root" || -e "$plist" || -L "$plist" ]]; then
  echo '检测到同名文件或已有安装，已停止。若要更新，请先停用并卸载旧版。' >&2
  exit 1
fi
/usr/bin/codesign --verify --strict build/CFORCE810
mkdir -p "$HOME/Library/Application Support" "$HOME/Library/LaunchAgents"
mkdir "$root"
/usr/bin/install -m 700 build/CFORCE810 "$root/CFORCE810"
/usr/bin/install -m 600 LICENSE "$root/LICENSE"
/usr/bin/install -m 700 start.sh "$root/启用副屏.command"
/usr/bin/install -m 700 stop.sh "$root/停用副屏.command"
/usr/bin/python3 -I -B - "$root" "$label" <<'PY'
from pathlib import Path
import sys, plistlib
root, label = Path(sys.argv[1]), sys.argv[2]
cfg = dict(Label=label, ProgramArguments=[str(root/"CFORCE810"),"--serve"],
           RunAtLoad=True, LimitLoadToSessionType="Aqua", ExitTimeOut=6,
           ProcessType="Background", StandardOutPath=str(root/"service.log"),
           StandardErrorPath=str(root/"errors.log"))
with (root/(label+".plist")).open("xb") as f:
    plistlib.dump(cfg, f)
PY
/usr/bin/plutil -lint "$root/$label.plist"
echo '已放入当前账户的应用程序支持目录。尚未启动。确认后可运行 zsh start.sh。'
