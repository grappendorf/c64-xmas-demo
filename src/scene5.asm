; ===========================================================================
;  Szene 5: Finale. Riesen-Laufschrift mit durchsichtigen Buchstaben (die
;  Rasterbalken leuchten durch die Schrift), Feuerwerk im Takt der Kick-Drum
;  und 32 Sprites, die bis in den oberen und unteren Rand reichen.
; ===========================================================================
; s_a Feinscroll gross, s_b Spalte im Buchstaben, s_c Feinscroll klein
; s_d Balkenphase, s_e Huepf-Timer, s_f/s_g Polonaise-X, s_h Raketen-Pause
; Feuerwerk: pa_0/1 X (lo, Subpixel 0..79), pa_2/3 Y (lo, 0..27), pa_4/5 VX, pa_6/7 VY
;            buf_a Lebensdauer (0 frei, $80 Rakete), buf_b Palette, buf_c/buf_d alte Zelle
FW_MAX = 48

scene5_init:
        lda #32
        ldx #1
        jsr back_clear
        ; Laufschrift-Band: schwarz (invertierter leerer Block)
        ldx #159
-       lda #CH_IBLOCK
        sta BACKSCR + 14*40,x
        lda #0
        sta BACKCOL + 14*40,x
        dex
        cpx #$ff
        bne -
        ; Schneeboden
        ldx #39
-       txa
        and #1
        ora #CH_GROUND
        sta BACKSCR + 22*40,x
        txa
        and #1
        ora #CH_GROUND+2
        sta BACKSCR + 23*40,x
        lda #1
        sta BACKCOL + 22*40,x
        sta BACKCOL + 23*40,x
        dex
        bpl -
        +setcopper cop5
        lda #7
        sta s_a
        sta s_c
        lda #0
        sta s_b
        sta s_d
        sta s_e
        sta s_f
        sta s_g
        sta s_h
        sta s_l
        ldx #FW_MAX-1
-       sta buf_a,x
        sta buf_d,x
        dex
        bpl -
        lda #<text_big
        sta txt_q
        sta txt_q2
        lda #>text_big
        sta txt_q+1
        sta txt_q2+1
        lda #<text_credits
        sta txt_p
        sta txt_p2
        lda #>text_credits
        sta txt_p+1
        sta txt_p2+1
        rts

scene5_start:
        lda #0
        sta $d025
        lda #1
        sta $d026
        jsr polonaise
        lda #$ff
        sta spr_on
        sta $d015
        rts

scene5_frame:
        jsr big_scroll
        jsr small_scroll
        jsr fin_bars
        jsr polonaise
        jsr fireworks
        pla                     ; spr_commit auslassen: hier setzt der Copper die
        pla                     ; Sprites (4 Zonen zu 8 Stueck)
        rts

; ---------------------------------------------------------------------------
big_scroll:
        lda s_a
        sec
        sbc #2
        bpl +
        and #7
        sta s_a
        +shiftband 14, 4
        jsr big_newcol
        jmp ++
+       sta s_a
++      lda s_a
        sta cop5_big
        rts

big_newcol:
        ldy #0
        lda (txt_q),y
        bne +
        lda txt_q2
        sta txt_q
        lda txt_q2+1
        sta txt_q+1
        lda (txt_q),y
+       ; p2 = CS0 + Zeichen*8
        sta p2
        lda #0
        sta p2+1
        asl p2
        rol p2+1
        asl p2
        rol p2+1
        asl p2
        rol p2+1
        lda p2+1
        clc
        adc #>CS0
        sta p2+1
        lda #0
        sta t4                  ; Blockzeile 0..3
--      lda t4
        asl
        tay
        lda (p2),y
        sta t2
        iny
        lda (p2),y
        sta t3
        ldx s_b
        beq +
-       asl t2
        asl t2
        asl t3
        asl t3
        dex
        bne -
+       lda #0
        asl t2
        rol                     ; oben links -> Bit 0
        asl t2
        bcc +
        ora #2
+       asl t3
        bcc +
        ora #4
+       asl t3
        bcc +
        ora #8
