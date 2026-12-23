; ===========================================================================
;  Szene 7: Schneesturm. 104 Sprites in einem Bild (13 Reihen zu 8 Stueck),
;  quer ueber alle vier Bildraender. Wird von der Diskette nachgeladen.
;
;  Alle 8 Sprites sind auf jeder Rasterzeile aktiv: kaum ist eines fertig
;  gezeichnet, wird es 21 Zeilen tiefer neu eingesetzt. Der Prozessor hat dann
;  noch genau 46 Takte je Zeile. Darin: Hintergrundfarbe, Seitenrand auf- und
;  zuklappen und 24 Takte fuer die Sprites. Der Programmteil fuer 21 Zeilen
;  wird beim Szenenstart 12-mal hintereinander in den Speicher kopiert.
; ===========================================================================
!cpu 6510
!source "src/defs.asm"
!source "gen/mainsyms.asm"
!source "gen/storm.asm"

ST_S0    = 8                    ; oberste Startzeile
ST_CODE  = $2000                ; hier entsteht der ausgerollte Programmteil
ST_DUMMY = $02ff                ; Speicherstelle zum Zeitvertreib
ST_SKIP  = 10                   ; ab dieser Phase eine Reihe weniger
D011_ON  = $48                  ; Bild aus (keine Badlines), 25 Zeilen, ECM
W        = $0600                ; Wellen-Puffer (52 Bytes)

st_p    = s_a                   ; Fall-Phase 0..20
st_r    = s_b                   ; oberste Reihe in den Tabellen
st_t    = s_c                   ; Zeit fuer die Welle
st_pat  = s_d                   ; 16 Bit: zuletzt geaenderter Befehl
st_end  = s_f
st_spd  = s_g
st_off  = s_h                   ; 0, oder 21: oberste Reihe faellt diesmal aus
st_y0   = s_j                   ; Phase + Versatz
st_rr   = s_i                   ; Reihe, mit der das Bild beginnt

* = $3800
st_sprites:
        +st_sprite_data
* = $3d00                       ; hinter dem ausgerollten Teil
        +st_wave_data

* = $4000
        jmp st_init
        jmp st_frame
        jmp st_start

!macro setcop .l {
        lda #<.l
        sta cop_next
        lda #>.l
        sta cop_next+1
}
!macro cpy .s, .d, .l {
        lda #<.s
        sta p0
        lda #>.s
        sta p0+1
        lda #<.d
        sta p1
        lda #>.d
        sta p1+1
        lda #<.l
        sta t0
        lda #>.l
        sta t1
        jsr memcpy
}

; --- Bausteine -------------------------------------------------------------
!macro w .n {                   ; .n Takte warten (A, X, Y bleiben)
        !set .m = .n
        !do while .m >= 8 {
                dec ST_DUMMY
                !set .m = .m - 6
        }
        !if .m = 7 {
                nop
                nop
                bit t0
        }
        !if .m = 6 { dec ST_DUMMY }
        !if .m = 5 {
                nop
                bit t0
        }
        !if .m = 4 {
                nop
                nop
        }
        !if .m = 3 { bit t0 }
        !if .m = 2 { nop }
        !if .m = 1 { !error "1 Takt geht nicht" }
}
!macro head {                   ; 10 Takte
        sta $d021
        inc $d016               ; Seitenrand: 40 Spalten
}
!macro tail {                   ; 12 Takte, endet auf Takt 56
        iny
        lda st_grad,y
        dec $d016               ; 38 Spalten: der Rand vergisst zuzugehen
}
!macro l1 .i, .xt, .pt, .c, .d {        ; X und Form der naechsten Reihe
        +head
        lda .xt,x
        adc W+.c,x
        adc W+.d,x
        sta $d000+2*.i
        lda .pt,x
        sta SPRPTR+.i
        +tail
}
!macro l2 .i, .ct {             ; Y und Farbe
        +head
        dec ST_DUMMY            ; wird in einer Zeile zu dec $d011
        lda $d001+2*.i
        adc #21
        sta $d001+2*.i
        lda .ct,x
        sta $d027+.i
        +tail
}
!macro sp {                     ; freie Zeile
        +head
        dec ST_DUMMY
        +w 18
        +tail
}

