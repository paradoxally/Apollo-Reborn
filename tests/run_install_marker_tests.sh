#!/bin/sh

set -eu

# Build the real install-marker source as a macOS Foundation executable and run it.
test_repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
test_build_dir=$(mktemp -d "${TMPDIR:-/tmp}/apollo-install-marker-tests.XXXXXX")
test_binary="$test_build_dir/install_marker_tests"
trap 'rm -f -- "$test_binary"; rmdir -- "$test_build_dir"' EXIT HUP INT TERM

xcrun --sdk macosx clang -fobjc-arc -fblocks -Wall -Wextra -Werror \
    -framework Foundation \
    -include Foundation/Foundation.h \
    -I "$test_repo_root/src" \
    "$test_repo_root/src/ApolloInstallMarker.m" \
    "$test_repo_root/tests/install_marker_tests.m" \
    -o "$test_binary"

"$test_binary"
