; ===========================================================================
;  Szene 4: Die Plasma-Weihnachtskugel. Eine riesige Christbaumkugel haengt
;  am Faden und schwingt, in ihr wabert ein 3D-schattiertes Plasma.
;  Darunter: Stille-Nacht-Karaoke, Silbe fuer Silbe synchron zur Melodie.
; ===========================================================================
; s_a Versatz+5 (0..9), s_b alter Versatz, s_c Feinscroll
; s_d verarbeitete Noten, s_e aktuelle Zeile, s_g letzte Silbe
; buf_a..c ab PL: Plasma (die ersten 8 Plaetze gehoeren den Flocken)
; s_h/s_i/s_j Plasma-Phasen, s_k Neuzeichnen-Flag

PL = 8

scene4_init:
        lda #32
        ldx #0
        jsr back_clear
        ; Faden grau, Kappe gold
        ldx #39
-       lda #12
        sta BACKCOL,x
        lda #7
        sta BACKCOL+40,x
        dex
        bpl -
        +setcopper cop4
        lda #$ff
        sta s_b
        sta s_e
        sta s_g
        lda #0
        sta s_d
        sta s_m
        sta s_h
        sta s_i
        sta s_j
        rts

scene4_start:
        lda #$7e                ; Flocken hinter der Kugel
        sta $d01b
        ldx #FLAKES
-       jsr flake_new
        jsr rand
        sta spr_y,x
        dex
        bne -
        lda #$7e
        sta spr_on
        rts

scene4_frame:
        jsr bauble_swing
        lda s_k
        bne +
        jsr bauble_plasma
+       jsr karaoke
        jmp village_flakes

; ---------------------------------------------------------------------------
bauble_swing:
        lda scene_t
        asl
        tay
        lda sine,y
        lsr
        lsr
        sta t0
        lsr
        lsr
        clc
        adc t0                  ; 0..79
        sta t0
        and #7
        sta s_c
        sta cop4_swing          ; hires, 40 Spalten: $08 | fein
        lda cop4_swing
        ora #$08
        sta cop4_swing
        lda t0
        lsr
        lsr
        lsr
        sta s_a                 ; 0..9, 5 = Mitte
        lda #0
        sta s_k
        lda s_a
        cmp s_b
        beq +
        sta s_b
        jsr bauble_draw
        lda #1
        sta s_k
+       rts

; Kugel an Spalte s_a-5 zeichnen: Kartenspalten 8..31 kopieren
bauble_draw:
        ldx #0
--      jsr row_ptrs
        lda p0
        clc
        adc s_a
        sta p0
        bcc +
        inc p0+1
+       lda p0
        sec
        sbc #5
        sta p0
        bcs +
        dec p0+1
+       lda row_lo,x
        clc
        adc #<bauble_map
        sta p2
        lda row_hi,x
        adc #>bauble_map
        sta p2+1
        ldy #31
-       lda (p2),y
        sta (p0),y
        dey
        cpy #7
        bne -
        inx
        cpx #21
        bne --
        rts

; ---------------------------------------------------------------------------
bauble_plasma:
        ; Phasen
        lda s_h
        clc
        adc #5
        sta s_h
        lda s_i
        sec
        sbc #3
        sta s_i
        lda s_j
        clc
        adc #2
        sta s_j
        ; x-Puffer (22)
        ldx #21
        lda s_h
-       tay
        lda psine,y
        sta buf_a+PL,x
        tya
        clc
        adc #19
        dex
        bpl -
        ; y-Puffer (19)
        ldx #18
        lda s_i
-       tay
        lda psine,y
        sta buf_b+PL,x
        tya
        clc
        adc #23
        dex
        bpl -
        ; Diagonale (41)
        ldx #40
        lda s_j
