#!/bin/sh
# One-time setup for reading MicroProfiler dumps offline: Roblox's LibMP (MIT, github.com/Roblox/libmp) as its
# single-file Python build, and a venv with its one dependency, wasmtime. Both stay out of git.
set -e
cd "$(dirname "$0")"
mkdir -p .libmp
curl -sL -o .libmp/libmp.zip https://github.com/Roblox/libmp/releases/download/latest/LibMP-Luau-JS-Python-CSharp-Go-Cpp-08102026a.zip
(cd .libmp && unzip -o -q libmp.zip && cp libmp-all-languages/python/LibMP.py . && rm -rf libmp.zip libmp-all-languages)
python3 -m venv .venv
.venv/bin/pip install -q "wasmtime>=20.0.0,<50.0.0"
echo "LibMP ready: $(ls -la .libmp/LibMP.py | awk '{print $5}') bytes"
