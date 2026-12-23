; ===========================================================================
;  Programm fuer das 1541-Laufwerk (laeuft dort ab $0500) und seine
;  Installation ueber die normalen Kernal-Befehle M-W / M-E
; ===========================================================================
; ($14 in der Zeropage des Laufwerks ist hier frei)
drv_code:
!pseudopc $0500 {
drv_begin:
        sei
        lda #0
        sta $1800
-       bit $1800
        bmi -                   ; ATN abwarten
drv_idle:
        cli                     ; Leerlauf: Motorsteuerung des ROMs arbeitet weiter
-       lda $1800
        and #4
        beq -                   ; wartet auf Anklopfen (CLK 0)
        sei
        lda #2
        sta $1800
-       lda $1800
        and #4
        bne -
        sta $1800               ; A = 0
        jsr drv_recv
        sta $06
        jsr drv_recv
        sta $07
        lda #2                  ; beschaeftigt
        sta $1800
        lda $1c00
        ora #8                  ; rote Lampe an
        sta $1c00
drv_read:
        lda #$80
        sta $00
        cli
-       lda $00
        bmi -
        sei
        cmp #1
        bne drv_read
        ldy #0
        sty $1800               ; bereit
drv_send:
        lda $0300,y
        sta $14
        ldx #4
--      lda #0
        lsr $14
        rol
        asl
        sta drv_o1+1
        lda #4
-       bit $1800
        beq -
drv_o1: lda #0
        sta $1800
        lda #0
        lsr $14
        rol
        asl
        sta drv_o2+1
        lda #4
-       bit $1800
        bne -
drv_o2: lda #0
        sta $1800
        dex
        bne --
        iny
        bne drv_send
        lda #4                  ; Schlusszeichen
-       bit $1800
        beq -
        sty $1800
-       bit $1800
        bne -
        lda $1c00
        and #$f7
        sta $1c00
        jmp drv_idle

drv_recv:
        ldx #4
-       lda $1800
        and #4
        beq -
        lda $1800
        lsr
        ror $14
--      lda $1800
        and #4
        bne --
        lda $1800
        lsr
        ror $14
        dex
        bne -
        lda $14
        rts
drv_end:
}
DRV_LEN = drv_end - drv_begin

; Laufwerksprogramm hochladen und starten. Carry gesetzt = kein Laufwerk
drv_install:
        lda #0
        sta $90
        lda #15
        ldx $ba
        bne +
        ldx #8
+       ldy #15
        jsr $ffba               ; SETLFS
        lda #2                  ; "I0": Diskette anmelden
        ldx #<drv_i0
        ldy #>drv_i0
        jsr $ffbd               ; SETNAM
        jsr $ffc0               ; OPEN
        bcs drv_fail
        ldx #15
        jsr $ffc9               ; CHKOUT
        bcs drv_fail
        lda $90
        bmi drv_fail
        lda #0
        sta drv_pos
drv_loop:
        ldx #15
        jsr $ffc9
        ldy #0
-       lda drv_mw,y
        jsr $ffd2
        iny
        cpy #3
        bne -
        lda drv_pos
        jsr $ffd2
        lda #5
        jsr $ffd2
        lda #32
        jsr $ffd2
        ldy #32
-       ldx drv_pos
        lda drv_code,x
        jsr $ffd2
        inc drv_pos
        dey
        bne -
        jsr $ffcc               ; CLRCHN fuehrt den Befehl aus
        lda $90
        bmi drv_fail
        lda drv_pos
        cmp #DRV_LEN
        bcc drv_loop
        ldx #15
        jsr $ffc9
        ldy #0
-       lda drv_me,y
        jsr $ffd2
        iny
        cpy #5
        bne -
        jsr $ffcc
        clc
        rts
drv_fail:
        jsr $ffcc
        sec
        rts
drv_pos: !byte 0
drv_i0: !text "I0"
drv_mw: !text "M-W"
drv_me: !text "M-E"
        !word $0500
!if DRV_LEN > 224 { !error "Laufwerksprogramm zu lang" }
