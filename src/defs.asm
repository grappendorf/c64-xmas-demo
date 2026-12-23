; ---------------------------------------------------------------------------
; XMAS64 - Speicheraufteilung und Variablen
; ---------------------------------------------------------------------------
; VIC-Bank 3 ($C000-$FFFF)
SCREEN   = $c000          ; sichtbarer Bildschirm
CS0      = $c800          ; Schrift + Bloecke (Intro, Finale)
SPRITES  = $d000          ; 64 Sprites unter dem I/O-Bereich
CS1      = $e000          ; Dorf
CS2      = $e800          ; Baum
CS3      = $f000          ; Landschaft
CS4      = $f800          ; Weihnachtskugel
COLRAM   = $d800
BACKSCR  = $b800          ; Hintergrundpuffer fuer Szenenwechsel
BACKCOL  = $bc00
SPRPTR   = SCREEN + $3f8

D018_CS0 = $02
D018_CS1 = $08
D018_CS2 = $0a
D018_CS3 = $0c
D018_CS4 = $0e

FRAMELINE = 250           ; Rasterzeile fuer Musik + Frame-Takt
COP_DELAY = 10            ; Warteschleife: Schreiben am Ende der Vorzeile

; ---------------------------------------------------------------------------
; Zeropage
; ---------------------------------------------------------------------------
t0 = $02
t1 = $03
t2 = $04
t3 = $05
t4 = $06
t5 = $07
t6 = $08
t7 = $09
p0 = $0a                  ; 16-Bit Zeiger
p1 = $0c
p2 = $0e
p3 = $40

cop_ptr     = $10
cop_idx     = $12
cop_last    = $13
cop_next    = $14
frame_flag  = $16
frame_lo    = $17
frame_hi    = $18
shake       = $19
d011v       = $1a
rnd         = $1b
cur_section = $1d
trans_state = $1e
next_scene  = $1f
lfsr        = $20
trans_cnt   = $22
scene_t     = $24         ; Frames seit Szenenstart (16 Bit)
scene_run   = $26         ; 1 = Szene laeuft (nicht im Uebergang)
irq_t0      = $27
irq_p       = $28         ; 16 Bit, nur im IRQ
vflag       = $2a         ; Ereignisse aus dem Player (Bit0 Bass,1 Lead,2 Stimme3,3 Kick,4 Snare,5 Hihat)
lead_count  = $2b
kick_count  = $2c
music_section = $2d
music_on    = $2e
vsid        = $2f
tfl         = $30
tfh         = $31
vstep       = $32
f_base      = $33
f_env       = $34
f_route     = $35
f_mode      = $36
mus_p       = $37         ; 16 Bit
evflags     = $39         ; vom Hauptprogramm abgeholte Ereignisse
pt0         = $3a         ; Hilfsvariablen nur fuer den Player (IRQ)
pt1         = $3b
pt2         = $3c

; Szenen-Variablen ab $50 (jede Szene nutzt sie anders)
s_a  = $50
s_b  = $51
s_c  = $52
s_d  = $53
s_e  = $54
s_f  = $55
s_g  = $56
s_h  = $57
s_i  = $58
s_j  = $59
s_k  = $5a
s_l  = $5b
s_m  = $5c
s_n  = $5d
s_o  = $5e
s_p  = $5f
s_q  = $60
s_r  = $61
s_s  = $62
s_t  = $63
s_u  = $64
s_v  = $65
s_w  = $66
s_x  = $67
txt_p  = $68              ; 16 Bit Textzeiger (Laufschrift)
txt_p2 = $6a              ; 16 Bit zweiter Textzeiger
cnt  = $6c
txt_q  = $6e              ; 16 Bit dritter Textzeiger
txt_q2 = $70
ld_dst = $72              ; 16 Bit Zieladresse des Laders
ld_tmp = $74
ddv    = $75              ; Grundwert fuer $dd00 (VIC-Bank)

; ---------------------------------------------------------------------------
; Variablen im RAM ($0200-$07ff, gehoert nicht zur Datei)
; ---------------------------------------------------------------------------
; Player (je 3 Bytes)
v_ptrlo   = $0200
v_ptrhi   = $0203
v_cnt     = $0206
v_dur     = $0209
v_ins     = $020c
v_note    = $020f
v_wpos    = $0212
v_pwlo    = $0215
v_pwhi    = $0218
v_pwdir   = $021b
v_vdel    = $021e
v_vacclo  = $0221
v_vacchi  = $0224
v_vcnt    = $0227
v_vdir    = $022a
v_gate    = $022d
s_flo     = $0230
s_fhi     = $0233
s_ctrl    = $0236
s_ad      = $0239
s_sr      = $023c

; Sprite-Schatten
spr_x     = $0240
spr_xh    = $0248
spr_y     = $0250
spr_ptr   = $0258
spr_col   = $0260
spr_on    = $0268         ; 1 Byte: $d015

; Hintergrund-Lader (wird beim Start nicht geloescht: der Bootlader setzt es)
ld_state  = $0270
ld_done   = $0271         ; $ff = laedt noch, sonst Nummer der fertigen Datei
ld_file   = $0272
ld_t      = $0273
ld_s      = $0274
ld_first  = $0275
ld_dir    = $0276
ld_dirok  = $0277         ; 1 = Verzeichnis schon vom Bootlader gelesen
ld_y      = $0278
ld_tab_t  = $0280         ; Spur/Sektor der Dateien 0..7
ld_tab_s  = $0288
ovl_have  = $0290         ; welche Szene liegt gerade im Nachladebereich
ovl_want  = $0291         ; welche wird gerade geladen (0 = keine)
digi_on   = $0292         ; 1 = gerade spielt eine Aufnahme
digi_ok   = $0293         ; 1 = Aufnahmen moeglich (alter SID, Takt frei)
sid_old   = $0294         ; 1 = 6581, 0 = 8580
drum_next = $0295         ; Trommel, die mit der naechsten Note kommt

; allgemeine Puffer
buf_a     = $0300         ; 64 Bytes
buf_b     = $0340         ; 64 Bytes
buf_c     = $0380         ; 64 Bytes
buf_d     = $03c0         ; 64 Bytes

; Partikel (Intro: Zeichen, Finale: Feuerwerk), je 128 Eintraege
pa_0      = $0400
pa_1      = $0480
pa_2      = $0500
pa_3      = $0580
pa_4      = $0600
pa_5      = $0680
pa_6      = $0700
pa_7      = $0780

; Nachladebereich: dort liegen beim Start Zeichensaetze und Sprites. Sind sie
; an ihrem Platz, kommen hier Szenen von der Diskette hin.
OVL       = $2000
OVL_END   = $5000
OVL_ENTRY = $4000         ; Sprungtabelle der nachgeladenen Szene
