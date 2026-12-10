savedcmd_snd-hda-codec-conexant.o := ld -m elf_x86_64 -z noexecstack --no-warn-rwx-segments   -r -o snd-hda-codec-conexant.o @snd-hda-codec-conexant.mod  ; /usr/lib/modules/7.3.6-zen1-2-zen/build/tools/objtool/objtool --hacks=jump_label --hacks=noinstr --hacks=skylake --ibt --prefix=16 --orc --retpoline --rethunk --sls --static-call --uaccess  --link  --module snd-hda-codec-conexant.o

snd-hda-codec-conexant.o: $(wildcard /usr/lib/modules/7.3.6-zen1-2-zen/build/tools/objtool/objtool)
