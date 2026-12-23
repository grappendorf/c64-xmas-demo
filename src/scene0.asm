; ===========================================================================
;  Szene 0: "CHRISTMAS BASIC" tippt LOAD und RUN - dann faellt der ganze
;  Bildschirm in sich zusammen, die Buchstaben werden zu Schnee, Titel.
; ===========================================================================
; s_a Zustand, s_b Cursor-Spalte, s_c Cursor-Zeile, s_d Warten, s_e Tippmodus
; s_f Zaehler, s_g Buchstabe, cnt Partikelzahl, s_h fertige Partikel

scene0_init:
        +fill SCREEN, 32, 1000
        +fill COLRAM, 14, 1000
        +setcopper cop0
        lda #14
        sta cop0_border
        lda #6
        sta cop0_bg
        lda #<intro_script
        sta txt_p
        lda #>intro_script
        sta txt_p+1
        lda #0
        sta s_a
        sta s_b
        sta s_c
        sta s_d
        sta s_e
        sta music_on
        rts

scene0_frame:
        lda s_a
        bne +
        jmp intro_type
+       cmp #1
        bne +
        jmp intro_fall
+       cmp #2
        bne +
        jmp intro_melt
+       jmp intro_title

; ---------------------------------------------------------------------------
cursor_ptr:                     ; p0/p1 auf Cursorposition
        ldx s_c
        jsr row_ptrs
        ldy s_b
        rts

intro_type:
        lda s_d
        beq it_next
        dec s_d
        jsr cursor_ptr
        lda frame_lo
        and #16
        beq +
        lda #CH_FULL
        sta (p0),y
        lda #14
        sta (p1),y
        rts
+       lda #32
        sta (p0),y
        rts

it_next:
        ldy #0
        lda (txt_p),y
        cmp #$f0
        bcs it_ctrl
        ; Zeichen ausgeben
        pha
        jsr cursor_ptr
        pla
        sta (p0),y
        lda #14
        sta (p1),y
        inc s_b
        jsr it_adv
        lda s_e
        beq it_next
        jsr rand
        and #7
        clc
        adc #3
        sta s_d
        rts
it_ctrl:
        cmp #$f0
        bne +
        iny
        lda (txt_p),y
        sta s_d
        jsr it_adv
        jmp it_adv
+       cmp #$f1
        bne +
        jsr cursor_ptr
        lda #32
        sta (p0),y
        lda #0
        sta s_b
        inc s_c
        jsr it_adv
        jmp it_next
+       cmp #$f3
        bne +
        lda #0
        sta s_e
        jsr it_adv
        jmp it_next
+       cmp #$f4
        bne +
        lda #1
        sta s_e
        jsr it_adv
        jmp it_next
+       ; $FF: RUN -> Musik an, alles faellt
        jsr cursor_ptr
        lda #32
        sta (p0),y
        lda #0
        jsr music_init_section
        jsr intro_make_particles
        lda #1
        sta s_a
        rts

it_adv:
        inc txt_p
        bne +
        inc txt_p+1
+       rts

; ---------------------------------------------------------------------------
; Partikel: pa_0 Spalte, pa_1 Zeile, pa_2/3 Y (8.8), pa_4/5 Tempo, pa_6 Zeichen,
;           pa_7 Verzoegerung ($ff = gelandet)
intro_make_particles:
        lda #0
        sta cnt
        sta s_h
        ldx #39
-       sta buf_a,x
        dex
        bpl -
        lda #24
        sta t3                  ; Zeile
imp_row:
        ldx t3
        jsr row_ptrs
        ldy #0
imp_col:
        lda (p0),y
        cmp #32
        beq imp_skip
        ldx cnt
        bmi imp_skip
        sta pa_6,x
        tya
        sta pa_0,x
        lda t3
        sta pa_1,x
        sta pa_3,x
        lda #0
        sta pa_2,x
        sta pa_4,x
        sta pa_5,x
        ; Verzoegerung: untere Zeilen zuerst, je Spalte etwas versetzt
        lda #24
        sec
        sbc t3
        sta t4
        asl
        clc
        adc t4                  ; *3
        sta t4
        tya
        asl
        asl
        asl
        sty t5
        clc
        adc t5                  ; Spalte*9
        and #15
        clc
        adc t4
        adc #1
        sta pa_7,x
        inc cnt
imp_skip:
        iny
        cpy #40
        bne imp_col
        dec t3
        bpl imp_row
        rts

intro_fall:
        ldx #0
if_loop:
        cpx cnt
        bne +
        jmp if_done
