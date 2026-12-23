; ===========================================================================
;  Kern: Start, Raster-"Copper", Hauptschleife, Szenenwechsel, Hilfsroutinen
; ===========================================================================

!macro copy .src, .dst, .len {
        lda #<.src
        sta p0
        lda #>.src
        sta p0+1
        lda #<.dst
        sta p1
        lda #>.dst
        sta p1+1
        lda #<.len
        sta t0
        lda #>.len
        sta t1
        jsr memcpy
}

!macro fill .dst, .val, .len {
        lda #<.dst
        sta p1
        lda #>.dst
        sta p1+1
        lda #<.len
        sta t0
        lda #>.len
        sta t1
        lda #.val
        jsr memfill
}

!macro setcopper .list {
        lda #<.list
        sta cop_next
        lda #>.list
        sta cop_next+1
}

; ---------------------------------------------------------------------------
start:
        lda #3                  ; VIC-Bank 0 bleibt erst einmal
        sta ddv
        jsr drv_install         ; Programm ins Laufwerk (noch mit Kernal)
        ldx #0
        bcc +
        dex                     ; $ff = kein Laufwerk da
+       stx ld_state
        lda #0
        sta ld_dirok
start2: sei
        cld
        ldx #$ff
        txs
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0
        sta $d01a
        sta $d015
        lda #$ff
        sta $d019
        lda #$0b                ; Bild aus waehrend der Vorbereitung
        sta $d011
        lda #0
        sta $d020
        sta $d021

        lda #$35
        sta $01
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb

        ; ROM-Schrift (Zeichen 0..63) in alle Zeichensaetze kopieren
        lda #$33
        sta $01
        +copy $d000, CS0, 512
        +copy $d000, CS1, 512
        +copy $d000, CS2, 512
        +copy $d000, CS3, 512
        +copy $d000, CS4, 512
        ; Sprites unter den I/O-Bereich
        lda #$34
        sta $01
        +copy sprite_blob, SPRITES, 4096
        lda #$35
        sta $01
        +copy cs0_blob, CS0+$200, 1536
        +copy cs1_blob, CS1+$200, 1536
        +copy cs2_blob, CS2+$200, 1536
        +copy cs3_blob, CS3+$200, 1536
        +copy cs4_blob, CS4+$200, 1528

        ; VIC auf Bank 3
        lda $dd02
        ora #3
        sta $dd02
        lda #0
        sta ddv
        sta $dd00
        lda #D018_CS0
        sta $d018
        lda #$08
        sta $d016
        +fill SCREEN, 32, 1000
        +fill COLRAM, 14, 1000

        ; Variablen
        lda #0
        ldx #$10
-       sta $00,x
        inx
        cpx #$70
        bne -
        lda #$5a
        sta rnd
        lda #$1b
        sta d011v
        jsr digi_init
        jsr sid_clear
        jsr sprites_off

        lda #<cop_empty
        sta cop_next
        sta cop_ptr
        lda #>cop_empty
        sta cop_next+1
        sta cop_ptr+1
        lda #$ff
        sta cop_idx
        lda #FRAMELINE
        sta $d012
        lda #$1b
        sta $d011
        lda #1
        sta $d01a
        cli

        lda #0
        sta ovl_have
        sta ovl_want
        lda ld_dirok
        bne +
        jsr ld_request_dir      ; Inhaltsverzeichnis lesen, solange noch dunkel
        jsr ld_waitdone
+

        lda #START_SCENE
        bne +
        sta cur_section
        lda #<scene0_frame
        sta scene_frame_vec
        lda #>scene0_frame
        sta scene_frame_vec+1
        jsr scene0_init
        lda #1
        sta scene_run
        jmp mainloop
+       ; Testmodus: Musik an den Abschnitt spulen und Szene starten
!ifdef DISK_SCENE {             ; liegt auf der Diskette
        lda #10-START_SCENE
        jsr ld_request
-       jsr ld_poll
        lda ld_done
        bmi -
        lda #START_SCENE
        sta ovl_have
        sta ovl_want
}
        lda #START_SCENE
        sta cur_section
        jsr music_init_section
        lda cur_section
        jsr trans_start
        jmp mainloop

; Vierte Stimme: Trommel-Aufnahmen ueber das Lautstaerkeregister.
; Der Zeitgeber laeuft genau 4 Rasterzeilen lang (252 Takte), der NMI faellt
; darum immer in dieselben Zeilen - und die Raster-Listen machen dort Platz.
nmi:
        pha
