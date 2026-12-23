; ===========================================================================
;  SID-Player: 3 Stimmen, Wellenform-Tabellen (Arpeggios, Drums),
;  Pulsbreiten-Modulation, Vibrato, Filter-Huellkurve, Hard-Restart
; ===========================================================================
HR_FRAMES = 2

sidoff: !byte 0, 7, 14
vbit:   !byte 1, 2, 4

; Musik ab Abschnitt A starten (0 = Anfang)
music_init_section:
        sta t0
        jsr sid_clear
        ldx #2
-       txa
        asl
        asl
        asl
        asl                     ; X*16 (Tabellen haben 16 Eintraege je Stimme)
        clc
        adc t0
        tay
        lda mus_sec_lo,y
        sta v_ptrlo,x
        lda mus_sec_hi,y
        sta v_ptrhi,x
        lda #1
        sta v_cnt,x
        lda #6
        sta v_dur,x
        lda #0
        sta v_ins,x
        sta v_wpos,x
        sta s_ad,x
        sta s_sr,x
        sta s_ctrl,x
        sta v_note,x
        lda #$fe
        sta v_gate,x
        lda #8
        sta v_pwhi,x
        dex
        bpl -
        lda #$30
        sta f_base
        lda #0
        sta f_env
        sta f_route
        sta lead_count
        sta kick_count
        lda #$10
        sta f_mode
        lda t0
        sta music_section
        lda #1
        sta music_on
        rts

music_play:
        lda music_on
        bne +
        rts
+       ldx #2
-       jsr voice_tick
        dex
        bpl -
        ; Filter
        lda f_env
        beq +
        sec
        sbc #4
        bcs ++
        lda #0
++      sta f_env
+       lda f_base
        clc
        adc f_env
        bcc +
        lda #$ff
+       sta $d416
        lda #0
        sta $d415
        lda f_route
        ora #$70                ; Resonanz maessig, sonst pfeift der Filter mit
        sta $d417
        lda digi_on             ; spielt eine Aufnahme, gehoert ihr das Register
        bne +
        lda f_mode
        ora #$0f
        sta $d418
+
        rts

; ---------------------------------------------------------------------------
voice_tick:
        dec v_cnt,x
        bne +
        jsr read_events
        jmp wave_step
+       lda v_cnt,x
        cmp #HR_FRAMES
        bne wave_step
        jsr peek_note
        bcc wave_step
        ; Hard-Restart: Gate aus, Huellkurve auf 0
        lda #0
        sta s_ad,x
        sta s_sr,x
        lda #$fe
        sta v_gate,x

wave_step:
        ldy v_wpos,x
        lda wt_wave,y
        cmp #$ff
        bne +
        lda wt_note,y
        tay
        lda wt_wave,y
+       and v_gate,x
        sta s_ctrl,x
        lda wt_note,y
        bmi +
        clc
        adc v_note,x
        jmp ++
+       and #$7f
++      cmp #96
        bcc +
        lda #95
+       iny
        sty pt0
        ldy v_ins,x
        sty pt1
        tay
        lda freq_lo,y
        sta tfl
        lda freq_hi,y
        sta tfh
        lda pt0
        sta v_wpos,x

        ; Vibrato
        ldy pt1
        lda ins_vspd,y
        beq novib
        lda v_vdel,x
        beq dovib
        dec v_vdel,x
        jmp novib
dovib:
        lda ins_vshift,y
        tay
        lda tfh
        cpy #0
        beq +
-       lsr
        dey
        bne -
+       sta vstep
        lda v_vdir,x
        bne vsub
        lda v_vacclo,x
        clc
        adc vstep
        sta v_vacclo,x
        lda v_vacchi,x
        adc #0
        sta v_vacchi,x
        jmp vcnt
vsub:   lda v_vacclo,x
        sec
        sbc vstep
        sta v_vacclo,x
        lda v_vacchi,x
        sbc #0
        sta v_vacchi,x
vcnt:   dec v_vcnt,x
        bne vadd
        ldy pt1
        lda ins_vspd,y
        asl
        sta v_vcnt,x
        lda v_vdir,x
        eor #1
        sta v_vdir,x
vadd:   lda tfl
        clc
        adc v_vacclo,x
        sta tfl
        lda tfh
        adc v_vacchi,x
        sta tfh
novib:
        ; Pulsbreite
        ldy pt1
        lda ins_pws,y
        beq nopw
        sta pt2
        lda v_pwdir,x
        bne pwdown
        lda v_pwlo,x
        clc
        adc pt2
        sta v_pwlo,x
        lda v_pwhi,x
        adc #0
        sta v_pwhi,x
        cmp #$0e
        bcc nopw
        lda #1
        sta v_pwdir,x
        jmp nopw