+       lda pa_7,x
        cmp #$ff
        bne +
        jmp if_next
+       cmp #0
        beq if_move
        dec pa_7,x
        jmp if_next
if_move:
        lda pa_4,x              ; Schwerkraft
        clc
        adc #16
        sta pa_4,x
        bcc +
        inc pa_5,x
+       lda pa_2,x
        clc
        adc pa_4,x
        sta pa_2,x
        lda pa_3,x
        adc pa_5,x
        sta pa_3,x
        ; Zielzeile = 24 - Stapelhoehe
        ldy pa_0,x
        lda #24
        sec
        sbc buf_a,y
        sta t0
        lda pa_3,x
        cmp t0
        bcc if_draw
        ; gelandet
        lda t0
        sta pa_3,x
        lda buf_a,y
        clc
        adc #1
        sta buf_a,y
        lda #$ff
        sta pa_7,x
        inc s_h
if_draw:
        lda pa_3,x
        cmp pa_1,x
        bne +
        jmp if_next
+
        ; alte Position loeschen
        stx t6
        lda pa_1,x
        tax
        jsr row_ptrs
        ldx t6
        ldy pa_0,x
        lda #32
        sta (p0),y
        lda pa_3,x
        sta pa_1,x
        tax
        jsr row_ptrs
        ldx t6
        ldy pa_0,x
        lda pa_6,x
        sta (p0),y
        lda pa_7,x
        cmp #$ff
        beq +
        lda #1
        sta (p1),y
        jmp if_next
+       lda #3
        sta (p1),y
if_next:
        inx
        jmp if_loop
if_done:
        lda s_h
        cmp cnt
        bne +
        lda #2
        sta s_a
        lda #0
        sta s_f
+       rts

; ---------------------------------------------------------------------------
fade_border: !byte 14, 14, 6, 6, 11, 0, 0, 0
fade_bg:     !byte 6, 6, 6, 6, 6, 6, 0, 0

intro_melt:
        ; Farben ausblenden
        lda s_f
        lsr
        lsr
        lsr
        lsr
        cmp #8
        bcc +
        lda #7
+       tax
        lda fade_border,x
        sta cop0_border
        lda fade_bg,x
        sta cop0_bg
        ; Zeichen in den unteren Zeilen nach und nach zu Schnee machen
        ldx #17
--      jsr row_ptrs
        ldy #39
-       lda (p0),y
        cmp #32
        beq +
        cmp #CH_LUMP
        bcs +
        jsr rand
        and #15
        bne +
        jsr rand
        and #3
        ora #CH_LUMP
        sta (p0),y
        lda #1
        sta (p1),y
+       dey
        bpl -
        inx
        cpx #25
        bne --
        inc s_f
        lda s_f
        cmp #128
        bne +
        lda #3
        sta s_a
        lda #0
        sta s_f
        sta s_g
+       rts

; ---------------------------------------------------------------------------
title_cols: !byte 2, 8, 7, 1, 1, 7, 8, 2, 4, 6, 4, 2

intro_title:
        ; Farbwellen
        lda frame_lo
        lsr
        lsr
        sta t3
        ldx #3
        jsr title_color_rows
        ldx #9
        jsr title_color_rows
        ; alle 6 Frames ein neuer Buchstabe
        inc s_f
        lda s_f
        cmp #6
        bcc ++
        lda #0
        sta s_f
        lda s_g
        cmp #20
        bcs ++
        ldx s_g
        cpx #10
        bcs +
        ; Zeile 3, Spalte x*4 + 2
        txa
        asl
        asl
        clc
        adc #<(SCREEN + 3*40 + 2)
        sta p0
        lda #>(SCREEN + 3*40 + 2)
        adc #0
        sta p0+1
        lda intro_title1,x
        jmp +++
+       txa
        sec
        sbc #10
        tax
        asl
        asl
        clc
        adc #<(SCREEN + 9*40 + 2)
        sta p0
        lda #>(SCREEN + 9*40 + 2)
        adc #0
        sta p0+1
        lda intro_title2,x
+++     ldx #0
        stx t6
        jsr bigchar
        inc s_g
++      rts

title_color_rows:               ; X = erste Zeile, 4 Zeilen
        lda #4
        sta t4
--      jsr row_ptrs
        txa
        clc
        adc t3
        sta t5
        ldy #39
-       tya
        lsr
        lsr
        clc
        adc t5
        and #7
        stx t6
        tax
        lda title_cols,x
        ldx t6
        sta (p1),y
        dey
        bpl -
        inx
        dec t4
        bne --
        rts
