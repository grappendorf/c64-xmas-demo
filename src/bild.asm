; ===========================================================================
;  Szene 8: das grosse Bild. Fenster bei Nacht, Kerze, Tannenzweige, Kugeln.
;  Wird von der Diskette nachgeladen ($2000-$4FFF).
;
;  Echte Bitmap mit 160x200 Punkten. Zuerst ist alles dunkel, nur das Fenster
;  leuchtet. Dann geht die Kerze an und ihr Licht waechst in den Raum: fuer
;  jedes Kaestchen sagt eine Tabelle, wie weit es von der Flamme weg ist, und
;  je nach Abstand laufen seine Farben durch eine von fuenf Abdunkel-Tabellen.
;  Weil der Radius dauernd ein wenig schwankt, flackert das ganze Zimmer.
; ===========================================================================
!cpu 6510
!source "src/defs.asm"
!source "gen/mainsyms.asm"

BI_SCR  = $0400                 ; Bildschirm in VIC-Bank 0
BI_PG   = $b8                   ; 5 Tabellen: hell, 3x dunkler, schwarz
BI_T    = $bd00                 ; Abstand -> Seite der Tabelle
BI_DARK = 170                   ; Versatz: alles dunkel
BI_LIT  = 22                    ; Versatz: Kerze brennt
SL_FLAME = $0340                ; Sprite-Platz 13
SL_SNOWA = $0380                ; Sprite-Platz 14

bi_ofs  = s_a                   ; Versatz (klein = hell)
bi_aim  = s_b                   ; dorthin soll er laufen
bi_wp   = s_c                   ; Tabelle fuer die Scheiben
bi_row  = s_d
bi_cnt  = s_e
bi_ph   = s_f                   ; 0 dunkel, 1 Kerze brennt, 2 Rauch, 3 fertig
bi_lead = s_g
bi_idx  = s_h                   ; naechstes Glitzer-Sprite 0..2
bi_ball = s_i                   ; naechste Kugel
bi_wd   = s_j                   ; Fenster: $ff heller, 1 dunkler, 0 bleibt
bi_fl   = s_k                   ; letztes Flammenbild
bi_spk  = $0300                 ; 3 Bytes: Restzeit der Glitzer

!source "gen/bild.asm"          ; Bitmap, Farben, Tabellen, Sprites

* = $4000
        jmp bi_init
        jmp bi_frame
        jmp bi_start

!macro at .t, .no {             ; genau zu diesem Zeitpunkt weiter
        lda scene_t
        cmp #<(.t)
        bne .no
        lda scene_t+1
        cmp #>(.t)
        bne .no
}

; ---------------------------------------------------------------------------
bi_init:
        lda #32
        ldx #0
        jsr back_clear
        lda #<cop_empty
        sta cop_next
        lda #>cop_empty
        sta cop_next+1
        lda #0
        sta $d020
        sta $d021
        tax
-       sta BI_SCR,x
        sta BI_SCR+$100,x
        sta BI_SCR+$200,x
        sta BI_SCR+$300,x
        inx
        bne -
        rts

bi_start:
        ; Abdunkel-Tabellen: beide Farbhaelften eines Bytes auf einmal
        lda #BI_PG
        sta p0+1
        lda #0
        sta p0
        sta t2                  ; Stufe 0..4, mal 16
--      ldy #0
-       tya
        lsr
        lsr
        lsr
        lsr
        ora t2
        tax
        lda bi_dim,x
        asl
        asl
        asl
        asl
        sta t3
        tya
        and #15
        ora t2
        tax
        lda bi_dim,x
        ora t3
        sta (p0),y
        iny
        bne -
        inc p0+1
        lda t2
        clc
        adc #16
        sta t2
        cmp #80
        bne --
        ; Abstand -> Tabelle
        ldx #0
-       lda #BI_PG+4
        sta BI_T+$100,x
        ldy #BI_PG
        cpx #128
        bcc +
        iny
        cpx #142
        bcc +
        iny
        cpx #156
        bcc +
        iny
        cpx #170
        bcc +
        iny
+       tya
        sta BI_T,x
        inx
        bne -

        lda #BI_DARK
        sta bi_ofs
        sta bi_aim
        lda #BI_PG+4
        sta bi_wp
        lda #0
        sta bi_row
        sta bi_cnt
        sta bi_ph
        sta bi_idx
        sta bi_ball
        sta bi_wd
        sta bi_fl
        sta bi_spk
        sta bi_spk+1
        sta bi_spk+2
        lda lead_count
        sta bi_lead

        ; Sprites
        ldx #62
-       lda bi_snow,x
        sta SL_SNOWA,x
        dex
        bpl -
        ldx #4