+       clc
        adc #CH_IBLOCK
        ldx t4
        ldy big_rows,x
        sta SCREEN + 14*40,y
        inc t4
        lda t4
        cmp #4
        bne --
        ; naechste Spalte / naechster Buchstabe
        inc s_b
        lda s_b
        cmp #4
        bne +
        lda #0
        sta s_b
        inc txt_q
        bne +
        inc txt_q+1
+       rts
big_rows: !byte 39, 79, 119, 159

small_scroll:
        dec s_c
        bpl +
        lda #7
        sta s_c
        lda #<(SCREEN + 24*40)
        sta p0
        lda #>(SCREEN + 24*40)
        sta p0+1
        jsr scroll_row_text
+       lda s_c
        sta cop5_small
        lda s_a                 ; Farben nur jedes zweite Bild, und nicht dann,
        and #2                  ; wenn die grosse Schrift geschoben wurde
        beq +
        rts
+       lda frame_lo
        lsr
        sta t0
        ldy #39
-       tya
        clc
        adc t0
        and #15
        tax
        lda rainbow16,x
        sta COLRAM + 24*40,y
        dey
        bpl -
        rts

bar_pal:
        !byte 0, 6, 4, 14, 3, 1, 3, 14, 4, 6, 0, 0, 9, 2, 8, 10
        !byte 7, 1, 7, 10, 8, 2, 9, 0, 0, 11, 12, 15, 1, 15, 12, 11

fin_bars:
        inc s_d
        lda s_d
        lsr
        sta t0
        ldx #0
        ldy #0
-       txa
        clc
        adc t0
        and #31
        sty t1
        tay
        lda bar_pal,y
        ldy t1
        sta cop5_bar0,y
        iny
        iny
        iny
        inx
        cpx #15
        bne -
        rts

; ---------------------------------------------------------------------------
hop_tab: !byte 0, 4, 7, 10, 12, 13, 14, 14, 13, 12, 10, 7, 4, 1, 0, 0

; Hoehe des Huepfers, wenn t2 Bilder nach dem Taktschlag begonnen wird -> A
hop:
        lda s_e
        sec
        sbc t2
        bcc +
        cmp #16
        bcs +
        tay
        lda hop_tab,y
        rts
+       lda #0
        rts

; 8 Sprites einer Zone hintereinander: X = erster Platz, t0/t1 = Ort des
; ersten, t2 = Abstand; laeuft auf einem Ring von 400 Punkten
train:
        lda #8
        sta t4
-       lda t0
        sta mz_x,x
        lda t1
        lsr
        ror t3
        lda t0
        sec
        sbc t2
        sta t0
        bcs +
        dec t1
        bpl +
        clc
        adc #<400
        sta t0
        lda t1
        adc #>400
        sta t1
+       inx
        dec t4
        bne -
        lda t3
        sta mz_h-8,x
        rts

polonaise:
        lda evflags
        and #8
        beq +
        lda #0
        sta s_e
+       lda s_e
        cmp #80
        bcs +
        inc s_e
+       ; Basis-X weiter (0..399)
        inc s_f
        bne +
        inc s_g
+       lda s_g
        beq +
        lda s_f
        cmp #<400
        bcc +
        lda #0
        sta s_f
        sta s_g
+       ; Lebkuchenmaenner laufen nach rechts
        lda s_f
        sta t0
        lda s_g
        sta t1
        lda #36
        sta t2
        ldx #16
        jsr train
        ; Sterne und Geschenke ziehen nach links
        lda #<399
        sec
        sbc s_f
        sta t0
        sta t5
        lda #>399
        sbc s_g
        sta t1
        sta t6
        lda #50
        sta t2
        ldx #8
        jsr train
        lda t5
        sta t0
        lda t6
        sta t1
        ldx #24
        jsr train

        ldx #7
pl_loop:
        ; oben: HO HO HO, immer ein Zeichen nach dem anderen
        txa
        asl
        asl
        sta t2
        jsr hop
        sta t3
        lda #35
        sec
        sbc t3
        sta mz_y,x
        lda ho_col,x
        ldy t3
        cpy #10
        bcc +
        lda #7
