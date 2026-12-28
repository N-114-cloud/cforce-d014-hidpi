#!/bin/zsh
set -eu
cd -- "${0:A:h}"
umask 077
mkdir -p build
/usr/bin/swiftc -parse-as-library Sources/Model.swift Tests/PolicyTests.swift -o build/PolicyTests
build/PolicyTests