; --- 21 Zeilen: Vorlage ----------------------------------------------------
body:
bl0:    +l1 0, st_xt0, st_pt0, 0, 9
bl1:    +l2 0, st_ct0
bl2:    +l1 1, st_xt1, st_pt1, 1, 7
bl3:    +l2 1, st_ct1
bl4:    +sp
bl5:    +l1 2, st_xt2, st_pt2, 2, 6
bl6:    +l2 2, st_ct2
bl7:    +l1 3, st_xt3, st_pt3, 3, 5
bl8:    +l2 3, st_ct3
bl9:    +sp
bl10:   +l1 4, st_xt4, st_pt4, 4, 4
bl11:   +l2 4, st_ct4
bl12:   +l1 5, st_xt5, st_pt5, 5, 3
bl13:   +l2 5, st_ct5
bl14:   +sp
bl15:   +l1 6, st_xt6, st_pt6, 6, 2
bl16:   +l2 6, st_ct6
bl17:   +l1 7, st_xt7, st_pt7, 7, 1
bl18:   +l2 7, st_ct7
bl19:   +sp
bl20:   +head
bl20_en: lda #$ff               ; in der letzten Kopie 0: keine neuen Sprites
        sta $d015
        inx
        +w 16
        +tail
body_end:
BODY = body_end - body
!if ST_CODE + 7 + 12*BODY + 3 > $3d00 { !error "Ausgerollter Teil zu lang ", BODY }

; Welche Zeile der Vorlage kann das Oeffnen unten uebernehmen? (Zeile 248-250)
; je Phase p: Zeile m = 241-p-21, erlaubt m-1..m+1
!macro pick .p {
        !set .m = 220 - .p
        !set .k = .m % 21
        ; L1-Zeilen (0,2,5,7,10,12,15,17) und Zeile 20 sind voll: eine weiter
        !if .k = 0 | .k = 2 | .k = 5 | .k = 7 | .k = 10 | .k = 12 | .k = 15 | .k = 17 {
                !set .m = .m + 1
        }
        !if .k = 20 { !set .m = .m - 1 }
        !set .q = .m / 21
        !if .p >= ST_SKIP { !set .q = .q + 1 }
        !set .k = .m % 21
        !set .o = bl1
        !if .k = 3 { !set .o = bl3 }
        !if .k = 4 { !set .o = bl4 }
        !if .k = 6 { !set .o = bl6 }
        !if .k = 8 { !set .o = bl8 }
        !if .k = 9 { !set .o = bl9 }
        !if .k = 11 { !set .o = bl11 }
        !if .k = 13 { !set .o = bl13 }
        !if .k = 14 { !set .o = bl14 }
        !if .k = 16 { !set .o = bl16 }
        !if .k = 18 { !set .o = bl18 }
        !if .k = 19 { !set .o = bl19 }
        !set pickadr = ST_CODE + 7 + .q*BODY + (.o - body) + 7
}
st_patlo:
!for .p, 0, 20 {
        +pick .p
        !byte <pickadr
}
st_pathi:
!for .p, 0, 20 {
        +pick .p
        !byte >pickadr
}

; --- Vorspann: die ersten 21 Zeilen, die Sprites kommen nacheinander dazu ---
!macro pre .cyc {
        +head
        +w .cyc - 22
        +tail
}
!macro prey .cyc, .i {
        +head
        lda $d001+2*.i
        adc #21
        sta $d001+2*.i
        +w .cyc - 32
        +tail
}
prelude:
        +pre 63
        +prey 60, 0
        +pre 60
        +prey 58, 1
        +pre 58
        +pre 58
        +prey 56, 2
        +pre 56
        +prey 54, 3
        +pre 54
        +pre 54
        +prey 52, 4
        +pre 52
        +prey 50, 5
        +pre 50
        +pre 50
        +prey 48, 6
        +pre 48
        +prey 46, 7
        +pre 46
        +head
        +w 46-22-3
st_go:  jmp ST_CODE             ; landet auf dem "tail" vor der ersten Kopie

; ---------------------------------------------------------------------------
st_init:
        lda #32
        ldx #0
        jsr back_clear
        +setcop cop_empty
        ; Buchstaben und Flocken an ihren Platz, dann den Speicher neu nutzen
        +cpy st_sprites, $c400, 1024
        jsr st_xy
        ; tail vor die erste Kopie
        ldx #6
