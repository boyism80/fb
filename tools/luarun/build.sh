#!/bin/bash
set -e

output=$(realpath -m "$1")
cd "$(dirname "$0")"
sources=$(grep -oE 'crew\\[a-z]+\.cpp' build.bat | sed 's|.*\\|../../server/bot/src/crew/|')
g++ -O2 -std=c++20 -static -I ../../include luarun.cpp $sources -o "$output" -llua -ljsoncpp -ldl -lm -pthread