pwdown: lda v_pwlo,x
        sec
        sbc pt2
        sta v_pwlo,x
        lda v_pwhi,x
        sbc #0
        sta v_pwhi,x
        cmp #$02
        bcs nopw
        lda #0
        sta v_pwdir,x
nopw:
        ; in den SID schreiben
        ldy sidoff,x
        lda s_ad,x
        sta $d405,y
        lda s_sr,x
        sta $d406,y
        lda tfl
        sta $d400,y
        lda tfh
        sta $d401,y
        lda v_pwlo,x
        sta $d402,y
        lda v_pwhi,x
        sta $d403,y
        lda s_ctrl,x
        sta $d404,y
        rts

; ---------------------------------------------------------------------------
; Carry = naechstes Ereignis ist eine Note
peek_note:
        lda v_ptrlo,x
        sta mus_p
        lda v_ptrhi,x
        sta mus_p+1
        ldy #0
-       lda (mus_p),y
        cmp #$60
        bcc pk_yes
        cmp #$80
        bcc pk_no
        cmp #$ff
        beq pk_jump
        iny
        iny
        jmp -
pk_jump:
        iny
        lda (mus_p),y
        pha
        iny
        lda (mus_p),y
        sta mus_p+1
        pla
        sta mus_p
        ldy #0
        jmp -
pk_yes: sec
        rts
pk_no:  clc
        rts

; ---------------------------------------------------------------------------
read_events:
        lda v_ptrlo,x
        sta mus_p
        lda v_ptrhi,x
        sta mus_p+1
        ldy #0
re_loop:
        lda (mus_p),y
        iny
        cmp #$60
        bcc re_note
        beq re_rest
        cmp #$61
        beq re_done
        cmp #$80
        beq re_dur
        cmp #$81
        beq re_ins
        cmp #$82
        beq re_sect
        cmp #$83
        beq re_filt
        cmp #$84
        beq re_fmode
        cmp #$85
        beq re_drum
        cmp #$ff
        beq re_jump
        jmp re_loop
re_dur: lda (mus_p),y
        iny
        sta v_dur,x
        jmp re_loop
re_ins: lda (mus_p),y
        iny
        sta v_ins,x
        jmp re_loop
re_sect:
        lda (mus_p),y
        iny
        sta music_section
        lda #0
        sta lead_count
        sta kick_count
        jmp re_loop
re_filt:
        lda (mus_p),y
        iny
        sta f_base
        jmp re_loop
re_fmode:
        lda (mus_p),y
        iny
        sta f_mode
        jmp re_loop
re_drum:
        lda (mus_p),y
        iny
        sta drum_next
        jmp re_loop
re_jump:
        lda (mus_p),y
        pha
        iny
        lda (mus_p),y
        sta mus_p+1
        pla
        sta mus_p
        ldy #0
        jmp re_loop
re_rest:
        lda #$fe
        sta v_gate,x
        jmp re_done
re_note:
        pha
        jsr re_advance
        pla
        jmp start_note
re_done:
re_advance:
        tya
        clc
        adc mus_p
        sta v_ptrlo,x
        lda mus_p+1
        adc #0
        sta v_ptrhi,x
        lda v_dur,x
        sta v_cnt,x
        rts

start_note:                     ; A = Note, X = Stimme
        sta v_note,x
        ldy v_ins,x
        lda ins_ad,y
        sta s_ad,x
        lda ins_sr,y
        sta s_sr,x
        lda ins_wt,y
        sta v_wpos,x
        lda ins_pw,y
        sta v_pwhi,x
        lda #0
        sta v_pwlo,x
        sta v_pwdir,x
        sta v_vacclo,x
        sta v_vacchi,x
        sta v_vdir,x
        lda ins_vdel,y
        sta v_vdel,x
        lda ins_vspd,y
        sta v_vcnt,x
        lda #$ff
        sta v_gate,x
        cpx #0
        bne +
        lda ins_fenv,y
        sta f_env
        lda ins_flags,y
        and #1
        sta f_route
+       lda vbit,x
        ora vflag
        sta vflag
        lda ins_flags,y
        and #$38
        ora vflag
        sta vflag
        cpx #1
        bne +
        inc lead_count
+       lda ins_flags,y
        and #8
        beq +
        inc kick_count
+       lda drum_next
        beq ++
        cpx #2
        bne ++
        tay
        lda #0
        sta drum_next
        lda drum_flag-1,y
        ora vflag
        sta vflag
        cpy #1
        bne +
        inc kick_count
+       lda digi_ok
        beq +
        tya
        jmp digi_play
+       lda drum_wt-1,y         ; ohne Aufnahme: ganz kurzer Trommelklang,
        sta v_wpos,x            ; danach klingt der gezupfte Ton weiter
++      rts
drum_flag: !byte 8, 16, 32
drum_wt: !byte WT_DKICK, WT_DSNARE, WT_DHAT