nmi_rd: lda digi_end
        bmi +
        sta $d418
        inc nmi_rd+1
        bne ++
        inc nmi_rd+2
++      lda $dd0d
        pla
        rti
+       lda #$01                ; Ende: NMI wieder aus
        sta $dd0d
        lda $dd0d
        lda #0
        sta digi_on
        pla
        rti

digi_init:                      ; Interrupts sind gesperrt
        lda #0
        sta digi_on
        sta drum_next
        ; Welcher SID? Die Baureihen starten ihre Saegezahnwelle verschieden
-       lda $d012
        cmp #$ff
        bne -
        lda #$ff
        sta $d412
        sta $d40e
        sta $d40f
        lda #$20
        sta $d412
        lda $d41b
        and #1
        sta sid_old
        sta digi_ok
        lda #0
        sta $d412
        ; Zeitgeber auf den Bildaufbau einrasten
        lda #<251
        sta $dd04
        lda #>251
        sta $dd05
        ldx #129                ; Zeile 129 = 1 (mod 4)
        lda #$11
-       cpx $d012
        bne -
        sta $dd0e
        rts

; Trommel A (1 Kick, 2 Snare, 3 Schellen) abspielen, nur aus dem Player (IRQ)
digi_play:
        tay
        lda #$01
        sta $dd0d
        lda digi_lo-1,y
        sta nmi_rd+1
        lda digi_hi-1,y
        sta nmi_rd+2
        lda #1
        sta digi_on
        lda $dd0d
        lda #$81
        sta $dd0d
        rts
digi_lo: !byte <digi_kick, <digi_snare, <digi_hat
digi_hi: !byte >digi_kick, >digi_snare, >digi_hat
digi_end: !byte $ff

; ---------------------------------------------------------------------------
; Hauptschleife
; ---------------------------------------------------------------------------
mainloop:
-       lda frame_flag
        bne +
        jsr ld_poll             ; nichts zu tun: ein Byte von der Diskette holen
        jmp -
+       lda #0
        sta frame_flag
        ; Ereignisse aus dem Player abholen
        sei
        lda vflag
        sta evflags
        lda #0
        sta vflag
        cli
        jsr frame_work
        jmp mainloop

frame_work:
        lda trans_state
        beq +
        jmp trans_step
+       lda music_section
        cmp cur_section
        beq +
        cmp #7                  ; 7 und 8 kommen von der Diskette:
        bcc ++                  ; nur zeigen, wenn sie schon da sind
        cmp ovl_have
        bne +
++      sta cur_section
        jmp trans_start
+       jsr ovl_tick
        inc scene_t
        bne +
        inc scene_t+1
+       jsr scene_frame
        jmp spr_commit

; Welche Szene von der Diskette wird als naechste gebraucht? Rechtzeitig holen
ovl_tick:
        ldx cur_section
        lda scene_want,x
        beq ovl_rts
        cmp ovl_have
        beq ovl_rts
        cmp ovl_want
        bne ovl_new
        lda ld_done             ; schon fertig?
        bmi ovl_rts
        lda ovl_want
        sta ovl_have
ovl_rts:
        rts
ovl_new:
        ldx ld_state
        bne ovl_rts             ; Lader noch beschaeftigt oder kein Laufwerk
        sta ovl_want
        stx ovl_have
        eor #$ff                ; Datei = 10 - Szene (8 -> 2, 7 -> 3)
        sec
        adc #10
        jmp ld_request
;                 0  1  2  3  4  5  6  7  8
scene_want: !byte 8, 8, 8, 7, 8, 8, 8, 0, 0

scene_frame:
        jmp (scene_frame_vec)

scene_frame_vec:
        !word do_rts
do_rts:
        rts

; ---------------------------------------------------------------------------
; Raster-IRQ: arbeitet eine Liste (Zeile, Register, Wert) ab
; ---------------------------------------------------------------------------
irq:
        pha
        txa
        pha
        tya
        pha
        lda #$01
        sta $d019
        ldy cop_idx
        cpy #$ff
        bne cop_loop
        jmp frame_irq

cop_loop:
        lda (cop_ptr),y         ; Zeile
        cmp #$ff
        beq cop_end
        cmp cop_last
        beq cop_same
        sta cop_last
        tax
        dex
        iny
        lda (cop_ptr),y
        sta cop_smc+1
        iny
        lda (cop_ptr),y
        iny
-       cpx $d012
        bcc cop_store           ; schon vorbei: sofort schreiben
        bne -
        ldx #COP_DELAY          ; bis ans Ende der Vorzeile warten
--      dex
        bne --
