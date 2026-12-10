#!/bin/bash
# Пересобрать модуль под текущее ядро (без root).
set -euo pipefail
DIR=$(cd "$(dirname "$0")" && pwd)
cd "$DIR"
make KDIR="/lib/modules/$(uname -r)/build"
echo
modinfo -F vermagic "$DIR/snd-hda-codec-conexant.ko"
