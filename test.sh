#!/bin/zsh
set -eu
cd -- "${0:A:h}"
umask 077
mkdir -p build
/usr/bin/swiftc -parse-as-library Sources/Model.swift Tests/PolicyTests.swift -o build/PolicyTests
build/PolicyTests
/usr/bin/swiftc -parse-as-library Sources/Model.swift Tests/WakeTests.swift -o build/WakeTests
build/WakeTests
/usr/bin/swiftc -parse-as-library Sources/Model.swift Sources/Wake.swift Tests/WakeNotificationTests.swift -o build/WakeNotificationTests
build/WakeNotificationTests
case "${1:-}" in
  '') ;;
  --signals)
    /usr/bin/swiftc -O -parse-as-library Sources/Model.swift Sources/Screens.swift Tests/SignalReads.swift -o build/SignalReads
    build/SignalReads ;;
  *) echo '用法  zsh test.sh [--signals]' >&2; exit 2 ;;
esac
