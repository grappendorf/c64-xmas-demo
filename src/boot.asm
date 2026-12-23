; ===========================================================================
;  Bootlader (erste Datei auf der Diskette): richtet das Laufwerksprogramm
;  ein und holt die Demo im Hintergrund, waehrend es auf dem BASIC-Bildschirm
;  schon schneit (32 Flocken aus 8 Sprites) und eine Spieluhr laeuft.
; ===========================================================================
!cpu 6510
BOOT = 1
!source "src/defs.asm"
BSCR   = $0400
BSPR   = $0340                  ; Sprite 13
ZONES  = 4
ZH     = 54                     ; Abstand der Sprite-Reihen

b_phase = $02
b_zone  = $03
b_first = $04
b_tick  = $05
b_note  = $06
b_lin   = $07
b_t     = $08
b_wob   = $0b
b_wr    = $0c                   ; Ringpuffer: Schreib- und Leseplatz
b_rd    = $0d
b_buf   = $c700
z_dst   = $0e                   ; Entpacker
z_src   = $10
z_cnt   = $12
b_odd   = $13

* = $0801
        !word basic_end, 2026
        !byte $9e
        !text "2061"
        !byte 0
basic_end:
        !word 0
        lda #3
        sta ddv
        jsr drv_install
        ldx #0
        bcc +
        dex
+       stx ld_state
        ldx #0
-       lda boot_src,x
        sta $c000,x
        lda boot_src+$100,x
        sta $c100,x
        lda boot_src+$200,x
        sta $c200,x
        lda boot_src+$300,x
        sta $c300,x
        lda boot_src+$400,x
        sta $c400,x
        lda boot_src+$500,x
        sta $c500,x
        inx
        bne -
        jmp boot

!source "src/drive.asm"