-       lda body_end-7,x
        sta ST_CODE,x
        dex
        bpl -
        lda #<(ST_CODE+7)
        sta p1
        lda #>(ST_CODE+7)
        sta p1+1
        ldx #12
--      lda #<body
        sta p0
        lda #>body
        sta p0+1
        stx t2
        lda #<BODY
        sta t0
        lda #>BODY
        sta t1
        jsr memcpy
        ; memcpy zaehlt nur volle Seiten weiter
        lda p1
        clc
        adc #<BODY
        sta p1
        bcc +
        inc p1+1
+       ldx t2
        dex
        bne --
        ldy #0
        lda #$4c
        sta (p1),y
        iny
        lda #<st_after
        sta (p1),y
        iny
        lda #>st_after
        sta (p1),y
        ; letzte Kopie: Sprites auslaufen lassen, gedaempfte Farben
LASTC = ST_CODE + 7 + 11*BODY - body
        lda #0
        sta LASTC + bl20_en + 1
        rts

st_start:
        lda #0
        sta st_p
        sta st_t
        lda #24
        sta st_r
        lda #1
        sta st_spd
        lda #<st_dmy
        sta st_pat
        lda #>st_dmy
        sta st_pat+1
        rts
st_dmy: !word 0
        !fill 40, 0             ; schiebt "Einrasten" und "Rutsche" je ganz in eine Seite

; ---------------------------------------------------------------------------
; Uebernimmt den Rechner, bis die Musik den Abschnitt wechselt
; ---------------------------------------------------------------------------
st_frame:
        sei
        lda #0
        sta $d01a
        sta digi_on
        sta digi_ok             ; Trommeln hier ueber die dritte Stimme
        sta $d015
        sta $d017
        sta $d01b
        sta $d01c
        sta $d01d
        sta $d020
        sta $d021
        lda #1
        sta $dd0d
        lda $dd0d
        lda #$c7                ; inc/dec schalten zwischen 38 und 40 Spalten
        sta $d016
        ; unteren Rand zum ersten Mal ueberlisten
-       lda $d012
        cmp #249
        bne -
        lda #$13
        sta $d011
-       lda $d012
        cmp #253
        bne -
        lda #D011_ON
        sta $d011
        ; Auf den Takt genau einrasten
        ldy #10
        ldx #10                 ; Zeile 266
-       cpx $d012
        bne -
st_lock:
--      +w 50
        cpx $d012
        beq +                   ; zu frueh: 1 Takt mehr
+       inx
        dey
        bne --
        ; Ueber eine Seitengrenze braucht der Sprung 1 Takt mehr und nichts rastet ein
        !if >st_lock != >* { !error "Einrasten ueber Seitengrenze" }
        lda #62                 ; Zeitgeber mit 63 Takten = 1 Zeile
        sta $dc04
        lda #0
        sta $dc05
        lda #$11
        sta $dc0e
        +w 92
        inx
        inx
        cpx $d012
        bne +
+       lda $dc04
        clc
        adc #3                  ; gemessen: Ankunft ergibt 3 bis 9, die Rutsche reicht fuer 0 bis 10
        sta st_t0+1
        jmp st_between

st_after:                       ; Ende der letzten Sprite-Zeile
        lda #0
        sta $d021
        lda #D011_ON
        sta $d011
        jsr music_play
        inc frame_lo
        bne st_between
        inc frame_hi
st_between:
        lda music_section
        cmp #7
        beq +
        jmp st_leave
+       ; Oeffnungs-Befehl vom letzten Bild zuruecknehmen
        ldy #0
        lda #<ST_DUMMY
        sta (st_pat),y
        iny
        lda #>ST_DUMMY
        sta (st_pat),y
        ; fallen
        inc st_t
        lda st_p
        clc
        adc st_spd
        cmp #21
        bcc +
        sbc #21
        tax
        dec st_r
        lda st_r
        and #ST_ROWS-1
        sta st_r
        txa
+       sta st_p
        tax
        lda st_patlo,x
        sta st_pat
        lda st_pathi,x
        sta st_pat+1
        ldy #0
        lda #$11
        sta (st_pat),y
        iny
        lda #$d0
        sta (st_pat),y
        ; Reicht die Zeit bis zur Startzeile? Sonst eine Reihe tiefer anfangen
        ldy #0
        lda st_r
        sta st_rr
        ; (erst $d012, dann $d011: springt der Strahl dazwischen von 311 auf 0,
        ; kommt so "zu spaet" heraus. Andersherum fiele ein ganzes Bild aus, und
        ; der untere Rand ginge fuer immer zu. lda laesst das Carry stehen.)
        txa
        clc
        adc #45
        cmp $d012
        lda $d011
        bpl st_late
        bcs st_intime