-       lda bi_sn_x-1,x
        sta spr_x,x
        lda bi_sn_y-1,x
        sta spr_y,x
        lda bi_sn_p-1,x
        sta BI_SCR+$3f8,x
        dex
        bne -
        lda #13
        sta BI_SCR+$3f8
        lda #<BI_FLX
        sta spr_x
        lda #BI_FLY
        sta spr_y
        lda #8
        sta spr_col
        lda #1
        sta spr_col+5
        sta spr_col+6
        sta spr_col+7
        sta $d01c               ; nur die Flamme ist mehrfarbig
        sta $d026
        lda #7
        sta $d025
        lda #$1e                ; Schnee doppelt gross
        sta $d017
        sta $d01d

        ; Bild umschalten (alles ist noch schwarz)
        lda #$18
        sta $d016
        sta $d018
        lda #3
        sta ddv
        sta $dd00
        lda #$3b
        sta d011v
        rts

; ---------------------------------------------------------------------------
bi_frame:
        lda bi_ph
        cmp #3
        bne +
        rts
+       inc bi_cnt
        jsr bi_time
        lda bi_ph
        cmp #3
        beq bi_ret
        jsr bi_light
        jsr bi_window
        jsr bi_snowfall
        jsr bi_flame
        jsr bi_glitter
        lda #5
        sta t5
-       jsr bi_drawrow
        lda bi_row
        clc
        adc #7
        cmp #25
        bcc +
        sbc #25
+       sta bi_row
        dec t5
        bne -
bi_ret: rts

; --- Drehbuch --------------------------------------------------------------
bi_time:
        +at 16, +
        lda #$ff
        sta bi_wd
        rts
+       +at 96, +
        lda #1
        sta bi_ph
        lda #4
        jsr bi_setflame
        lda spr_on
        ora #1
        sta spr_on
        lda #BI_LIT
        sta bi_aim
        rts
+       +at BI_END-200, +
        lda #BI_DARK
        sta bi_aim
        rts
+       +at BI_END-80, +
        lda #2                  ; aus: nur noch Rauch
        sta bi_ph
        lda #0
        sta $d01c
        lda #12
        sta spr_col
        lda #5
        jmp bi_setflame
+       +at BI_END-46, +
        lda #1
        sta bi_wd
        rts
+       +at BI_END-12, +
        lda #3
        sta bi_ph
        lda #0
        sta spr_on
        sta $d017
        sta $d01d
        jmp vic_home
+       rts

; --- Licht: Versatz laeuft langsam zum Ziel --------------------------------
bi_light:
        lda bi_ofs
        cmp bi_aim
        beq ++
        bcs +
        inc bi_ofs              ; dunkler: anderthalb Schritte je Bild
        lda bi_cnt
        lsr
        bcc ++
        lda bi_ofs
        cmp bi_aim
        bcs ++
        inc bi_ofs
        jmp ++
+       dec bi_ofs
++      ; Flackern: alle 5 Bilder ein neuer Radius
        lda bi_row
        bne +
        jsr rand
        and #7
        ldx bi_ofs
        cpx #BI_DARK-8
        bcc ++
        lda #0
++      clc
        adc bi_ofs
        sta bi_lv+1
+       rts

bi_window:
        lda bi_wd
        beq +
        lda bi_cnt
        and #7
        bne +
        lda bi_wp
        clc
        adc bi_wd
        cmp #BI_PG
        bcc ++
        cmp #BI_PG+5
        bcs ++
        sta bi_wp
        sec
        sbc #BI_PG
        tax
        lda bi_sn_c,x
        sta spr_col+1
        sta spr_col+2
        sta spr_col+3
        sta spr_col+4
        lda spr_on
        ora #$1e
        cpx #4
        bcc +++
        and #$e1
+++     sta spr_on
        rts
++      lda #0
        sta bi_wd
+       rts

; --- eine Zeile (40 Kaestchen) neu beleuchten ------------------------------
bi_drawrow:
        ldx bi_row
        lda row_lo,x
        sta bi_s1+1
        sta bi_s2+1
        sta bi_d1+1
        sta bi_d2+1
        lda row_hi,x
        clc
        adc #>bi_screen
        sta bi_s1+2
        adc #>(bi_color-bi_screen)
        sta bi_s2+2
        lda row_hi,x
        ora #>BI_SCR
        sta bi_d1+2
        lda row_hi,x
        ora #>COLRAM
        sta bi_d2+2
        lda bi_dyt,x
        sta bi_ds+1
        lda bi_xt,x
        sta bi_dxs+1
        ldx #39
        clc
bi_dxs: lda bi_dx0,x
        bmi bi_pane
bi_ds:  adc #0                  ; nie ueber 127: Carry bleibt 0
        tay
bi_lv:  lda BI_T+BI_DARK,y
bi_put: sta bi_m1+2
        sta bi_m2+2
bi_s1:  ldy bi_screen,x
bi_m1:  lda BI_PG*256,y
bi_d1:  sta BI_SCR,x
bi_s2:  ldy bi_color,x
bi_m2:  lda BI_PG*256,y
bi_d2:  sta COLRAM,x
        dex
        bpl bi_dxs
        rts