cop_store:
cop_smc:
        sta $d000
        jmp cop_next_entry
cop_same:
        iny
        lda (cop_ptr),y
        sta cop_smc2+1
        iny
        lda (cop_ptr),y
        iny
cop_smc2:
        sta $d000
cop_next_entry:
        lda (cop_ptr),y
        cmp #$fe
        bcs cop_spec
        sec
        sbc $d012
        cmp #5
        bcc cop_loop            ; zu nah: gleich weiter
        cmp #$80
        bcs cop_loop            ; schon vorbei: gleich weiter
        lda (cop_ptr),y
        sec
        sbc #3
        sta $d012
        sty cop_idx
        jmp irq_exit
cop_spec:
        bne cop_end             ; $ff = Ende, $fe = Sprites umsetzen
        jmp cop_mux
cop_end:
        lda $d012               ; letzter Eintrag ganz unten? Dann direkt weiter
        cmp #249
        bcs frame_irq
        lda #FRAMELINE
        sta $d012
        lda #$ff
        sta cop_idx
irq_exit:
        pla
        tay
        pla
        tax
        pla
        rti

frame_irq:
-       lda $d012               ; ab Zeile 251 darf $d011 zurueck auf 25 Zeilen
        cmp #249
        beq -
        cmp #250
        beq -
        ; neue Liste uebernehmen und ersten Eintrag vorbereiten
        lda cop_next
        sta cop_ptr
        lda cop_next+1
        sta cop_ptr+1
        lda #$ff
        sta cop_last
        ldy #0
        sty cop_idx
        lda (cop_ptr),y
        cmp #$ff
        bne +
        lda #$ff
        sta cop_idx
        lda #FRAMELINE+3
+       sec
        sbc #3
        sta $d012
        ; Schneekugel schuetteln
        lda shake
        beq +
        jsr rand
        and #7
        ora #$18
        sta $d011
        lda frame_lo
        and #1
        beq ++
        dec shake
        jmp ++
+       lda d011v
        sta $d011
++      inc frame_lo
        bne +
        inc frame_hi
+       lda #1
        sta frame_flag
        jsr music_play
        jmp irq_exit

cop_empty:
        !byte $ff

cop_mux:                        ; alle 8 Sprites neu einsetzen (Zone aus der Liste)
        iny
        lda (cop_ptr),y
        iny
        tax
        !for .i, 0, 7 {
                lda mz_x+.i,x
                sta $d000+2*.i
                lda mz_y+.i,x
                sta $d001+2*.i
                lda mz_p+.i,x
                sta SPRPTR+.i
                lda mz_c+.i,x
                sta $d027+.i
        }
        lda mz_h,x
        sta $d010
        lda mz_h+1,x
        sta $d01c
        jmp cop_next_entry

; ---------------------------------------------------------------------------
; Szenenwechsel ("Schneekugel"): zuschneien, neue Szene aufbauen, freiraeumen
; ---------------------------------------------------------------------------
trans_start:                    ; A = neue Szene
        sta next_scene
        lda ddv
        beq +
        jsr vic_home            ; Bild-Szene noch nicht aufgeraeumt?
+
        lda #0
        sta scene_run
        sta trans_cnt
        sta trans_cnt+1
        lda #1
        sta trans_state
        sta lfsr
        lda #0
        sta lfsr+1
        lda #30
        sta shake
        rts

vic_home:                       ; VIC zurueck auf Bank 3 und Textmodus
        lda #$1b
        sta d011v
        sta $d011
        lda #0
        sta ddv
        sta $dd00
        lda #$08
        sta $d016
        lda #D018_CS0
        sta $d018
        rts

trans_step:
        cmp #1
        beq trans_cover
        cmp #2
        bne +
        jmp trans_init
+       jmp trans_reveal

trans_cover:
        ldx #64
-       jsr lfsr_next
        bcs +
        ldy #0
        lda rnd
        and #1
        ora #CH_BLIZ_A
        sta (p0),y
        lda #1
        sta (p1),y
+       jsr rand
        dex
        bne -
        jsr trans_count
        bcc +
        lda #CH_BLIZ_A          ; Zelle 0 erzeugt das LFSR nie
        sta SCREEN
        lda #1
        sta COLRAM
        lda #2
        sta trans_state
+       rts

