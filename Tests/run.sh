#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
test_build_dir=$(mktemp -d)
trap 'rm -rf "$test_build_dir"' EXIT
xcrun swiftc Models/Models.swift Monitors/BluetoothMonitor.swift Tests/RegressionTests.swift -o "$test_build_dir/regression-tests"
"$test_build_dir/regression-tests"
