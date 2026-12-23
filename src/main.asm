; ===========================================================================
;  XMAS64 - Eine Weihnachtsdemo fuer den Commodore 64
;  Assembler: ACME   (python3 build.py)
; ===========================================================================
!cpu 6510
!source "src/defs.asm"
!source "gen/test.asm"             ; leer, ausser bei build.py --scene 7/8

* = $0801
        !word basic_end, 2026
        !byte $9e
        !text "2061"
        !byte 0
basic_end:
        !word 0
* = $080d
        jmp start               ; ohne Bootlader: Laufwerk selbst einrichten
        jmp start2              ; vom Bootlader: Laufwerksprogramm laeuft schon

!source "src/core.asm"
!source "src/player.asm"
!source "src/loader.asm"
!source "src/scene0.asm"
!source "src/scene1.asm"
!source "src/scene2.asm"

!if * > OVL { !error "Programm vor dem Nachladebereich ist zu lang: ", * }
* = OVL
!source "gen/blobs.asm"
!source "src/drive.asm"
!if * > OVL_END { !error "Startdaten passen nicht in den Nachladebereich: ", * }
* = OVL_END

!source "src/scene3.asm"
!source "src/scene4.asm"
!source "src/scene5.asm"
!source "src/scene6.asm"
!source "gen/data.asm"
!source "gen/copper.asm"
!source "gen/music.asm"
!source "gen/digi.asm"
end_of_program:

!if end_of_program > BACKSCR {
        !error "Programm ist zu gross und ueberschreibt den Hintergrundpuffer"
}