trans_init:
        jsr sprites_off
        jsr spr_commit
        lda #0
        sta $d017
        sta $d01d
        sta $d01c
        sta $d01b
        lda #0
        sta scene_t
        sta scene_t+1
        lda next_scene
        asl
        tax
        lda scene_frames,x
        sta scene_frame_vec
        lda scene_frames+1,x
        sta scene_frame_vec+1
        lda scene_inits,x
        sta t0
        lda scene_inits+1,x
        sta t1
        jsr jmp_t0
        lda #3
        sta trans_state
        lda #1
        sta lfsr
        lda #0
        sta lfsr+1
        sta trans_cnt
        sta trans_cnt+1
        rts

jmp_t0:
        jmp (t0)

trans_reveal:
        lda #0
        sta $d01c
        ldx #64
-       jsr lfsr_next
        bcs +
        ldy #0
        lda p0+1
        and #3
        ora #>BACKSCR
        sta p2+1
        lda p0
        sta p2
        lda (p2),y
        sta (p0),y
        lda p2+1
        ora #>BACKCOL
        sta p2+1
        lda (p2),y
        sta (p1),y
+       dex
        bne -
        jsr trans_count
        bcc +
        lda BACKSCR
        sta SCREEN
        lda BACKCOL
        sta COLRAM
        lda #0
        sta trans_state
        sta shake
        lda #1
        sta scene_run
        lda next_scene
        asl
        tax
        lda scene_starts,x
        sta t0
        lda scene_starts+1,x
        sta t1
        jmp (t0)
+       rts

trans_count:                    ; trans_cnt += 64, Carry = fertig (>= 1023)
        lda trans_cnt
        clc
        adc #64
        sta trans_cnt
        bcc +
        inc trans_cnt+1
+       lda trans_cnt+1
        cmp #4
        rts

; naechster LFSR-Wert -> p0 = SCREEN+i, p1 = COLRAM+i, Carry = ausserhalb (>= 1000)
lfsr_next:
        lsr lfsr+1
        ror lfsr
        bcc +
        lda lfsr+1
        eor #$02
        sta lfsr+1
        lda lfsr
        eor #$40
        sta lfsr
+       lda lfsr
        sta p0
        sta p1
        lda lfsr+1
        cmp #3
        bcc +
        bne ++
        lda lfsr
        cmp #$e8
        bcs ++
        lda lfsr+1
+       ora #>SCREEN
        sta p0+1
        lda lfsr+1
        ora #>COLRAM
        sta p1+1
        clc
        rts
++      sec
        rts

; Szenen-Tabellen
scene_inits:
        !word scene0_init, scene1_init, scene2_init, scene3_init, scene4_init, scene5_init, scene6_init, OVL_ENTRY, OVL_ENTRY
scene_frames:
        !word scene0_frame, scene1_frame, scene2_frame, scene3_frame, scene4_frame, scene5_frame, scene6_frame, OVL_ENTRY+3, OVL_ENTRY+3
scene_starts:
        !word do_rts, scene1_start, scene2_start, scene3_start, scene4_start, scene5_start, scene6_start, OVL_ENTRY+6, OVL_ENTRY+6

; ---------------------------------------------------------------------------
; Hilfsroutinen
; ---------------------------------------------------------------------------
memcpy:                         ; p0 -> p1, t0/t1 Bytes
        ldy #0
        ldx t1
        beq +
-       lda (p0),y
        sta (p1),y
        iny
        bne -
        inc p0+1
        inc p1+1
        dex
        bne -
+       ldx t0
        beq +
-       lda (p0),y
        sta (p1),y
        iny
        dex
        bne -
+       rts

memfill:                        ; A -> p1, t0/t1 Bytes
        ldy #0
        ldx t1
        beq +
-       sta (p1),y
        iny
        bne -
        inc p1+1
        dex
        bne -
+       ldx t0
        beq +
-       sta (p1),y
        iny
        dex
        bne -
+       rts

rand:
        lda rnd
        asl
        bcc +
        eor #$1d
+       sta rnd
        rts

sid_clear:
        ldx #$18
        lda #0
-       sta $d400,x
        dex
        bpl -
        rts

sprites_off:
        lda #0
        sta spr_on
        ldx #7
-       sta spr_x,x
        sta spr_xh,x
        sta spr_y,x
        dex
        bpl -
        rts

spr_commit:
        lda #0
        sta t7
        ldx #7
-       txa
        asl
        tay
        lda spr_x,x
        sta $d000,y
        lda spr_y,x
        sta $d001,y
        lda spr_xh,x
        lsr
        rol t7
        lda spr_ptr,x
        sta SPRPTR,x
        lda spr_col,x
        sta $d027,x
        dex
        bpl -
        lda t7
        sta $d010
        lda spr_on
        sta $d015
        rts

