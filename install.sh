#!/bin/bash
# Установить модуль поверх штатного snd-hda-codec-conexant.
# Запускать от root:  sudo ./install.sh
set -euo pipefail

DIR=$(cd "$(dirname "$0")" && pwd)
KVER=$(uname -r)
TARGET="/usr/lib/modules/$KVER/updates/snd-hda-codec-conexant.ko"

if [ "$(id -u)" -ne 0 ]; then
	echo "Запустите от root:  sudo $0" >&2
	exit 1
fi

# если модуль собран не под текущее ядро — пересобрать на месте
vm=$(modinfo -F vermagic "$DIR/snd-hda-codec-conexant.ko" 2>/dev/null || true)
case "$vm" in
	"$KVER "*) ;;
	*) echo "Модуль собран под другое ядро ($vm) — пересобираю..."
	   make -C "$DIR" KDIR="/lib/modules/$KVER/build" ;;
esac

install -Dm644 "$DIR/snd-hda-codec-conexant.ko" "$TARGET"
depmod -a

# файлы сборки остались root-овыми — вернуть пользователю
if [ -n "${SUDO_UID:-}" ]; then
	chown -R "$SUDO_UID:$SUDO_GID" "$DIR" 2>/dev/null || true
fi

echo
echo "Установлено : $TARGET"
echo "Проверка    : modinfo snd-hda-codec-conexant | grep filename"
echo "Дальше      : перезагрузка (sudo reboot), затем dmesg | grep HKD-WXX"