+       sta mz_c,x
        ; Sternenschlange
        txa
        asl
        asl
        asl
        asl
        asl
        sta t3
        lda frame_lo
        asl
        clc
        adc t3
        tay
        lda sine,y
        lsr
        lsr
        lsr
        clc
        adc #71
        sta mz_y+8,x
        txa
        asl
        clc
        adc frame_lo
        lsr
        lsr
        sta t3
        and #3
        clc
        adc #SPR_STAR0
        sta mz_p+8,x
        lda t3
        lsr
        lsr
        and #7
        tay
        lda st_cols,y
        sta mz_c+8,x
        ; Lebkuchenmaenner
        txa
        asl
        sta t2
        jsr hop
        sta t3
        lda #209
        sec
        sbc t3
        sta mz_y+16,x
        lda frame_lo
        lsr
        lsr
        lsr
        sta t3
        txa
        clc
        adc t3
        and #1
        clc
        adc #SPR_GINGER0
        sta mz_p+16,x
        ; Geschenke im unteren Rand: huepfen abwechselnd
        txa
        and #1
        asl
        asl
        asl
        asl
        sta t2
        jsr hop
        lsr
        sta t3
        lda #254
        sec
        sbc t3
        sta mz_y+24,x
        dex
        bmi +
        jmp pl_loop
+       rts

; Sprite-Zonen (4 x 8): der Raster-Copper setzt sie nacheinander ein
mz_x:   !byte 48, 88, 112, 160, 184, 232, 0, 40
        !fill 24, 0
mz_y:   !fill 32, 0
mz_p:   !byte SPR_HAT, SPR_HO_H, SPR_HO_O, SPR_HO_H, SPR_HO_O, SPR_HO_H, SPR_HO_O, SPR_HAT
        !fill 16, SPR_STAR0
        !fill 8, SPR_GIFT
mz_c:   !fill 16, 7
        !fill 8, 9
        !byte 2, 5, 4, 14, 8, 13, 10, 3
mz_h:   !byte $c0, $ff, 0, 0, 0, 0, 0, 0        ; +0 X-Uebertrag, +1 mehrfarbig
        !byte 0, 0, 0, 0, 0, 0, 0, 0
        !byte 0, $ff, 0, 0, 0, 0, 0, 0
        !byte 0, $ff, 0, 0, 0, 0, 0, 0
ho_col: !byte 2, 2, 5, 2, 5, 2, 5, 2
st_cols: !byte 7, 7, 1, 13, 3, 14, 4, 10

; ---------------------------------------------------------------------------
fw_ramp:
        !byte 9, 9, 8, 8, 7, 7, 1, 1
        !byte 11, 2, 2, 10, 10, 7, 1, 1
        !byte 11, 5, 5, 13, 13, 7, 1, 1
        !byte 11, 6, 6, 14, 14, 3, 1, 1

fireworks:
        ; je Bild nur die halbe Funkenschar: s_k erster, s_l letzter - 1
        ldx #FW_MAX-1
        ldy #FW_MAX/2-1
        lda s_l                 ; zuletzt obere Haelfte? Dann jetzt die untere
        bmi +
        ldx #FW_MAX/2-1
        ldy #$ff
        ; 1. alte Punkte loeschen
+       stx s_k
        sty s_l
        sty fw_e1+1
        sty fw_e2+1
-       lda buf_d,x
        beq +
        sta p0+1
        lda buf_c,x
        sta p0
        ldy #0
        lda #32
        sta (p0),y
        lda #0
        sta buf_d,x
+       dex
fw_e1:  cpx #$ff
        bne -
        ; 2. Rakete starten
        lda s_h
        beq +
        dec s_h
        jmp fw_update
+       lda evflags
        and #8
        beq fw_update
        ldx #FW_MAX-1
-       lda buf_a,x
        beq +
        dex
        bpl -
        jmp fw_update
+       lda #$80
        sta buf_a,x
        lda #7
        sta buf_b,x
        jsr rand
        and #47
        clc
        adc #16
        sta pa_1,x
        lda #27
        sta pa_3,x
        lda #0
        sta pa_0,x
        sta pa_2,x
        jsr rand
        and #$7f
        sec
        sbc #$40
        sta pa_4,x
        lda #0
        sbc #0
        sta pa_5,x
        jsr rand
        ora #$80
        sta pa_6,x
        lda #$fe
        sta pa_7,x
        lda #28
        sta s_h

