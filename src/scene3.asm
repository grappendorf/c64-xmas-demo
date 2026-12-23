; ===========================================================================
;  Szene 3: Schlittenfahrt ueber eine Parallax-Landschaft (4 Ebenen mit
;  eigener Geschwindigkeit, eigenen Farben). Rentiere galoppieren, hinter
;  dem Schlitten eine Spur aus Sternenstaub. Sterne funkeln zu den Glocken.
; ===========================================================================
; s_a..s_d Feinscroll A..D, s_e..s_h Kartenspalte A..D
; buf_a/buf_b/buf_c Positionsverlauf (x lo, x hi, y), s_i/s_j Schlitten X, s_k Y

!macro shiftband .r0, .n {
        ldx #0
-
!for r, .r0, .r0 + .n - 1 {
        lda SCREEN + r*40 + 1,x
        sta SCREEN + r*40,x
}
        inx
        cpx #39
        bne -
}

scene3_init:
        ; Himmel
        ldx #0
-       lda land_sky,x
        sta BACKSCR,x
        lda #7
        sta BACKCOL,x
        inx
        bne -
-       lda land_sky+256,x
        sta BACKSCR+256,x
        lda #7
        sta BACKCOL+256,x
        inx
        cpx #(280-256)
        bne -
        ; Baender aus den Karten (Spalten 0..39)
        lda #<land_a
        sta p2
        lda #>land_a
        sta p2+1
        ldx #7
        lda #5
        ldy #14
        jsr band_fill
        lda #<land_b
        sta p2
        lda #>land_b
        sta p2+1
        ldx #12
        lda #4
        ldy #13
        jsr band_fill
        lda #<land_c
        sta p2
        lda #>land_c
        sta p2+1
        ldx #16
        lda #5
        ldy #13
        jsr band_fill
        lda #<land_d
        sta p2
        lda #>land_d
        sta p2+1
        ldx #21
        lda #4
        ldy #11
        jsr band_fill
        +setcopper cop3
        lda #7
        sta s_a
        sta s_b
        sta s_c
        sta s_d
        lda #0
        sta s_e
        sta s_f
        sta s_g
        sta s_h
        rts

; X = erste Zeile, A = Zeilenzahl, Y = Farbe, p2 = Karte (64 breit)
band_fill:
        sta t3
        sty t4
--      jsr back_ptrs
        ldy #39
-       lda (p2),y
        sta (p0),y
        lda t4
        sta (p1),y
        dey
        bpl -
        lda p2
        clc
        adc #64
        sta p2
        bcc +
        inc p2+1
+       inx
        dec t3
        bne --
        rts

scene3_start:
        lda #$0f
        sta $d01c
        sta $d017               ; Gespann doppelt so gross
        sta $d01d
        lda #0
        sta $d025
        lda #1
        sta $d026
        lda #9
        sta spr_col
        sta spr_col+1
        lda #2
        sta spr_col+2
        sta spr_col+3
        lda #SPR_SLEIGH_L
        sta spr_ptr+2
        lda #SPR_SLEIGH_R
        sta spr_ptr+3
        lda #$ff
        sta spr_on
        rts

scene3_frame:
        jsr land_scroll
        jsr sleigh_move
        jsr sleigh_dust
        jmp land_stars

; ---------------------------------------------------------------------------
land_scroll:
        ; Band A: 1 Pixel alle 4 Frames
        lda frame_lo
        and #3
        bne +
        dec s_a
        bpl +
        lda #7
        sta s_a
        +shiftband 7, 5
        lda #<land_a
        ldx #7
        ldy #5
        inc s_e
        jsr band_newcol_e
+       ; Band B: 1 Pixel alle 2 Frames
        lda frame_lo
        and #1
        bne +
        dec s_b
        bpl +
        lda #7
        sta s_b
        +shiftband 12, 4
        inc s_f
        lda s_f
        ldx #12
        ldy #4
        jsr band_newcol_b
+       ; Band C: 1 Pixel pro Frame
        dec s_c
        bpl +
        lda #7
        sta s_c
        +shiftband 16, 5
        inc s_g
        jsr band_newcol_c
+       ; Band D: 2 Pixel pro Frame
        lda s_d
        sec
        sbc #2
        sta s_d
        bpl +
        and #7
        sta s_d
        +shiftband 21, 4
        inc s_h
        jsr band_newcol_d
+       lda s_a
        ora #$10
        sta cop3_sa
        lda s_b
        ora #$10
        sta cop3_sb
        lda s_c
        ora #$10
        sta cop3_sc
        lda s_d
        ora #$10
        sta cop3_sd
        rts

