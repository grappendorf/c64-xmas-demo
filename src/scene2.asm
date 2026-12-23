; ===========================================================================
;  Szene 2: Der Lichterbaum. Waechst von unten nach oben, dann tanzen die
;  Lichter: Wellen, Musik-Pegel (der Baum ist ein Equalizer!), Regenbogen,
;  Funkeln. Stern auf der Spitze dreht sich, Geschenke fallen vom Himmel.
; ===========================================================================
; s_a Wachstumszeile, s_b Timer, s_c fertig, s_d Modus, s_e Textfarbe
; buf_a[0..2] Pegel je Baumdrittel, buf_b/buf_c Geschenk-Tempo, s_f Geschenke aktiv

scene2_init:
        +copy tree_back_scr, BACKSCR, 1000
        +copy tree_back_col, BACKCOL, 1000
        +setcopper cop2
        lda #22
        sta s_a
        lda #0
        sta s_b
        sta s_c
        sta s_f
        sta buf_a
        sta buf_a+1
        sta buf_a+2
        rts

scene2_start:
        lda #0
        sta $d01b
        lda #$01                ; Stern vergroessert
        sta $d017
        sta $d01d
        lda #$f0                ; Geschenke multicolor
        sta $d01c
        lda #0
        sta $d025
        lda #1
        sta $d026
        lda #<160
        sta spr_x
        lda #0
        sta spr_xh
        sta spr_y
        lda #7
        sta spr_col
        ; Funkeln (1..3)
        ldx #3
-       lda #1
        sta spr_col,x
        lda #SPR_SPARKLE0
        sta spr_ptr,x
        lda #0
        sta spr_y,x
        dex
        bne -
        ; Geschenke (4..7)
        ldx #3
-       lda present_x,x
        sta spr_x+4,x
        lda #0
        sta spr_xh+4,x
        sta spr_y+4,x
        lda present_col,x
        sta spr_col+4,x
        lda #SPR_PRESENT
        sta spr_ptr+4,x
        dex
        bpl -
        lda #$ff
        sta spr_on
        rts

present_x:   !byte 112, 214, 140, 186
present_col: !byte 2, 4, 5, 7

scene2_frame:
        lda s_c
        bne +
        jmp tree_grow
+       jsr tree_lights
        jsr tree_star
        jsr tree_sparkles
        jsr tree_presents
        jmp tree_text

; ---------------------------------------------------------------------------
tree_grow:
        inc s_b
        lda s_b
        cmp #5
        bcc +++
        lda #0
        sta s_b
        ; Zeile s_a zeichnen (Baumdaten beginnen bei Bildschirmzeile 2)
        ldx s_a
        jsr row_ptrs
        lda s_a
        sec
        sbc #2
        tax
        lda row_lo,x
        clc
        adc #<tree_scr
        sta p2
        lda row_hi,x
        adc #>tree_scr
        sta p2+1
        lda row_lo,x
        clc
        adc #<tree_col
        sta p3
        lda row_hi,x
        adc #>tree_col
        sta p3+1
        ldy #39
-       lda (p2),y
        cmp #$ff
        beq +
        sta (p0),y
        lda (p3),y
        sta (p1),y
+       dey
        bpl -
        dec s_a
        lda s_a
        cmp #1
        bne +++
        lda #1
        sta s_c
+++     rts

; ---------------------------------------------------------------------------
light_pal_a:  !byte 10, 10, 15, 15, 9, 15, 10, 12, 12, 14, 14, 9, 15, 9, 10, 10
light_pal_b:  !byte 10, 15, 13, 11, 14, 12, 10, 15, 13, 11, 14, 12, 9, 15, 9, 13
vu_pal:       !byte 8, 10, 10, 12, 12, 15, 9, 9

tree_lights:
        ; Pegel aus der Musik
        lda evflags
        and #2
        beq +
        lda #7
        sta buf_a
+       lda evflags
        and #4
        beq +
        lda #6
        sta buf_a+1
+       lda evflags
        and #1
        beq +
        lda #7
        sta buf_a+2
+       lda frame_lo
        and #1
        bne ++
        ldx #2
-       lda buf_a,x
        beq +
        dec buf_a,x
+       dex
        bpl -
++      ; Modus: alle 512 Frames weiter
        lda scene_t+1
        lsr
        and #3
        sta s_d
        lda frame_lo
        lsr
        sta t3                  ; Phase
        ldx #0
tl_loop:
        lda light_lo,x
        sta p0
        lda light_hi,x
        sta p0+1
        lda s_d
        beq tl_wave
        cmp #1
        beq tl_vu
        cmp #2
        beq tl_rainbow
        ; Funkeln
        jsr rand
        and #15
        tay
        lda light_pal_b,y
        jmp tl_store
tl_wave:
        lda light_param,x
        sec
        sbc t3
        and #15
        tay
        lda light_pal_a,y
        jmp tl_store
tl_vu:
        ldy light_band,x
        lda buf_a,y
        tay
        lda vu_pal,y
        jmp tl_store
tl_rainbow:
        lda light_diag,x
        clc
        adc t3
        and #15
        tay
        lda light_pal_b,y
tl_store:
        ldy #0
        sta (p0),y
        inx
        cpx #LIGHT_COUNT
        bne tl_loop
        rts

; ---------------------------------------------------------------------------
tree_star:
        lda #46
        sta spr_y
        lda frame_lo
        lsr
        lsr
        and #3
        clc
        adc #SPR_STAR0
        sta spr_ptr
        lda evflags
        and #16
        beq +
        lda #1
        sta spr_col
        rts
+       lda frame_lo
        and #3
        bne +
        lda #7
        sta spr_col
+       rts

tree_sparkles:
        ldx #3
-       lda frame_lo
        clc
        adc sparkle_phase,x
        and #31
        lsr
        lsr
        lsr                     ; 0..3
        cmp #3
        bne +
        lda #1
+       clc
        adc #SPR_SPARKLE0
        sta spr_ptr,x
        lda frame_lo
        clc
        adc sparkle_phase,x
        and #31
        bne +
        ; neuer Ort ueber dem Baum
        jsr rand
        and #127
        clc
        adc #120
        sta spr_x,x
        jsr rand
        and #127
        clc
        adc #60
        sta spr_y,x
+       dex
        bne -
        rts
sparkle_phase: !byte 0, 0, 11, 22

tree_presents:
        ; alle 2 Sekunden faellt ein weiteres Geschenk
        lda s_f
        cmp #4
        bcs +
        lda scene_t
        and #127
        bne +
        ldx s_f
        lda #20
        sta spr_y+4,x
        lda #0
        sta buf_b,x
        inc s_f
+       ldx #0
tp_loop:
        cpx s_f
        beq tp_done
        inc buf_b,x             ; Tempo (vorzeichenbehaftet, positiv = nach unten)
        lda buf_b,x
        cmp #$80
        ror
        cmp #$80
        ror
        clc
        adc spr_y+4,x
        cmp #214
        bcc ++
        ; aufprallen
        lda buf_b,x
        bmi +
        cmp #8
        bcc +
        lsr
        eor #$ff
        clc
        adc #1
        sta buf_b,x
        lda #213
        jmp ++
+       lda #0
        sta buf_b,x
        lda #214
++      sta spr_y+4,x
        inx
        jmp tp_loop
tp_done:
        rts

tree_text:
        ldx #17
-       lda greet_text,x
        sta SCREEN + 11,x
        txa
        clc
        adc frame_lo
        lsr
        lsr
        and #15
        tay
        lda rainbow16,y
        sta COLRAM + 11,x
        dex
        bpl -
        rts

greet_text:
        !scr "merry christmas !!"
