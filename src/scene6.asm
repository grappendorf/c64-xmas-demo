; ===========================================================================
;  Szene 6: Heilige Nacht. Zur zweiten Strophe von "Stille Nacht": der Stall
;  im Licht des Sterns, Hirten am Feuer, Engel ziehen ueber den Himmel.
;  Das Karaoke laeuft weiter (Routine aus Szene 4).
; ===========================================================================
; s_a Blitz-Zaehler Stern, s_d/s_e/s_g/s_m Karaoke
; buf_a Engel X lo, buf_b Engel X hi

ANGELS = 3

scene6_init:
        +copy night_scr, BACKSCR, 1000
        +copy night_col, BACKCOL, 1000
        +setcopper cop6
        lda #$ff
        sta s_e
        sta s_g
        lda #0
        sta s_d
        sta s_a
        lda #KNOTES1
        sta s_m
        rts

scene6_start:
        lda #1                  ; nur der Stern ist vergroessert
        sta $d017
        sta $d01d
        lda #<232
        sta spr_x
        lda #0
        sta spr_xh
        lda #48
        sta spr_y
        lda #7
        sta spr_col
        lda #SPR_STAR0
        sta spr_ptr
        ldx #ANGELS
-       lda angel_x0-1,x
        sta buf_a,x
        lda angel_xh0-1,x
        sta buf_b,x
        lda #1
        sta spr_col,x
        dex
        bne -
        lda #$0f
        sta spr_on
        rts

angel_x0:  !byte 20, 150, <280
angel_xh0: !byte 0, 0, >280
angel_y:   !byte 64, 92, 76

scene6_frame:
        jsr night_star
        jsr night_twinkle
        jsr night_beam
        jsr night_fire
        jsr night_angels
        jmp karaoke

; Stern dreht sich langsam und blitzt mit der Bassdrum weiss auf
night_star:
        lda scene_t
        lsr
        lsr
        lsr
        lsr
        and #3
        clc
        adc #SPR_STAR0
        sta spr_ptr
        lda evflags
        and #8
        beq +
        lda #6
        sta s_a
+       lda #7
        ldx s_a
        beq +
        dec s_a
        lda #1
+       sta spr_col
        rts

; Sterne funkeln: pro Frame bekommt ein zufaelliger Stern eine neue Farbe
night_twinkle:
        jsr rand
        cmp #NSTAR_COUNT
        bcs +
        tax
        lda nstar_lo,x
        sta p0
        lda nstar_hi,x
        sta p0+1
        jsr rand
        and #7
        tax
        lda twinkle_col,x
        ldy #0
        sta (p0),y
+       rts

twinkle_col: !byte 1, 1, 7, 3, 6, 1, 7, 3

; Lichtstrahl: helle Wellen laufen vom Stern zum Stall hinunter
night_beam:
        lda scene_t
        lsr
        lsr
        sta t0
        ldx #NBEAM_COUNT-1
-       lda nbeam_lo,x
        sta p0
        lda nbeam_hi,x
        sta p0+1
        lda nbeam_row,x
        sec
        sbc t0
        and #7
        cmp #2
        lda #15                 ; gelb (Multicolor)
        bcs +
        lda #9                  ; weiss (Multicolor)
+       ldy #0
        sta (p0),y
        dex
        bpl -
        rts

; Lagerfeuer flackert
night_fire:
        lda frame_lo
        and #3
        bne ++
        ldx #NFIRE_COUNT-1
-       lda nfire_lo,x
        sta p0
        lda nfire_hi,x
        sta p0+1
        jsr rand
        and #3
        tay
        lda fire_col,y
        ldy #0
        sta (p0),y
        dex
        bpl -
++      rts

fire_col: !byte 15, 10, 15, 9

; Engel ziehen von links nach rechts, wiegen sich und schlagen mit den Fluegeln
night_angels:
        ldx #ANGELS
na_loop:
        lda frame_lo
        and #1
        bne +
        inc buf_a,x
        bne +
        inc buf_b,x
+       lda buf_b,x
        beq +
        lda buf_a,x
        cmp #<368
        bcc +
        lda #0                  ; rechts raus -> links wieder rein
        sta buf_a,x
        sta buf_b,x
+       lda buf_a,x
        sta spr_x,x
        lda buf_b,x
        sta spr_xh,x
        ; wiegen
        txa
        asl
        asl
        asl
        asl
        asl
        asl
        clc
        adc scene_t
        tay
        lda sine,y
        lsr
        lsr
        lsr
        lsr
        clc
        adc angel_y-1,x
        sta spr_y,x
        ; Fluegelschlag
        stx t2
        lda scene_t
        lsr
        lsr
        lsr
        lsr
        clc
        adc t2
        and #1
        clc
        adc #SPR_ANGEL0
        sta spr_ptr,x
        dex
        bne na_loop
        rts