boot_src:
!pseudopc $c000 {
boot:
        ; Bild vorbereiten
        ldx #39
-       lda b_txt,x
        sta BSCR+17*40,x
        lda #1
        sta COLRAM+17*40,x
        lda #$a0
        sta BSCR+19*40,x
        lda #0                  ; Balken: Schatten
        sta COLRAM+19*40,x
        dex
        bpl -
        ldx #62
-       lda b_flake,x
        sta BSPR,x
        dex
        bpl -
        ldx #7
-       lda #13
        sta BSCR+$3f8,x
        dex
        bpl -
        lda #0
        sta $d015
        sta $d017
        sta $d01c
        sta $d01d
        sta $d01b
        lda ld_state
        bpl +
        jmp b_slow
+       sei
        lda #$7f
        sta $dc0d
        lda $dc0d
        lda #0
        sta $d01a
        lda #$35
        sta $01
        jsr sid_init
        jsr ld_request_dir
        jsr ld_waitdone
        lda ld_state
        bpl +
        jmp b_slow2
+
        lda #1
        sta ld_dirok            ; Datei 1 = die Demo
        jsr ld_request
        lda #$ff
        sta $d015
        lda #0
        sta b_phase
        sta b_zone
        sta b_first
        sta b_tick
        sta b_note
        sta b_wob
        sta b_wr
        sta b_rd
        sta b_odd
        lda #6
        sta z_dst+1
        jsr b_place
        lda #$c0
        sta $d010

        ; Entpacker: holt sich Byte fuer Byte, waehrenddessen schneit es weiter
        jsr getbyte
        sta z_dst
        jsr getbyte
        sta z_dst+1
z_loop: jsr getbyte
        tax
        bmi z_match
        stx z_cnt               ; 0lllllll: l+1 Bytes unveraendert
-       jsr getbyte
        jsr z_put
        dec z_cnt
        bpl -
        bmi z_loop
z_match:
        and #$3f
        sta z_cnt
        txa
        and #$40
        php
        jsr getbyte             ; Abstand
        sta z_src
        ldy #0
        plp
        beq +
        jsr getbyte
        tay
        inc z_cnt               ; weiter Abstand: ein Byte laenger
        ora z_src
        bne +
        jmp b_ready             ; Abstand 0 = Ende
+       sty z_src+1
        lda z_dst
        sec
        sbc z_src
        sta z_src
        lda z_dst+1
        sbc z_src+1
        sta z_src+1
        inc z_cnt
-       ldy #0
        lda (z_src),y
        inc z_src
        bne +
        inc z_src+1
+       jsr z_put
        dec z_cnt
        bpl -
        bmi z_loop
z_put:  ldy #0
        sta (z_dst),y
        inc z_dst
        bne +
        inc z_dst+1
+       rts

; Ringpuffer: solange das Laufwerk sendet, wird nur abgeholt; ausgepackt wird,
; waehrend es den naechsten Sektor sucht.
getbyte:
        lda ld_state
        cmp #5
        bne +
        ldx b_wr
        inx
        cpx b_rd
        beq gb_take             ; Puffer voll
        jsr ld_getbyte
        dec b_odd               ; Schnee nur bei jedem dritten Byte
        bpl getbyte
        lda #2
        sta b_odd
        jsr b_service
        jmp getbyte
+       jsr ld_poll
        jsr b_service
        ldx b_rd
        cpx b_wr
        beq getbyte
gb_take:
        ldx b_rd
        inc b_rd
        lda b_buf,x
        rts

b_service:
        ldx b_zone
        cpx #ZONES
        bcs b_wait
        ; naechste Sprite-Reihe setzen, sobald die vorige durch ist
        lda $d011
        bmi +
        lda $d012
        cmp b_lin
        bcc +
        jmp b_place
b_wait: lda $d011               ; Bild zu Ende?
        bpl +
        jmp b_frame
+       rts

b_ready:
        jsr ld_poll             ; Rest des letzten Sektors abholen
        jsr b_service
        lda ld_state
        bne b_ready
        lda #0
        sta $d015
        sta $d418
        jmp $0810

b_slow2:
        lda #$37
        sta $01
        lda #0
        sta $d015
        jsr $ff84               ; IOINIT
        cli
b_slow:                         ; kein Schnelllader moeglich: Kernal laedt
        lda #b_name_end - b_name
        ldx #<b_name
        ldy #>b_name
        jsr $ffbd
        lda #1
        ldx $ba
        ldy #1
        jsr $ffba
        lda #0
        jsr $ffd5
        bcs +
        jmp $080d
+       rts
b_name: !text "SLOW"
b_name_end:

; Reihe b_zone ausgeben
b_place:
        lda b_zone
        clc
        adc b_first
        and #ZONES-1
        asl
        asl
        asl
        sta b_t                 ; erster Flockenindex
        ldx b_zone
        lda b_zy,x
        clc
        adc b_phase
        sta b_lin
        lda b_t
        ora #7
        tay                     ; Flocke
        ldx #14
-       lda b_fy,y
        clc
        adc b_lin
        sta $d001,x
        lda b_fx,y
        sta $d000,x
        txa
        lsr
        tax
        lda b_cols,x
        sta $d027,x
        txa
        asl
        tax
        dey
        dex
        dex
        bpl -
        inc b_zone
        lda b_lin               ; ab hier darf die naechste Reihe gesetzt werden
        clc
        adc #16+21
        bcc +
        lda #255
+       sta b_lin
        rts
b_zy:   !byte 0, ZH, 2*ZH, 3*ZH
b_cols: !byte 1, 15, 1, 14, 1, 15, 14, 1

b_frame:                        ; einmal je Bild
        lda #0
        sta b_zone
        inc b_wob_f
        lda b_wob_f
        and #3
        bne +
        inc b_wob
+       inc b_phase
        lda b_phase
        cmp #ZH
        bcc +
        lda #0
        sta b_phase
        dec b_first
+       jsr b_place
        ; seitlich pendeln: je Bild 4 Flocken um einen Punkt
        ldx #3
-       lda b_wob_f
        asl
        asl
        and #31
        sta b_t
        txa
        ora b_t
        tay
        lda b_wob_f
        adc b_wx,x
        and #$40
        beq +
        lda b_fx,y
        clc
        adc #1
        bne ++
+       lda b_fx,y
        sec
        sbc #1
++      sta b_fx,y
        dex
        bpl -
        ; Zuckerstangen-Balken
        lda z_dst+1
        sec
        sbc #6
        lsr
        lsr
        cmp #40
        bcc +
        lda #39
+       tax
-       txa
        and #2
        beq +
        lda #1
        bne ++
+       lda #10
++      sta COLRAM+19*40,x
        dex
        bpl -
        ; Spieluhr
        dec b_tick
        bpl b_mrts
        ldx b_note
        lda b_mus,x
        bne +
        ldx #0
        stx b_note
        lda b_mus
+       inc b_note
        pha
        lsr
        lsr
        lsr
        lsr
        tay
        lda #0
        clc
-       adc #11
        dey
        bne -
        sta b_tick              ; Laenge * 11 Bilder
        lda #$10
        sta $d404
        sta $d40b
        pla
        and #15
        tax
        lda b_flo,x
        sta $d400
        lda b_fhi,x
        sta $d401
        lda b_flo2,x
        sta $d407
        lda b_fhi2,x
        sta $d408
        lda #$11
        sta $d404
        sta $d40b
b_mrts: rts
b_wob_f: !byte 0
b_wx:   !byte 0, $40, $20, $60

sid_init:
        ldx #$18
        lda #0
-       sta $d400,x
        dex
        bpl -
        lda #$09
        sta $d405
        lda #$07
        sta $d40c
        lda #$0c
        sta $d418
        rts

; Jingle Bells, langsam auf der Spieluhr: Laenge*16 + Ton
; Toene: 0 C, 1 D, 2 E, 3 F, 4 G (Oktave 5)
b_mus:  !byte $22,$22,$42, $22,$22,$42, $22,$24,$30,$11,$82
        !byte $23,$23,$33,$13, $23,$22,$22,$12,$12, $22,$21,$21,$22, $41,$44
        !byte $22,$22,$42, $22,$22,$42, $22,$24,$30,$11,$82
        !byte $23,$23,$33,$13, $23,$22,$22,$12,$12, $24,$24,$23,$21, $f0
        !byte 0
b_flo:  !byte <FQ0,<FQ1,<FQ2,<FQ3,<FQ4
b_fhi:  !byte >FQ0,>FQ1,>FQ2,>FQ3,>FQ4
b_flo2: !byte <(FQ0*2),<(FQ1*2),<(FQ2*2),<(FQ3*2),<(FQ4*2)
b_fhi2: !byte >(FQ0*2),>(FQ1*2),>(FQ2*2),>(FQ3*2),>(FQ4*2)
FQ0 = 8910                      ; C5 (PAL)
FQ1 = 10001
FQ2 = 11226
FQ3 = 11894
FQ4 = 13350

b_txt:  !scr "       shaking the snow globe ...       "
b_flake:
        !byte %00000000,%00000000,%00000000
        !byte %00000000,%00011000,%00000000
        !byte %00000010,%00011000,%01000000
        !byte %00000001,%00011000,%10000000
        !byte %00000000,%10011001,%00000000
        !byte %00010000,%01111110,%00001000
        !byte %00001000,%00111100,%00010000
        !byte %00000100,%01111110,%00100000
        !byte %00000011,%11100111,%11000000
        !byte %00111111,%11000011,%11111100
        !byte %00111111,%11000011,%11111100
        !byte %00000011,%11100111,%11000000
        !byte %00000100,%01111110,%00100000
        !byte %00001000,%00111100,%00010000
        !byte %00010000,%01111110,%00001000
        !byte %00000000,%10011001,%00000000
        !byte %00000001,%00011000,%10000000
        !byte %00000010,%00011000,%01000000
        !byte %00000000,%00011000,%00000000
        !byte %00000000,%00000000,%00000000
        !byte %00000000,%00000000,%00000000
; 32 Flocken: X (9 Bit) und Streuung
b_fx:   !byte 24,70,112,150,200,239,30,62,   40,90,130,170,215,250,34,72
        !byte 20,58,100,144,188,228,14,50,   48,80,122,162,206,244,24,64
b_fy:   !byte 3,12,7,15,6,1,14,9,  4,5,11,14,0,2,10,8
        !byte 8,3,1,10,13,15,4,2,  9,12,0,7,6,14,15,5
!source "src/loader.asm"
boot_end:
}
!if boot_end > $c600 { !error "Bootlader zu lang" }
