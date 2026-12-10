# huawei-hda-fix — фикс звука Huawei MateBook 14s (HKD-WXX) на уровне ядра

Проблема (upstream issue thesofproject/linux#3350): динамики молчат, пока не
вставлена гарнитура; со вставленной гарнитурой звук идёт из динамиков.

Причина: на CX11880 (subsystem `152d:1347`, PCI SSID `152d:1346`) маршрут
аналогового выхода определяется не только generic-парсером HDA, а ещё и
регистрами, которые драйвер не выставляет:

- `ConnSelect` пина `0x16` (HP-пин) — от него зависит, к какому DAC подключены
  обе колонки (динамиковый пин `0x17` игнорирует свой ConnSelect и повторяет
  значение пина `0x16`);
- `EAPD/BTL` пина `0x17` — включение/выключение динамика;
- GPIO1 аудио-группы `0x01` — усилитель гарнитуры (1 = выкл, 0 = вкл).

Штатный драйвер `snd-hda-codec-conexant` этого не делает, поэтому состояние
кодека остаётся таким, каким его настроил BIOS.

## Решение

В драйвер добавлен квирк `CXT_FIXUP_HUAWEI_HKD_WXX` (см. `conexant.c`):

- при инициализации кодека (загрузка и resume) читается состояние джека `0x16`
  и применяется соответствующая последовательность верб;
- регистрируется jack-callback на `0x16` — при каждом втычании/вынимании
  гарнитуры последовательность применяется заново;
- квирк матчится и по PCI SSID (`152d:1346`), и по codec SSID (`152d:1347`),
  плюс есть ручной режим `model=hkd-wxx`.

Вербы (взяты из проверенного workaround
<https://github.com/Smoren/huawei-ubuntu-sound-fix>):

| режим     | 0x16 ConnSelect  | 0x17 EAPD | GPIO1 (0x01)      |
| --------- | ---------------- | --------- | ----------------- |
| динамики  | 1 (динамик. DAC) | 2 (on)    | 1 (гарнитура off) |
| гарнитура | 0 (DAC гарнит.)  | 0 (off)   | 0 (гарнитура on)  |

GPIO переписывается read-modify-write, чтобы не трогать остальные биты.

## Файлы

| файл                        | назначение                                           |
| --------------------------- | ---------------------------------------------------- |
| `conexant.c`                | исходник драйвера с квирком (zen v7.3.6-zen1 + патч) |
| `*.h`, `helpers/`           | локальные заголовки/хелперы для out-of-tree сборки   |
| `Kbuild`, `Makefile`        | правила сборки модуля                                |
| `snd-hda-codec-conexant.ko` | уже собранный модуль под `7.3.6-zen1-2-zen`          |
| `test-verbs.sh`             | ручная проверка верб до установки модуля             |
| `rebuild.sh`                | пересборка под текущее ядро (без root)               |
| `install.sh`                | установка модуля + `depmod` (от root)                |
| `dkms.conf`                 | для опциональной установки через DKMS                |

## Установка

### 0. (рекомендуется) проверить вербы руками, без установки модуля

Откройте звук (любой плеер, YouTube) и выполните:

```bash
cd ~/huawei-hda-fix
./test-verbs.sh status        # текущие регистры кодека
./test-verbs.sh speakers      # должен пойти звук из динамиков
./test-verbs.sh headphones    # вставьте гарнитуру — звук должен пойти из неё
```

Если оба режима переключают звук как ожидается — вербы подтверждены на этом
аппарате, и можно ставить модуль. (После перезагрузки состояние сбросится.)

### 1. Установить модуль

```bash
cd ~/huawei-hda-fix
sudo ./install.sh
sudo reboot
```

Модуль кладётся в `/usr/lib/modules/$(uname -r)/updates/`, где имеет приоритет
над штатным `kernel/sound/hda/codecs/snd-hda-codec-conexant.ko.zst`.

### 2. Проверить, что квирк применился

```bash
modinfo snd-hda-codec-conexant | grep filename   # путь должен быть .../updates/...
dmesg | grep -E "HKD-WXX|picked fixup"
# ожидаемо:
#   CX11880: picked fixup ... for PCI SSID 152d:1346
#   CX11880: HKD-WXX: speaker/headphone routing fixup active
```

### 3. Функциональная проверка

1. Без гарнитуры: звук идёт из динамиков.
2. Вставили гарнитуру: звук идёт из гарнитуры, динамики молчат.
3. Вынули гарнитуру: снова динамики.
4. Повторить после suspend/resume (фиксы применяются заново при каждой
   инициализации кодека).

Отладочные сообщения о смене джека:

```bash
sudo dmesg -W | grep HKD-WXX
# подробные события jack (если нужно, dynamic debug):
echo 'file conexant.c +p' | sudo tee /sys/kernel/debug/dynamic_debug/control
sudo dmesg -W | grep HKD-WXX
```

## Откат

```bash
sudo rm /usr/lib/modules/$(uname -r)/updates/snd-hda-codec-conexant.ko
sudo depmod -a
sudo reboot
```

## После обновления ядра

Модуль собран под конкретную версию ядра — после обновления linux-zen
пересоберите и переустановите:

```bash
cd ~/huawei-hda-fix
./rebuild.sh
sudo ./install.sh
sudo reboot
```

### (опционально) DKMS — автоматическая пересборка при обновлении ядра

Команды ниже используйте на свой риск
после того, как ручная установка подтвердит работоспособность фикса.
Если ставите DKMS — сначала удалите модуль из `updates/` (см. «Откат»), чтобы
не было двух копий:

```bash
sudo mkdir -p /usr/src/huawei-hda-fix-1.0
sudo cp -a ~/huawei-hda-fix/{Makefile,Kbuild,dkms.conf,conexant.c,*.h,helpers} \
           /usr/src/huawei-hda-fix-1.0/
sudo dkms add -m huawei-hda-fix -v 1.0
sudo dkms install -m huawei-hda-fix -v 1.0
sudo reboot
```

## Технические детали

- Кодек `0x14f11f86` (CX11880) в `cx_probe()` попадает в ветку `default:` →
  `snd_hda_pick_fixup(codec, cxt5066_fixup_models, cxt5066_fixups, cxt_fixups)`,
  поэтому записи квирка добавлены в `cxt5066_fixups[]`, а сама реализация — в
  `cxt_fixups[]`.
- `HDA_FIXUP_ACT_INIT` вызывается в `cx_init()` **после** `snd_hda_gen_init()`
  и `cx_auto_turn_eapd()`, поэтому применённые вербы не перетираются
  generic-кодом при инициализации.
- Generic больше не переписывает `ConnSelect` пина `0x16` во время работы:
  `snd_hda_activate_path()` вызывается только при инициализации путей и при
  automute, а `Auto-Mute Mode` у этого кодека выключен (`Disabled`);
  `set_pin_eapd()` отключён флагом `own_eapd_ctl = 1`, а vmaster-hook EAPD не
  устанавливается (`dynamic_eapd = 0`, всего 2 EAPD-пина).
- Jack-detection на `0x16` работает: в `/proc/asound/card0/codec#0` видно
  `Unsolicited: tag=02, enabled=1`, generic регистрирует свой callback
  `call_hp_automute` на этом пине — наш callback добавляется в тот же список.
