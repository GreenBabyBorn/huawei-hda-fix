#!/bin/bash
# Ручная проверка верб-последовательностей фикса Huawei MateBook 14s (HKD-WXX).
# Работает на пользователе (нужен доступ к /dev/snd/hwC0D0, группа audio).
#
# Использование:
#   ./test-verbs.sh              # показать текущее состояние регистров
#   ./test-verbs.sh speakers     # переключить на динамики (включить звук!)
#   ./test-verbs.sh headphones   # переключить на гарнитуру (вставить гарнитуру!)
#
# Пока звук играет (любой плеер/ютуб), запустите нужный режим и слушайте,
# откуда идёт звук. Состояние переживает до перезагрузки/переинициализации
# кодека — после проверки просто перезагрузитесь или оставьте как есть.
set -u

D=${HDA_DEV:-/dev/snd/hwC0D0}
GPIO_BIT=0x2   # GPIO1 — усилитель гарнитуры

die() { echo "Ошибка: $*" >&2; exit 1; }
command -v hda-verb >/dev/null || die "hda-verb не найден (пакет alsa-utils)"
[ -e "$D" ] || die "нет устройства $D"

# hda-verb <nid> <verb> [param] -> возвращает последнее значение из вывода
vget() {
	local out
	out=$(hda-verb "$D" "$1" "$2" 0 2>&1) || die "hda-verb $1 $2: $out"
	local hex
	hex=$(printf '%s\n' "$out" | grep -oiE '0x[0-9a-f]+' | tail -n1)
	if [ -n "$hex" ]; then
		printf '%s\n' "$hex"
	else
		printf '%s\n' "$out" | grep -oE '[0-9]+' | tail -n1
	fi
}

vset() {
	hda-verb "$D" "$1" "$2" "$3" >/dev/null 2>&1 || die "hda-verb $1 $2 $3"
}

# GPIO read-modify-write, чтобы не трогать чужие биты
gpio() { # $1 = spk (гарнитура выкл) | hp (гарнитура вкл)
	local mask dir data
	mask=$(vget 0x01 GET_GPIO_MASK)
	dir=$(vget 0x01 GET_GPIO_DIRECTION)
	data=$(vget 0x01 GET_GPIO_DATA)
	mask=$(( mask | GPIO_BIT ))
	dir=$(( dir | GPIO_BIT ))
	if [ "$1" = hp ]; then
		data=$(( data & ~GPIO_BIT ))
	else
		data=$(( data | GPIO_BIT ))
	fi
	vset 0x01 SET_GPIO_MASK "$(printf '0x%x' "$mask")"
	vset 0x01 SET_GPIO_DIRECTION "$(printf '0x%x' "$dir")"
	vset 0x01 SET_GPIO_DATA "$(printf '0x%x' "$data")"
}

case "${1:-status}" in
	speakers)
		vset 0x16 SET_CONNECT_SEL 0x1     # HP-пин <- динамиковый DAC
		vset 0x17 SET_EAPD_BTLENABLE 0x2 # включить EAPD динамика
		gpio spk                         # выкл. усилитель гарнитуры
		echo "Применено: динамики (ConnSelect=1, EAPD спикера=on, GPIO1=1)"
		;;
	headphones)
		vset 0x16 SET_CONNECT_SEL 0x0     # HP-пин <- DAC гарнитуры
		vset 0x17 SET_EAPD_BTLENABLE 0x0 # выключить EAPD динамика
		gpio hp                          # вкл. усилитель гарнитуры
		echo "Применено: гарнитура (ConnSelect=0, EAPD спикера=off, GPIO1=0)"
		;;
	status)
		sense=$(vget 0x16 GET_PIN_SENSE)
		if [ $(( sense & 0x80000000 )) -ne 0 ]; then
			jack="гарнитура ВСТАВЛЕНА"
		else
			jack="гарнитуры нет"
		fi
		echo "ConnSelect 0x16 : $(vget 0x16 GET_CONNECT_SEL)  (0=гарнитура, 1=динамики)"
		echo "EAPD      0x17 : $(vget 0x17 GET_EAPD_BTLENABLE)"
		echo "GPIO mask      : $(vget 0x01 GET_GPIO_MASK)"
		echo "GPIO direction : $(vget 0x01 GET_GPIO_DIRECTION)"
		echo "GPIO data      : $(vget 0x01 GET_GPIO_DATA)  (бит1: 1=динамики, 0=гарнитура)"
		echo "Pin sense 0x16 : $sense  ($jack)"
		;;
	*)
		echo "Использование: $0 [status|speakers|headphones]" >&2
		exit 1
		;;
esac