bi_pane:                        ; Fensterscheibe: Licht kommt von draussen
        lda bi_wp
        jmp bi_put

; --- Schnee vor dem Fenster: Sprite-Spalten im Kreis schieben ---------------
bi_snowfall:
        lda bi_cnt
        and #1
        beq +
        ldx #0                  ; nah: jedes zweite Bild
        jsr bi_rolla
        ldx #2
        jmp bi_rollb
+       lda bi_cnt
        and #2
        beq +
        ldx #1                  ; fern: jedes vierte Bild
        jsr bi_rolla
        ldx #1
        jmp bi_rollb
+       ldx #2
        jsr bi_rolla
        ldx #0
        jmp bi_rollb
!macro roll .s {
        lda .s+60,x
        !for .i, 0, 20 {
                ldy .s+3*.i,x
                sta .s+3*.i,x
                !if .i < 20 { tya }
        }
        rts
}
bi_rolla: +roll SL_SNOWA
bi_rollb: +roll bi_slot_b

; --- Flamme ----------------------------------------------------------------
bi_flame:
        lda bi_ph
        beq bi_frts
        cmp #2
        beq bi_smoke
        lda bi_cnt
        and #3
        bne bi_frts
        lda bi_ofs
        cmp #BI_DARK-24
        bcc +
        lda #4                  ; noch / nur noch ganz klein
        jmp bi_setflame
+       jsr rand
        and #3
        cmp bi_fl
        bne bi_setflame
        eor #1
bi_setflame:                    ; Bild A in den Sprite-Platz kopieren
        sta bi_fl
        tax
        lda bi_fr_lo,x
        sta p0
        lda bi_fr_hi,x
        sta p0+1
        ldy #62
-       lda (p0),y
        sta SL_FLAME,y
        dey
        bpl -
bi_frts:
        rts
bi_smoke:
        lda bi_cnt
        lsr
        bcc bi_frts
        dec spr_y
        lda spr_y
        and #7
        tax
        lda #<BI_FLX
        clc
        adc bi_wob,x
        sta spr_x
        lda spr_y
        cmp #BI_FLY-14
        bne +
        lda #11
        sta spr_col
+       cmp #BI_FLY-30
        bne bi_frts
        lda spr_on
        and #$fe
        sta spr_on
        rts
bi_wob: !byte 0, 1, 1, 2, 2, 1, 1, 0

; --- Glitzern auf den Kugeln, im Takt der Melodie --------------------------
bi_glitter:
        lda lead_count
        cmp bi_lead
        beq +
        sta bi_lead
        lda bi_ofs              ; nur wenn die Kerze die Kugeln anleuchtet
        cmp #90
        bcs +
        ldx bi_idx
        lda #19
        sta bi_spk,x
        ldy bi_ball
        lda bi_ba_x,y
        sta spr_x+5,x
        lda bi_ba_h,y
        sta spr_xh+5,x
        lda bi_ba_y,y
        sta spr_y+5,x
        iny
        cpy #6
        bcc ++
        ldy #0
++      sty bi_ball
        inx
        cpx #3
        bcc ++
        ldx #0
++      stx bi_idx
+       ldx #2
-       lda bi_spk,x
        beq +
        dec bi_spk,x
        lsr
        lsr
        tay
        lda bi_gl,y
        sta BI_SCR+$3f8+5,x
        lda spr_on
        ora bi_sbit,x
        jmp ++
+       lda bi_sbit,x
        eor #$ff
        and spr_on
++      sta spr_on
        dex
        bpl -
        rts
bi_gl:  !byte 15, 254, 255, 254, 15
bi_sbit: !byte $20, $40, $80

bi_sn_x: !byte 50, 106, 50, 106
bi_sn_y: !byte 68, 68, 121, 121
bi_sn_p: !byte 14, 253, 253, 14
bi_sn_c: !byte 1, 15, 12, 11, 11
bi_fr_lo: !for i, 0, 5 { !byte <(bi_frames+64*i) }
bi_fr_hi: !for i, 0, 5 { !byte >(bi_frames+64*i) }

; hell, dann dreimal dunkler, dann schwarz (Farbe 0..15)
bi_dim: !byte 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
        !byte 0, 15, 9, 14, 11, 11, 6, 10, 9, 9, 8, 11, 11, 5, 6, 12
        !byte 0, 12, 9, 6, 11, 11, 0, 8, 9, 0, 9, 0, 11, 11, 6, 11
        !byte 0, 11, 0, 0, 0, 0, 0, 9, 0, 0, 0, 0, 0, 0, 0, 0
        !fill 16, 0

        +bi_data                ; Abstaende, Flammen, Kugeln
!if * > $4800 { !error "Bild-Programm zu lang: ", * }
