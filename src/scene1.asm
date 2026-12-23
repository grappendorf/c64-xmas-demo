; ===========================================================================
;  Szene 1: Winterdorf bei Nacht. Schnee in drei Ebenen (Zeichen nah/fern,
;  Sprite-Flocken davor), flackernde Fenster, Mond - und wer genau hinsieht,
;  sieht einen Schlitten vor dem Mond vorbeiziehen. Laufschrift unten.
; ===========================================================================
; s_a Feinscroll, s_b Farbversatz, s_c/s_d Silhouette X (16 Bit), s_e aktiv

FLAKES = 6

scene1_init:
        +copy village_scr, BACKSCR, 1000
        +copy village_col, BACKCOL, 1000
        +setcopper cop1
        lda #7
        sta s_a
        lda #0
        sta s_b
        sta s_e
        lda #<text_village
        sta txt_p
        sta txt_p2
        lda #>text_village
        sta txt_p+1
        sta txt_p2+1
        rts

scene1_start:
        ; Sprite 7 = Mond (vergroessert), 0 = Schlitten-Silhouette, 1..6 Flocken
        lda #$81                ; Mond und Silhouette vergroessert
        sta $d017
        sta $d01d
        lda #0
        sta $d01c
        sta $d01b
        lda #<(278)
        sta spr_x+7
        lda #>(278)
        sta spr_xh+7
        lda #62
        sta spr_y+7
        lda #SPR_MOON
        sta spr_ptr+7
        lda #7
        sta spr_col+7
        lda #0
        sta spr_y
        sta spr_col
        lda #SPR_SLEIGH_SIL
        sta spr_ptr
        ldx #FLAKES
-       jsr flake_new
        jsr rand
        sta spr_y,x
        dex
        bne -
        lda #$ff
        sta spr_on
        rts

; neue Flocke X (1..6) oben
flake_new:
        jsr rand
        sta buf_a,x             ; Basis-X (0..255) + 40
        jsr rand
        sta buf_b,x             ; Phase
        txa
        and #1
        sta buf_c,x             ; 0 gross (nah, schnell), 1 klein (fern, langsam)
        lda #30
        sta spr_y,x
        lda #1
        sta spr_col,x
        rts

scene1_frame:
        ldy #>CS1
        jsr snow_anim
        jsr village_scroller
        jsr village_windows
        jsr village_flakes
        jmp village_sleigh

village_scroller:
        lda s_a
        sec
        sbc #2
        bpl +
        and #7
        sta s_a
        lda #<(SCREEN + 24*40)
        sta p0
        lda #>(SCREEN + 24*40)
        sta p0+1
        jsr scroll_row_text
        jmp ++
+       sta s_a
++      lda s_a
        ora #$10
        sta cop1_scroll
        ; Regenbogenfarben
        inc s_b
        lda s_b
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

rainbow16:
        !byte 1, 7, 7, 3, 3, 5, 5, 3, 1, 7, 2, 2, 4, 4, 2, 7

village_windows:
        lda frame_lo
        and #3
        bne +++
        jsr rand
        cmp #WIN_COUNT
        bcs +++
        tax
        lda win_lo,x
        sta p0
        lda win_hi,x
        sta p0+1
        ldy #0
        lda (p0),y
        and #15
        cmp #15
        beq +
        lda #15                 ; Licht an (gelb, Multicolor)
        bne ++
+       jsr rand
        and #3
        bne +++                 ; meistens bleibt das Licht an
        lda #8                  ; Licht aus
++      sta (p0),y
+++     rts

village_flakes:
        ldx #FLAKES
vf_loop:
        ; fallen
        lda buf_c,x
        bne +
        lda spr_y,x
        clc
        adc #2
        jmp ++
+       lda frame_lo
        and #1
        clc
        adc spr_y,x
++      sta spr_y,x
        cmp #212                ; im Schnee landen, nicht ueber die Laufschrift fallen
        bcc +
        jsr flake_new
+       ; schaukeln
        inc buf_b,x
        lda buf_b,x
        tay
        lda sine,y
        lsr
        lsr
        lsr
        clc
        adc buf_a,x
        sta t0
        lda #0
        adc #0
        sta t1
        lda t0
        clc
        adc #24
        sta spr_x,x
        lda t1
        adc #0
        sta spr_xh,x
        ; drehen
        lda frame_lo
        lsr
        lsr
        lsr
        stx t2
        clc
        adc t2
        and #3
        ldy buf_c,x
        beq +
        ora #4
+       clc
        adc #SPR_FLAKE_BIG0
        sta spr_ptr,x
        dex
        bne vf_loop
        rts

; Der Schlitten vor dem Mond: nach ~14 Sekunden einmal quer
village_sleigh:
        lda s_e
        bne vs_fly
        lda scene_t+1
        cmp #3
        bne +
        lda #1
        sta s_e
        lda #<190
        sta s_c
        lda #>190
        sta s_d
+       rts
vs_fly:
        cmp #2
        beq +
        lda frame_lo
        and #1
        beq ++
        inc s_c
        bne ++
        inc s_d
++      lda s_c
        sta spr_x
        lda s_d
        sta spr_xh
        lda #63
        sta spr_y
        lda s_d
        beq +
        lda s_c
        cmp #<350
        bcc +
        lda #2
        sta s_e
        lda #0
        sta spr_y
+       rts