st_late: ldy #21
        inc st_rr
st_intime:
        sty st_off
        tya
        clc
        adc st_p
        sta st_y0
        ; 12 oder 11 Durchlaeufe
        lda #<ST_CODE
        ldy #>ST_CODE
        cpx #ST_SKIP
        bcc +
        lda #<(ST_CODE+BODY)
        ldy #>(ST_CODE+BODY)
+       ldx st_off
        beq +
        clc
        adc #<BODY
        pha
        tya
        adc #>BODY
        tay
        pla
+       sta st_go+1
        sty st_go+2
        ; Welle
        ldx st_rr
        ldy st_t
!for .k, 0, 21 {
        lda st_wtab + .k*11,y
        sta W + .k,x
}
        ; erste Reihe setzen
        clc
!macro first .i, .off, .xt, .pt, .ct, .c, .d {
        lda .xt,x
        adc W+.c,x
        adc W+.d,x
        sta $d000+2*.i
        lda .pt,x
        sta SPRPTR+.i
        lda .ct,x
        sta $d027+.i
        lda st_off
        adc st_p
        adc #ST_S0+.off
        sta $d001+2*.i
}
        +first 0, 0, st_xt0, st_pt0, st_ct0, 0, 9
        +first 1, 2, st_xt1, st_pt1, st_ct1, 1, 7
        +first 2, 5, st_xt2, st_pt2, st_ct2, 2, 6
        +first 3, 7, st_xt3, st_pt3, st_ct3, 3, 5
        +first 4, 10, st_xt4, st_pt4, st_ct4, 4, 4
        +first 5, 12, st_xt5, st_pt5, st_ct5, 5, 3
        +first 6, 15, st_xt6, st_pt6, st_ct6, 6, 2
        +first 7, 17, st_xt7, st_pt7, st_ct7, 7, 1
        ; neue Reihe oben erst dunkel, dann heller
        lda st_off
        adc st_p
        cmp #14
        bcs st_nodim
        ldy #11
        cmp #7
        bcc +
        ldy #12
+       sty $d027
        sty $d028
        sty $d029
        sty $d02a
        sty $d02b
        sty $d02c
        sty $d02d
        sty $d02e
st_nodim:
        lda #$07
        sta $d010
-       lda $d011               ; (nur falls doch einmal zu frueh)
        bmi st_wait
        lda $d012
        cmp #60
        bcs -
st_wait: bit $d011              ; ueber Zeile 0
        bmi st_wait
        lda #$ff
        sta $d015
        ; taktgenau auf die Startzeile
        lda st_p
        clc
        adc st_off
        adc #ST_S0-2
        tax
-       cpx $d012
        bne -
        lda $dc04
        eor #$ff
        sec
st_t0:  adc #0
        sta st_sl+1
st_sl:  bpl st_sl+2
        !byte $a9, $a9, $a9, $a9, $a9, $a9, $a9, $a9, $a9, $a5, $ea   ; Werte 0..10, gebraucht 3..9
        !if >st_sl != >* { !error "Rutsche ueber Seitengrenze" }
        ldx st_rr
        inx
        ldy st_y0
        lda st_grad,y
        clc
        +w 71
        jmp prelude

; ---------------------------------------------------------------------------
st_leave:
        lda #0
        sta $d015
        sta $d010
        sta $d021
        sta spr_on
        sta $dc0e
        lda #$08
        sta $d016
        lda #D018_CS0
        sta $d018
        lda sid_old
        sta digi_ok
        lda #$ff
        sta cop_idx
        sta $d019
        lda #FRAMELINE
        sta $d012
        lda d011v
        sta $d011
        lda #1
        sta $d01a
        cli
        rts

; Steht hier hinten, damit die taktgenauen Teile davor nicht verrutschen
st_xy:  +cpy st_sprites+1024, CS0+$700, 128     ; X und Y, dort sind Zeichen frei
        rts

        +st_table_data

!if * > OVL_END { !error "Sturm zu lang: ", * }