; Zeilenadressen
row_lo:
!for r, 0, 24 { !byte <(r*40) }
row_hi:
!for r, 0, 24 { !byte >(r*40) }

; Bildschirmzeiger p0 = SCREEN + Zeile X*40, p1 = COLRAM + Zeile X*40
row_ptrs:
        lda row_lo,x
        sta p0
        sta p1
        lda row_hi,x
        ora #>SCREEN
        sta p0+1
        lda row_hi,x
        clc
        adc #>COLRAM
        sta p1+1
        rts

; dasselbe fuer den Hintergrundpuffer: p0 = BACKSCR + X*40, p1 = BACKCOL + X*40
back_ptrs:
        lda row_lo,x
        sta p0
        sta p1
        lda row_hi,x
        clc
        adc #>BACKSCR
        sta p0+1
        lda row_hi,x
        clc
        adc #>BACKCOL
        sta p1+1
        rts

; Hintergrundpuffer loeschen: Zeichen A, Farbe X
back_clear:
        pha
        txa
        pha
        lda #<BACKCOL
        sta p1
        lda #>BACKCOL
        sta p1+1
        lda #<1000
        sta t0
        lda #>1000
        sta t1
        pla
        jsr memfill
        lda #<BACKSCR
        sta p1
        lda #>BACKSCR
        sta p1+1
        lda #<1000
        sta t0
        lda #>1000
        sta t1
        pla
        jmp memfill

; Schnee-Zeichen animieren (fallen lassen). Y = Hi-Byte des Zeichensatzes
snow_anim:
        sty p0+1
        lda #<(CH_SNOW_NA*8)
        sta p0
        lda p0+1
        clc
        adc #>(CH_SNOW_NA*8)
        sta p0+1
        ; nahe Flocken (2 Zeichen) jedes Frame eine Zeile nach unten
        ldx #2
--      ldy #7
        lda (p0),y
        sta t0
-       dey
        lda (p0),y
        iny
        sta (p0),y
        dey
        bne -
        lda t0
        sta (p0),y
        lda p0
        clc
        adc #8
        sta p0
        dex
        bne --
        ; ferne Flocken jedes zweite Frame
        lda frame_lo
        and #1
        bne +++
        ldx #2
--      ldy #7
        lda (p0),y
        sta t0
-       dey
        lda (p0),y
        iny
        sta (p0),y
        dey
        bne -
        lda t0
        sta (p0),y
        lda p0
        clc
        adc #8
        sta p0
        dex
        bne --
+++     ; Wind: ab und zu die nahen Flocken seitlich verschieben
        lda frame_lo
        and #15
        bne +
        lda p0
        sec
        sbc #32
        sta p0
        ldy #15
-       lda (p0),y
        lsr
        bcc ++
        ora #$80
++      sta (p0),y
        dey
        bpl -
+       rts

; Text-Laufschrift: eine Zeile (Zeilenadresse in p0) um ein Zeichen nach links,
; neues Zeichen aus (txt_p) rechts einfuegen. Text endet mit 0.
scroll_row_text:
        ldy #0
-       iny
        lda (p0),y
        dey
        sta (p0),y
        iny
        cpy #39
        bne -
        ldy #0
        lda (txt_p),y
        bne +
        lda txt_p2
        sta txt_p
        lda txt_p2+1
        sta txt_p+1
        lda (txt_p),y
+       ldy #39
        sta (p0),y
        inc txt_p
        bne +
        inc txt_p+1
+       rts

; Grosser Buchstabe aus 2x2-Bloecken: A = Bildschirmcode, p0 = Ziel (4x4 Zellen)
; t6 = 0 normal, 16 = invertiert (CH_IBLOCK)
bigchar:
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
        sta t4                  ; Zeile 0..3
--      ldy t4
        tya
        asl
        tay
        lda (p2),y              ; obere Pixelzeile
        sta t2
        iny
        lda (p2),y              ; untere Pixelzeile
        sta t3
        ldx #0                  ; Spalte 0..3
-       lda #0
        asl t2
        rol
        asl t2
        bcc +
        ora #2
+       asl t3
        bcc +
        ora #4
+       asl t3
        bcc +
        ora #8
+       ; Bit0 kam von oben links (erstes asl): steht schon in Bit 0
        clc
        adc #CH_BLOCK
        adc t6
        sta t5
        txa
        tay
        lda t5
        sta (p0),y
        inx
        cpx #4
        bne -
        lda p0
        clc
        adc #40
        sta p0
        bcc +
        inc p0+1
+       inc t4
        lda t4
        cmp #4
        bne --
        rts
