#!/bin/zsh
set -eu
cd -- "${0:A:h}"
umask 077
mkdir -p build
/usr/bin/clang -fobjc-arc -Wall -Werror -O2 -c Sources/Virtual.m -o build/Virtual.o
/usr/bin/swiftc -O -parse-as-library -import-objc-header Sources/Virtual.h Sources/*.swift build/Virtual.o -o build/CFORCE810
/usr/bin/codesign --force -s - --identifier local.n114cloud.cforce810 build/CFORCE810
/usr/bin/codesign --verify --strict build/CFORCE810
