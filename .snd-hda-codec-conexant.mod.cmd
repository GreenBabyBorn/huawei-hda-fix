savedcmd_snd-hda-codec-conexant.mod := printf '%s\n'   conexant.o | awk '!x[$$0]++ { print("./"$$0) }' > snd-hda-codec-conexant.mod