fw_update:
        ldx s_k
fw_loop:
        lda buf_a,x
        bne +
        jmp fw_next
+       ; Bewegung
        lda pa_0,x
        clc
        adc pa_4,x
        sta pa_0,x
        lda pa_1,x
        adc pa_5,x
        sta pa_1,x
        lda pa_2,x
        clc
        adc pa_6,x
        sta pa_2,x
        lda pa_3,x
        adc pa_7,x
        sta pa_3,x
        ; Schwerkraft
        lda pa_6,x
        clc
        adc #16
        sta pa_6,x
        bcc +
        inc pa_7,x
+       ; ausserhalb?
        lda pa_1,x
        cmp #80
        bcc +
        jmp fw_kill
+       lda pa_3,x
        cmp #28
        bcc +
        jmp fw_kill
+       ; Rakete: am Scheitelpunkt explodieren
        lda buf_a,x
        bpl fw_spark
        lda pa_7,x
        bpl +
        jmp fw_draw7
+       jsr fw_explode
        jmp fw_next
fw_spark:
        dec buf_a,x
        bne +
        jmp fw_next
+
        lda buf_a,x
        lsr
        lsr
        cmp #8
        bcc +
        lda #7
+       sta t0
        lda buf_b,x
        asl
        asl
        asl
        ora t0
        tay
        lda fw_ramp,y
        jmp fw_draw
fw_draw7:
        lda #7
fw_draw:
        sta t5
        ; Zelle berechnen
        lda pa_3,x
        lsr
        tay
        lda row_lo,y
        sta p0
        lda row_hi,y
        ora #>SCREEN
        sta p0+1
        lda pa_1,x
        lsr
        clc
        adc p0
        sta p0
        sta p1
        bcc +
        inc p0+1
+       lda p0+1
        and #3
        ora #>COLRAM
        sta p1+1
        ; Quadranten-Bit
        lda pa_1,x
        and #1
        sta t0
        lda pa_3,x
        and #1
        asl
        ora t0
        tay
        lda quad_bits,y
        sta t0
        ldy #0
        lda (p0),y
        sec
        sbc #CH_BLOCK
        cmp #16
        bcc +
        lda #0
+       ora t0
        clc
        adc #CH_BLOCK
        sta (p0),y
        lda t5
        sta (p1),y
        lda p0
        sta buf_c,x
        lda p0+1
        sta buf_d,x
        jmp fw_next
fw_kill:
        lda #0
        sta buf_a,x
fw_next:
        dex
fw_e2:  cpx #$ff
        beq +
        jmp fw_loop
+       rts

quad_bits: !byte 1, 2, 4, 8

; Rakete X zerplatzt in bis zu 16 Funken (inkl. sich selbst)
fw_explode:
        stx t6
        jsr rand
        and #3
        sta t7                  ; Palette
        lda #15
        sta t4                  ; Richtung
        ldy t6                  ; Quelle
fe_loop:
        ; freien Platz suchen (Rakete selbst zuerst)
        ldx t6
        lda buf_a,x
        bmi fe_found
        ldx #FW_MAX-1
-       lda buf_a,x
        beq fe_found
        dex
        bpl -
        jmp fe_done
fe_found:
        lda pa_0,y
        sta pa_0,x
        lda pa_1,y
        sta pa_1,x
        lda pa_2,y
        sta pa_2,x
        lda pa_3,y
        sta pa_3,x
        sty t5
        ldy t4
        lda fw_dxlo,y
        sta pa_4,x
        lda fw_dxhi,y
        sta pa_5,x
        lda fw_dylo,y
        sta pa_6,x
        lda fw_dyhi,y
        sta pa_7,x
        ldy t5
        jsr rand
        and #7
        clc
        adc #26
        sta buf_a,x
        lda t7
        sta buf_b,x
        dec t4
        bpl fe_loop
fe_done:
        ldx t6
        rts
