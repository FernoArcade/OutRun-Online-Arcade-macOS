#!/bin/bash
set -euo pipefail
umask 077
resources="$(cd "$(dirname "$0")" && pwd)"
cd "$1"
shift
echo "== Preparing build files"
/usr/bin/tar -xzf "$resources/source.tar.gz"
if [[ $# == 0 && ! -s private/assets/default.xex ]]; then echo "Choose game files to start again."; exit 1; fi
exec /bin/bash Build-Mac.command "$@"