band_newcol_e:
        lda #<land_a
        sta p2
        lda #>land_a
        sta p2+1
        lda s_e
        ldx #7
        ldy #5
        jmp band_newcol
band_newcol_b:
        lda #<land_b
        sta p2
        lda #>land_b
        sta p2+1
        lda s_f
        ldx #12
        ldy #4
        jmp band_newcol
band_newcol_c:
        lda #<land_c
        sta p2
        lda #>land_c
        sta p2+1
        lda s_g
        ldx #16
        ldy #5
        jmp band_newcol
band_newcol_d:
        lda #<land_d
        sta p2
        lda #>land_d
        sta p2+1
        lda s_h
        ldx #21
        ldy #4
; A = Kartenversatz, X = erste Zeile, Y = Zeilenzahl, p2 = Karte
band_newcol:
        clc
        adc #39
        and #63
        sta t3
        sty t4
--      jsr row_ptrs
        ldy t3
        lda (p2),y
        ldy #39
        sta (p0),y
        lda p2
        clc
        adc #64
        sta p2
        bcc +
        inc p2+1
+       inx
        dec t4
        bne --
        rts

; ---------------------------------------------------------------------------
sleigh_move:
        ; x = 24 + sine(t) * 3/8, y = 46 + sine(2t+64)/8
        lda scene_t
        tay
        lda sine,y
        lsr
        lsr
        sta t0
        lsr
        clc
        adc t0
        clc
        adc #24
        sta s_i
        lda #0
        adc #0
        sta s_j
        lda scene_t
        asl
        clc
        adc #64
        tay
        lda sine,y
        lsr
        lsr
        lsr
        clc
        adc #42
        sta s_k
        ; Schlitten
        lda s_i
        sta spr_x+2
        lda s_j
        sta spr_xh+2
        lda s_k
        sta spr_y+2
        sta spr_y+3
        lda s_i
        clc
        adc #48
        sta spr_x+3
        lda s_j
        adc #0
        sta spr_xh+3
        ; Rentiere
        lda s_i
        clc
        adc #100
        sta spr_x+1
        lda s_j
        adc #0
        sta spr_xh+1
        lda s_i
        clc
        adc #150
        sta spr_x
        lda s_j
        adc #0
        sta spr_xh
        lda frame_lo
        lsr
        lsr
        lsr
        and #1
        tax
        clc
        adc #SPR_REINDEER0
        sta spr_ptr
        txa
        eor #1
        clc
        adc #SPR_REINDEER0
        sta spr_ptr+1
        lda s_k
        sec
        sbc #4
        sec
        sbc spr_ptr
        clc
        adc #SPR_REINDEER0
        sta spr_y
        lda s_k
        sec
        sbc #4
        sec
        sbc spr_ptr+1
        clc
        adc #SPR_REINDEER0
        sta spr_y+1
        ; Verlauf merken
        lda frame_lo
        and #31
        tax
        lda s_i
        sta buf_a,x
        lda s_j
        sta buf_b,x
        lda s_k
        sta buf_c,x
        rts

dust_delay: !byte 3, 7, 11, 15
dust_cols:  !byte 1, 7, 3, 1, 7, 1, 3, 7

sleigh_dust:
        ldx #3
-       lda frame_lo
        sec
        sbc dust_delay,x
        and #31
        tay
        lda buf_a,y
        sec
        sbc #10
        sta spr_x+4,x
        lda buf_b,y
        sbc #0
        sta spr_xh+4,x
        txa
        asl
        asl
        clc
        adc buf_c,y
        clc
        adc #12
        sta spr_y+4,x
        lda frame_lo
        lsr
        lsr
        stx t0
        clc
        adc t0
        and #3
        clc
        adc #SPR_SPARKLE0
        sta spr_ptr+4,x
        lda frame_lo
        lsr
        clc
        adc t0
        and #7
        tay
        lda dust_cols,y
        sta spr_col+4,x
        dex
        bpl -
        rts

star_cols: !byte 1, 7, 3, 6, 1, 7, 4, 6

land_stars:
        jsr rand
        cmp #LSTAR_COUNT
        bcs +
        tax
        lda lstar_lo,x
        sta p0
        lda lstar_hi,x
        sta p0+1
        jsr rand
        and #7
        tax
        lda star_cols,x
        ldy #0
        sta (p0),y
+       ; zur Glocke blitzen drei Sterne weiss
        lda evflags
        and #2
        beq +++
        lda #3
        sta t5
--      jsr rand
        and #15
        cmp #LSTAR_COUNT
        bcs +
        tax
        lda lstar_lo,x
        sta p0
        lda lstar_hi,x
        sta p0+1
        lda #1
        ldy #0
        sta (p0),y
+       dec t5
        bne --
+++     rts