-       tay
        lda psine,y
        sta buf_c+PL,x
        tya
        clc
        adc #12
        dex
        bpl -
        ; Farbtabelle je nach Zeit
        lda scene_t+1
        lsr
        and #3
        tax
        lda ctab_lo,x
        sta bp_ctab+1
        lda ctab_hi,x
        sta bp_ctab+2
        ; Zeilen
        lda #<bauble_shade
        sta bp_shade+1
        lda #>bauble_shade
        sta bp_shade+2
        lda #<(buf_c+PL)
        sta bp_diag+1
        lda #>(buf_c+PL)
        sta bp_diag+2
        ; Farbzeiger = COLRAM + 2*40 + 4 + s_a
        lda #<(COLRAM + 2*40 + 4)
        clc
        adc s_a
        sta bp_col+1
        lda #>(COLRAM + 2*40 + 4)
        adc #0
        sta bp_col+2
        lda #0
        sta t3
bp_row:
        ldy t3
        lda buf_b+PL,y
        sta bp_y+1
        ldx #21
        clc
bp_cell:
bp_shade:
        lda bauble_shade,x
        adc buf_a+PL,x
bp_diag:
        adc buf_c+PL,x
bp_y:
        adc #0
        tay
bp_ctab:
        lda ctab0,y
bp_col:
        sta COLRAM,x
        dex
        bpl bp_cell
        ; naechste Zeile
        lda bp_shade+1
        clc
        adc #22
        sta bp_shade+1
        bcc +
        inc bp_shade+2
+       inc bp_diag+1
        lda bp_col+1
        clc
        adc #40
        sta bp_col+1
        bcc +
        inc bp_col+2
+       inc t3
        lda t3
        cmp #19
        bne bp_row
        rts

ctab_lo: !byte <ctab0, <ctab1, <ctab2, <ctab3
ctab_hi: !byte >ctab0, >ctab1, >ctab2, >ctab3

; ---------------------------------------------------------------------------
karaoke:
        lda s_d
        cmp lead_count
        bcc +
        rts
+       clc
        adc s_m                 ; Versatz: zweite Strophe faengt bei KNOTES1 an
        cmp #KNOTES
        bcc +
        rts
+       tax
        inc s_d
        lda kar_map,x
        cmp #$ff
        beq karaoke
        sta t6                  ; Silbe
        tax
        lda kar_line,x
        cmp s_e
        beq +
        sta s_e
        jsr kar_draw_lines
        lda #$ff
        sta s_g
+       ; vorherige Silbe gelb
        ldx s_g
        cpx #$ff
        beq +
        lda #7
        jsr kar_color
+       ldx t6
        stx s_g
        lda #1
        jsr kar_color
        jmp karaoke

; Silbe X in Farbe A faerben (Zeile 22)
kar_color:
        sta t5
        lda kar_len,x
        sta t4
        ldy kar_col,x
        lda t5
-       sta COLRAM + 22*40,y
        iny
        dec t4
        bne -
        rts

kar_draw_lines:
        ; aktuelle Zeile in Zeile 22, naechste in Zeile 24
        lda s_e
        jsr kar_text_ptr
        ldy #39
-       lda (p2),y
        sta SCREEN + 22*40,y
        lda #12
        sta COLRAM + 22*40,y
        dey
        bpl -
        lda s_e
        clc
        adc #1
        cmp #KLINES
        bcc +
        ldy #39
        lda #32
-       sta SCREEN + 24*40,y
        dey
        bpl -
        rts
+       jsr kar_text_ptr
        ldy #39
-       lda (p2),y
        sta SCREEN + 24*40,y
        lda #11
        sta COLRAM + 24*40,y
        dey
        bpl -
        rts

kar_text_ptr:                   ; A = Zeile -> p2 = kar_text + A*40
        tax
        lda #<kar_text
        sta p2
        lda #>kar_text
        sta p2+1
        cpx #0
        beq +
-       lda p2
        clc
        adc #40
        sta p2
        bcc ++
        inc p2+1
++      dex
        bne -
+       rts
