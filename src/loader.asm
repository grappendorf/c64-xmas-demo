; ===========================================================================
;  Hintergrund-Lader: ein eigenes Programm laeuft im 1541-Laufwerk, der C64
;  holt sich die Bytes haeppchenweise, wann immer er gerade nichts zu tun hat.
;
;  Leitungen: CLK = Takt (nur der C64), DATA = Daten. ATN bleibt in Ruhe.
;  Alles laeuft ueber Pegel, darum darf der C64 jederzeit unterbrochen werden
;  (Raster-IRQ, Digi-NMI, Sprites, Badlines) - es wird nur langsamer.
; ===========================================================================
; ld_state: 0 Ruhe, 1 anklopfen, 2 auf Antwort warten, 3 Auftrag senden,
;           4 Laufwerk liest, 5 Bytes holen, $ff kein Laufwerk
ld_reset:
        lda #0
        sta ld_state
        sta ld_done
        rts

; Datei A (Verzeichnisplatz 0..7) im Hintergrund laden
ld_request:
        sta ld_file
        lda ld_state
        bmi +
        lda #$ff
        sta ld_done
        ldx ld_file
        lda ld_tab_t,x
        sta ld_t
        lda ld_tab_s,x
        sta ld_s
        lda #1
        sta ld_first
        sta ld_state
        lda #0
        sta ld_dir
+       rts

; Verzeichnis lesen (Spur 18, Sektor 1): merkt sich Spur/Sektor der Dateien
ld_request_dir:
        lda ld_state
        bmi +
        lda #18
        sta ld_t
        lda #1
        sta ld_s
        sta ld_dir
        sta ld_state
+       rts

; ein Haeppchen Arbeit (hoechstens etwa 700 Takte), kehrt immer sofort zurueck
ld_poll:
        ldx ld_state
        beq ld_rts
        bmi ld_rts
        dex
        beq ld_knock
        dex
        beq ld_ack
        dex
        beq ld_cmd
        dex
        beq ld_busy
        jmp ld_getbyte
ld_rts: rts

ld_knock:
        lda ddv
        ora #$10                ; CLK auf 0: anklopfen
        sta $dd00
        bne ld_next
ld_ack:
        bit $dd00
        bmi ld_rts              ; DATA noch 1
        lda ddv
        sta $dd00               ; CLK wieder 1
ld_next:
        inc ld_state
        rts
ld_cmd:
        bit $dd00
        bpl ld_rts              ; DATA noch 0
        lda ld_t
        jsr ld_sendbyte
        lda ld_s
        jsr ld_sendbyte
        lda ddv
        sta $dd00               ; DATA loslassen
        jsr ld_wait
        jsr ld_wait
        jsr ld_wait
        lda #0
        sta ld_y
        beq ld_next
ld_busy:
        bit $dd00
        bpl ld_rts              ; liest noch
        bmi ld_next

ld_sendbyte:
        sta ld_tmp
        ldx #4
-       lda #0
        lsr ld_tmp
        bcc +
        lda #$20
+       ora ddv
        sta $dd00               ; erst Daten ...
        ora #$10
        sta $dd00               ; ... dann Takt
        jsr ld_wait
        jsr ld_wait
        lda #$10
        lsr ld_tmp
        bcc +
        lda #$30
+       ora ddv
        sta $dd00
        and #$ef
        sta $dd00
        jsr ld_wait
        jsr ld_wait
        dex
        bne -
        rts

ld_wait:                        ; 20 Takte samt jsr/rts
        nop
        nop
        nop
        nop
ld_wait12:                      ; 12 Takte
        rts

; Ein Byte in 8 Taktflanken. Das Laufwerk antwortet spaetestens 16 Takte nach
; einer Flanke; der C64 darf dazwischen beliebig lange unterbrochen werden.
ld_getbyte:
!for i, 1, 4 {
        lda ddv
        ora #$10
        sta $dd00
        jsr ld_wait12
        nop
        lda $dd00
        asl
        ror ld_tmp
        lda ddv
        sta $dd00
        jsr ld_wait12
        nop
        lda $dd00
        asl
        ror ld_tmp
}
        lda ld_tmp
        eor #$ff
        ldy ld_y
        inc ld_y
        ldx ld_dir
        bne ld_dirbyte
        cpy #2
        bcs ld_data
        cpy #0
        bne +
        sta ld_t                ; naechste Spur (0 = letzter Sektor)
        rts
+       sta ld_s                ; naechster Sektor bzw. letztes gueltiges Byte
        rts
ld_data:
        ldx ld_first
        beq ld_store
        cpy #3
        beq +
        sta ld_dst              ; Ladeadresse
        rts
+       sta ld_dst+1
        dec ld_first
        rts
ld_store:
        ldx ld_t
        bne +
        cpy ld_s
        beq +
        bcs ld_skip             ; hinter dem Dateiende
+
!ifdef BOOT {
        ldx b_wr                ; der Bootlader entpackt selbst
        sta b_buf,x
        inc b_wr
} else {
        ldx #0
        sta (ld_dst,x)
}
        inc ld_dst
        bne ld_skip
        inc ld_dst+1
ld_skip:
        cpy #$ff
        bne ld_rts2
        ; Sektor fertig
        jsr ld_finish
        lda ld_t
        beq +
        lda #1                  ; naechsten Sektor holen
        sta ld_state
        rts
+       lda ld_file
        sta ld_done
ld_rts2:
        rts

ld_dirbyte:
        pha
        tya
        and #31
        tax
        tya
        lsr
        lsr
        lsr
        lsr
        lsr
        cpx #3
        beq +
        cpx #4
        beq ++
        pla
        cpy #$ff
        bne ld_rts2
ld_finish:                      ; Schlusszeichen: Laufwerk laesst DATA los
        lda ddv
        ora #$10
        sta $dd00
        jsr ld_wait
        jsr ld_wait
        lda ddv
        sta $dd00
        jsr ld_wait
        lda #0
        sta ld_state
        rts
+       tax
        pla
        sta ld_tab_t,x
        rts
++      tax
        pla
        sta ld_tab_s,x
        rts

; blockierend warten, bis der Auftrag erledigt ist. Nach etwa 3 Sekunden ohne
; Antwort gilt das Laufwerk als nicht vorhanden (ld_state = $ff)
ld_waitdone:
        lda #0
        sta ld_dst
        lda #$50
        sta ld_dst+1
-       jsr ld_poll
        lda ld_state
        beq +
        bmi +
        inc ld_dst
        bne -
        inc ld_dst+1
        bne -
        lda ddv
        sta $dd00
        lda #$ff
        sta ld_state
+       lda #0
        sta ld_done
        rts
