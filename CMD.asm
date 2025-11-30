; ============================================================
;  CMD.asm 
; ============================================================

.MODEL SMALL
.STACK 100h

.DATA
; ============================================================
; Start
; ============================================================
START_MSG    DB 'Enter command in small letters only:',0Dh,0Ah,'$'
PROMPT_MSG   DB '--> ','$'
EXIT_MSG     DB 'Exiting program...',0Dh,0Ah,'$'
CRLF         DB 0Dh,0Ah,'$'

DATE_MSG     DB 'Current date: $'
TIME_MSG     DB 'Current time: $'

DAYS         DB 'Sun$Mon$Tue$Wed$Thu$Fri$Sat$'
MONTHS       DB 'Jan$Feb$Mar$Apr$May$Jun$Jul$Aug$Sep$Oct$Nov$Dec$'

; ============================================================
; INPUT (Arrow history one level)
; ============================================================
buffer          DB 50 DUP('$')      ; Current input ends with '$'
history         DB 50 DUP('$')      ; Last command
temp_buffer     DB 50 DUP('$')      ; Saved current input for Down restore
has_history     DB 0                ; 0=no history, 1=has history
showing_history DB 0                ; 0=current input, 1=history shown
input_len       DB 0                ; 0..49
temp_len        DB 0                ; saved length

CMD            DB 50 DUP('$')
CMD_LEN        DW 0

; ============================================================
; COMMAND NAMES
; ============================================================
EXIT_CMD     DB 'exit$'
CLEAR_CMD    DB 'clear$'
HELP_CMD     DB 'help$'
DATE_CMD     DB 'date$'
TIME_CMD     DB 'time$'
PRINT_CMD    DB 'print$'
CALC_CMD     DB 'calc$'
GAME_CMD     DB 'game$'

; External Files
HELPFILE     DB 'HELP.TXT',0
HELP_CHAR    DB ?

; ============================================================
; INT CALCULATOR
; ============================================================
CALC_RESULT  DB 'Result: $'
CALC_ERROR   DB 'Error: Invalid format. Use: calc <num1> <op> <num2>',0Dh,0Ah,'$'
DIV_ZERO_ERR DB 'Error: Division by zero!',0Dh,0Ah,'$'

NUM1         DW ?
NUM2         DW ?
RESULT       DW ?
OPERATOR     DB ?
IS_NEGATIVE  DB 0

; ============================================================
; GAME (WORDLE)
; ============================================================
filename       DB 'txt.txt',0
fileHandle     DW 0
fileBuffer     DB 512 DUP(0)
bytesRead      DW 0

reserved       DB 20 DUP(?)        ; secret word (max 20)
hintBuffer     DB 200 DUP(0)
wordLength     DW 0

wordCount      DW 0
wordOffsets    DW 50 DUP(0)
hintOffsets    DW 50 DUP(0)

dash_line      DB '--------------------------------------------------',10,13,'$'
nl             DB 10,13,'$'

tutor_line1    DB ' This is wordle game : ',10,13,'$'
tutor_line2    DB '   Word length: $'
tutor_line3    DB '   The color will appear below each letter to Reveal your accuracy.',10,13,'$'
tutor_line4    DB '           Red (r)      --> not exist .',10,13,'$'
tutor_line5    DB '           Yellow (y)   --> exist but not in the right place.',10,13,'$'
tutor_line6    DB '           Green (g)    --> exist and in the right place.',10,13,'$'
tutor_line7    DB ' Ready to guess your first one !!!!!!',10,13,'$'

msg2           DB 'enter your guess: $'
victory        DB 'VICTORY! The word is guessed! $'
hint_usage     DB ' Press ? for hint, ESC to surrender, Backspace to delete, Enter to submit',10,13,'$'

play_again_msg DB 'Play again? (Y/N): $'
goodbye_msg    DB 'Thanks for playing! Goodbye!$'
invalid_len_msg DB 'Invalid length! Word length is: $'
hint           DB ' Hint : $'

; Surrender
surrender_msg     DB 'Press ESC to surrender and reveal the word',10,13,'$'
surrender_confirm DB 'Are you sure you want to surrender? (Y/N): $'
word_was_msg      DB 'The word was: $'
surrender_exit    DB 'Returning to main menu...',10,13,'$'

; File errors
fileerrmsg     DB 'Error opening or reading txt.txt',10,13,'$'
badfilemsg     DB 'File format invalid or no secret words found.',10,13,'$'

; ============================================================
; ASCII ART (WORDLE)
; ============================================================
w_art1  DB '  _        _   $'
w_art2  DB ' | |      | |  $'
w_art3  DB ' | |  __  | |  $'
w_art4  DB ' | | |  | | |  $'
w_art5  DB ' | | |  | | |  $'
w_art6  DB '   \/    \/    $'

o_art1  DB '   ____    $'
o_art2  DB '  / __ \   $'
o_art3  DB ' | |  | |  $'
o_art4  DB ' | |  | |  $'
o_art5  DB ' | |__| |  $'
o_art6  DB '  \____/   $'

r_art1  DB '  _____   $'
r_art2  DB ' |  __ \  $'
r_art3  DB ' | |__) | $'
r_art4  DB ' |  _  /  $'
r_art5  DB ' | | \ \  $'
r_art6  DB ' |_|  \_\ $'

d_art1  DB '  _____   $'
d_art2  DB ' |  __ \  $'
d_art3  DB ' | |  | | $'
d_art4  DB ' | |  | | $'
d_art5  DB ' | |__| | $'
d_art6  DB ' |_____/  $'

l_art1  DB '  _       $'
l_art2  DB ' | |      $'
l_art3  DB ' | |      $'
l_art4  DB ' | |      $'
l_art5  DB ' | |____  $'
l_art6  DB ' |______| $'

e_art1  DB '  ______  $'
e_art2  DB ' |  ____| $'
e_art3  DB ' | |__    $'
e_art4  DB ' |  __|   $'
e_art5  DB ' | |____  $'
e_art6  DB ' |______| $'


.CODE
JUMPS

; ============================================================
; COMMANDS SUMMARY (Based on MAIN order)
; ============================================================
; exit  : INT 21h(09h), INT 21h(4Ch)
; clear : INT 10h(0600h), INT 10h(02h)
; help  : INT 21h(3Dh/3Fh/3Eh), INT 21h(02h)
; date  : INT 21h(2Ah), PRINT_TWO_DIGITS, PRINT_YEAR_4, INT 21h(02h)
; time  : INT 21h(2Ch), PRINT_TWO_DIGITS, INT 21h(02h)
; print : INT 21h(02h)
; calc  : SKIP_SPACES, PARSE_NUMBER, PRINT_SIGNED_NUMBER, INT 21h(09h)
; game  : GAME_PROC -> READ_FILE_AND_PARSE/GET_RANDOM/SELECT_WORD,
;                 PRINT_TUTORIAL/PRINT_NUMBER/NEWLINE/UNDER_LINE,
;                 PRINT_COLORED_GUESS/PRINT_COLORED_CHAR, ASK_PLAY_AGAIN
; ============================================================


; ============================================================
; INPUT/OUTPUT UTILITIES
; ============================================================
strlen_dollar PROC            ; SI -> string, out CL = len
    PUSH AX
    XOR CX, CX
sd_l:
    MOV AL, [SI]
    CMP AL, '$'
    JE  sd_done
    INC SI
    INC CX
    JMP sd_l
sd_done:
    POP AX
    RET
strlen_dollar ENDP

copy_string PROC              ; copy SI -> DI including '$'
    PUSH SI
    PUSH DI
cs_l:
    MOV AL, [SI]
    MOV [DI], AL
    INC SI
    INC DI
    CMP AL, '$'
    JNE cs_l
    POP DI
    POP SI
    RET
copy_string ENDP

compare_strings PROC          ; SI vs DI, ZF=1 if equal
    PUSH SI
    PUSH DI
cmp_l:
    MOV AL, [SI]
    MOV BL, [DI]
    CMP AL, BL
    JNE cmp_ne
    CMP AL, '$'
    JE  cmp_eq
    INC SI
    INC DI
    JMP cmp_l
cmp_eq:
    XOR AX, AX
    JMP cmp_done
cmp_ne:
    MOV AX, 1
cmp_done:
    POP DI
    POP SI
    RET
compare_strings ENDP

clear_input_line PROC         ; clears only input_len chars on screen
    PUSH AX
    PUSH CX
    PUSH DX
    XOR CX, CX
    MOV CL, input_len
    JCXZ cil_done
cil_loop:
    MOV AH, 02h
    MOV DL, 08h
    INT 21h
    MOV DL, ' '
    INT 21h
    MOV DL, 08h
    INT 21h
    LOOP cil_loop
cil_done:
    POP DX
    POP CX
    POP AX
    RET
clear_input_line ENDP

sync_input_ptr PROC           ; buffer ends with '$' -> update input_len and DI=end
    PUSH SI
    LEA SI, buffer
    CALL strlen_dollar
    MOV input_len, CL
    LEA DI, buffer
    XOR AX, AX
    MOV AL, input_len
    ADD DI, AX
    POP SI
    RET
sync_input_ptr ENDP

get_input PROC
    LEA DI, buffer
    MOV BYTE PTR [DI], '$'
    MOV input_len, 0
    MOV showing_history, 0

input_loop:
    MOV AH, 00h
    INT 16h                   ; AL=ascii, AH=scan

    CMP AH, 48h
    JE  up_arrow
    CMP AH, 50h
    JE  down_arrow

    CMP AL, 0Dh
    JE  done_input
    CMP AL, 08h
    JE  backspace_key

    ; normal char
    MOV BL, AL
    MOV AL, input_len
    CMP AL, 49
    JAE input_loop

    ; echo
    MOV AH, 02h
    MOV DL, BL
    INT 21h

    ; store
    MOV AL, BL
    MOV [DI], AL
    INC DI
    INC input_len
    MOV BYTE PTR [DI], '$'
    MOV showing_history, 0
    JMP input_loop

backspace_key:
    CMP input_len, 0
    JE  input_loop

    MOV AH, 02h
    MOV DL, 08h
    INT 21h
    MOV DL, ' '
    INT 21h
    MOV DL, 08h
    INT 21h

    DEC DI
    DEC input_len
    MOV BYTE PTR [DI], '$'
    MOV showing_history, 0
    JMP input_loop

up_arrow:
    CMP has_history, 0
    JE  input_loop

    CMP showing_history, 0
    JNE show_hist

    ; save current to temp_buffer
    LEA SI, buffer
    LEA DI, temp_buffer
    CALL copy_string
    LEA SI, temp_buffer
    CALL strlen_dollar
    MOV temp_len, CL

show_hist:
    CALL clear_input_line

    MOV AH, 09h
    LEA DX, history
    INT 21h

    LEA SI, history
    LEA DI, buffer
    CALL copy_string

    CALL sync_input_ptr
    MOV showing_history, 1
    JMP input_loop

down_arrow:
    CMP showing_history, 1
    JNE input_loop

    CALL clear_input_line

    MOV AH, 09h
    LEA DX, temp_buffer
    INT 21h

    LEA SI, temp_buffer
    LEA DI, buffer
    CALL copy_string

    MOV AL, temp_len
    MOV input_len, AL
    LEA DI, buffer
    XOR AH, AH
    ADD DI, AX
    MOV BYTE PTR [DI], '$'

    MOV showing_history, 0
    JMP input_loop

done_input:
    MOV BYTE PTR [DI], '$'
    RET
get_input ENDP

save_to_history PROC
    LEA SI, buffer
    CMP BYTE PTR [SI], '$'
    JE  sth_done

    LEA DI, history
    CALL compare_strings
    JE  sth_done

    LEA SI, buffer
    LEA DI, history
    CALL copy_string
    MOV has_history, 1
sth_done:
    RET
save_to_history ENDP


; ============================================================
; SHELL HELPERS (calc/date/time)
; ============================================================
SKIP_SPACES PROC
    PUSH AX
ss_l:
    MOV AL, [SI]
    CMP AL, ' '
    JNE ss_done
    INC SI
    JMP ss_l
ss_done:
    POP AX
    RET
SKIP_SPACES ENDP

PARSE_NUMBER PROC
    PUSH BX
    PUSH CX
    PUSH DX

    XOR AX, AX
    XOR BX, BX
    XOR CX, CX
    MOV IS_NEGATIVE, 0

    MOV BL, [SI]
    CMP BL, '-'
    JNE pn_digit
    MOV IS_NEGATIVE, 1
    INC SI

pn_digit:
    MOV BL, [SI]
    CMP BL, '0'
    JB  pn_done
    CMP BL, '9'
    JA  pn_done

    SUB BL, '0'
    MOV DX, 10
    IMUL DX
    ADD AX, BX

    INC SI
    INC CX
    JMP pn_digit

pn_done:
    CMP CX, 0
    JE  pn_err
    CMP IS_NEGATIVE, 1
    JNE pn_ok
    NEG AX
pn_ok:
    CLC
    JMP pn_exit
pn_err:
    STC
pn_exit:
    POP DX
    POP CX
    POP BX
    RET
PARSE_NUMBER ENDP

PRINT_SIGNED_NUMBER PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    CMP AX, 0
    JGE psn_pos
    MOV AH, 02h
    MOV DL, '-'
    INT 21h
    NEG AX

psn_pos:
    MOV BX, 10
    XOR CX, CX
psn_conv:
    XOR DX, DX
    DIV BX
    PUSH DX
    INC CX
    CMP AX, 0
    JNE psn_conv

psn_out:
    POP DX
    ADD DL, '0'
    MOV AH, 02h
    INT 21h
    LOOP psn_out

    POP DX
    POP CX
    POP BX
    POP AX
    RET
PRINT_SIGNED_NUMBER ENDP

PRINT_TWO_DIGITS PROC
    PUSH AX
    PUSH DX

    XOR AH, AH
    MOV DL, 10
    DIV DL

    PUSH AX
    ADD AL, '0'
    MOV DL, AL
    MOV AH, 02h
    INT 21h

    POP AX
    MOV DL, AH
    ADD DL, '0'
    MOV AH, 02h
    INT 21h

    POP DX
    POP AX
    RET
PRINT_TWO_DIGITS ENDP

PRINT_YEAR_4 PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    MOV BX, 10
    XOR CX, CX

    CMP AX, 0
    JNE py_loop
    MOV AH, 02h
    MOV DL, '0'
    INT 21h
    JMP py_done

py_loop:
    XOR DX, DX
    DIV BX
    PUSH DX
    INC CX
    CMP AX, 0
    JNE py_loop

    CMP CX, 4
    JAE py_print
    MOV DX, 4
    SUB DX, CX
    MOV AX, DX
py_pad:
    MOV AH, 02h
    MOV DL, '0'
    INT 21h
    DEC AX
    JNZ py_pad

py_print:
    POP DX
    ADD DL, '0'
    MOV AH, 02h
    INT 21h
    LOOP py_print

py_done:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PRINT_YEAR_4 ENDP


; ============================================================
; GAME UTILITIES
; ============================================================
NEWLINE PROC
    PUSH AX
    PUSH DX
    MOV AH, 09h
    LEA DX, nl
    INT 21h
    POP DX
    POP AX
    RET
NEWLINE ENDP

UNDER_LINE PROC
    PUSH AX
    PUSH DX
    MOV AH, 09h
    LEA DX, dash_line
    INT 21h
    POP DX
    POP AX
    RET
UNDER_LINE ENDP

PRINT_NUMBER PROC             ; AX (0..99)
    PUSH AX
    PUSH BX
    PUSH DX

    CMP AX, 10
    JB pn_single

    XOR DX, DX
    MOV BX, 10
    DIV BX

    ADD AL, '0'
    MOV DL, AL
    MOV AH, 02h
    INT 21h

    ; remainder is in DL already (from DX low byte)
    ADD DL, '0'
    MOV AH, 02h
    INT 21h
    JMP pn_done2

pn_single:
    ADD AL, '0'
    MOV DL, AL
    MOV AH, 02h
    INT 21h

pn_done2:
    POP DX
    POP BX
    POP AX
    RET
PRINT_NUMBER ENDP

PRINT_TUTORIAL PROC
    PUSH AX
    PUSH DX
    PUSH SI
    PUSH CX

    ; ---- WORDLE ASCII ART (6 lines) ----
    LEA DX, w_art1   ; line1
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, o_art1
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, r_art1
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, d_art1
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, l_art1
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, e_art1
    MOV AH, 09h
    INT 21h
    CALL NEWLINE

    LEA DX, w_art2   ; line2
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, o_art2
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, r_art2
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, d_art2
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, l_art2
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, e_art2
    MOV AH, 09h
    INT 21h
    CALL NEWLINE

    LEA DX, w_art3   ; line3
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, o_art3
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, r_art3
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, d_art3
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, l_art3
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, e_art3
    MOV AH, 09h
    INT 21h
    CALL NEWLINE

    LEA DX, w_art4   ; line4
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, o_art4
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, r_art4
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, d_art4
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, l_art4
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, e_art4
    MOV AH, 09h
    INT 21h
    CALL NEWLINE

    LEA DX, w_art5   ; line5
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, o_art5
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, r_art5
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, d_art5
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, l_art5
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, e_art5
    MOV AH, 09h
    INT 21h
    CALL NEWLINE

    LEA DX, w_art6   ; line6
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, o_art6
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, r_art6
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, d_art6
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, l_art6
    MOV AH, 09h
    INT 21h
    MOV AH, 02h
    MOV DL, ' '
    INT 21h
    LEA DX, e_art6
    MOV AH, 09h
    INT 21h
    CALL NEWLINE
    CALL NEWLINE

    ; ---- Tutorial text ----
    MOV AH, 09h
    LEA DX, tutor_line1
    INT 21h

    MOV AH, 09h
    LEA DX, tutor_line2
    INT 21h
    MOV AX, wordLength
    CALL PRINT_NUMBER
    CALL NEWLINE

    MOV AH, 09h
    LEA DX, tutor_line3
    INT 21h
    MOV AH, 09h
    LEA DX, tutor_line4
    INT 21h
    MOV AH, 09h
    LEA DX, tutor_line5
    INT 21h
    MOV AH, 09h
    LEA DX, tutor_line6
    INT 21h
    CALL NEWLINE
    CALL NEWLINE

    MOV AH, 09h
    LEA DX, tutor_line7
    INT 21h

    POP CX
    POP SI
    POP DX
    POP AX
    RET
PRINT_TUTORIAL ENDP


; ===================== COLORED OUTPUT =====================
COLOR_RED     EQU 04h
COLOR_YELLOW  EQU 0Eh
COLOR_GREEN   EQU 02h

PRINT_COLORED_CHAR PROC       ; AL=char, BL=attr
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    MOV AH, 09h
    MOV BH, 0
    MOV CX, 1
    INT 10h

    MOV AH, 03h
    MOV BH, 0
    INT 10h
    INC DL
    MOV AH, 02h
    MOV BH, 0
    INT 10h

    POP DX
    POP CX
    POP BX
    POP AX
    RET
PRINT_COLORED_CHAR ENDP

PRINT_COLORED_GUESS PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DI
    PUSH SI

    XOR SI, SI
    MOV CX, wordLength

pcg_loop:
    MOV AL, [fileBuffer + SI]

    MOV BL, COLOR_RED
    CMP AL, [reserved + SI]
    JE  pcg_green

    PUSH CX
    PUSH SI
    XOR DI, DI
    MOV CX, wordLength
pcg_find:
    CMP AL, [reserved + DI]
    JE  pcg_yellow
    INC DI
    LOOP pcg_find
    POP SI
    POP CX
    JMP pcg_print

pcg_yellow:
    POP SI
    POP CX
    MOV BL, COLOR_YELLOW
    JMP pcg_print

pcg_green:
    MOV BL, COLOR_GREEN

pcg_print:
    CALL PRINT_COLORED_CHAR
    INC SI
    LOOP pcg_loop

    POP SI
    POP DI
    POP CX
    POP BX
    POP AX
    RET
PRINT_COLORED_GUESS ENDP


; ============================================================
; FILE PARSE + RANDOM
; ============================================================
GET_RANDOM PROC
    PUSH DX
    PUSH CX
    MOV AH, 00h
    INT 1Ah              ; ticks -> CX:DX
    MOV AX, DX
    XOR DX, DX
    DIV wordCount
    MOV AX, DX
    POP CX
    POP DX
    RET
GET_RANDOM ENDP

READ_FILE_AND_PARSE PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    ; open
    MOV AH, 3Dh
    MOV AL, 0
    LEA DX, filename
    INT 21h
    JC  rfp_file_err
    MOV fileHandle, AX

    ; read
    MOV AH, 3Fh
    MOV BX, fileHandle
    MOV CX, 512
    LEA DX, fileBuffer
    INT 21h
    JC  rfp_file_err
    MOV bytesRead, AX

    ; close
    MOV AH, 3Eh
    MOV BX, fileHandle
    INT 21h

    XOR SI, SI
    MOV wordCount, 0
    MOV CX, bytesRead
    CMP CX, 0
    JE  rfp_fail

rfp_parse:
rfp_skip:
    CMP CX, 0
    JE  rfp_end
    MOV AL, [fileBuffer + SI]
    CMP AL, '|'
    JE  rfp_skip1
    CMP AL, ' '
    JE  rfp_skip1
    CMP AL, 13
    JE  rfp_skip1
    CMP AL, 10
    JE  rfp_skip1
    JMP rfp_word_start
rfp_skip1:
    INC SI
    DEC CX
    JMP rfp_skip

rfp_word_start:
    MOV BX, wordCount
    SHL BX, 1
    MOV [wordOffsets + BX], SI

rfp_find_colon:
    CMP CX, 0
    JE  rfp_end
    MOV AL, [fileBuffer + SI]
    CMP AL, ':'
    JE  rfp_found_colon
    CMP AL, '|'
    JE  rfp_bad_item
    CMP AL, 13
    JE  rfp_bad_item
    CMP AL, 10
    JE  rfp_bad_item

    ; letters only
    MOV AH, AL
    CMP AH, 'a'
    JB  rfp_up
    CMP AH, 'z'
    JA  rfp_up
    JMP rfp_ok
rfp_up:
    CMP AH, 'A'
    JB  rfp_bad_item
    CMP AH, 'Z'
    JA  rfp_bad_item
rfp_ok:
    INC SI
    DEC CX
    JMP rfp_find_colon

rfp_found_colon:
    MOV BX, wordCount
    SHL BX, 1
    MOV [hintOffsets + BX], SI
    INC WORD PTR [hintOffsets + BX]   ; start after ':'

    INC SI
    DEC CX
    JE  rfp_bad_item

rfp_hint_end:
    CMP CX, 0
    JE  rfp_store_item
    MOV AL, [fileBuffer + SI]
    CMP AL, '|'
    JE  rfp_store_pipe
    CMP AL, 13
    JE  rfp_store_item
    CMP AL, 10
    JE  rfp_store_item
    INC SI
    DEC CX
    JMP rfp_hint_end

rfp_store_pipe:
    INC wordCount
    INC SI
    DEC CX
    JMP rfp_parse

rfp_store_item:
    INC wordCount
    JMP rfp_end

rfp_bad_item:
rfp_skip_bad:
    CMP CX, 0
    JE  rfp_end
    MOV AL, [fileBuffer + SI]
    CMP AL, '|'
    JE  rfp_after_bad
    INC SI
    DEC CX
    JMP rfp_skip_bad
rfp_after_bad:
    INC SI
    DEC CX
    JMP rfp_parse

rfp_end:
    CMP wordCount, 0
    JE  rfp_fail

    ; random index + ensure <= 20 letters by trying others if needed
    MOV AX, wordCount
    CALL GET_RANDOM
    MOV BX, wordCount

rfp_try:
    PUSH AX
    CALL SELECT_WORD
    JNC rfp_ok2
    POP AX
    DEC BX
    JZ  rfp_fail
    INC AX
    CMP AX, wordCount
    JB  rfp_try
    XOR AX, AX
    JMP rfp_try

rfp_ok2:
    POP AX
    CLC
    JMP rfp_exit

rfp_fail:
    MOV AH, 09h
    LEA DX, nl
    INT 21h
    MOV AH, 09h
    LEA DX, badfilemsg
    INT 21h
    STC
    JMP rfp_exit

rfp_file_err:
    MOV AH, 09h
    LEA DX, nl
    INT 21h
    MOV AH, 09h
    LEA DX, fileerrmsg
    INT 21h
    STC

rfp_exit:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
READ_FILE_AND_PARSE ENDP

SELECT_WORD PROC
    PUSH SI
    PUSH DI
    PUSH BX
    PUSH CX

    MOV BX, AX
    SHL BX, 1
    MOV SI, [wordOffsets + BX]

    XOR DI, DI
    MOV wordLength, 0

sw_word:
    MOV AL, [fileBuffer + SI]
    CMP AL, ':'
    JE  sw_done_word

    CMP DI, 20
    JAE sw_too_long

    CMP AL, 'a'
    JB  sw_store
    CMP AL, 'z'
    JA  sw_store
    SUB AL, 20h
sw_store:
    MOV [reserved + DI], AL
    INC DI
    INC wordLength
    INC SI
    JMP sw_word

sw_too_long:
sw_skip_to_colon:
    MOV AL, [fileBuffer + SI]
    CMP AL, ':'
    JE  sw_fail
    INC SI
    JMP sw_skip_to_colon

sw_fail:
    STC
    JMP sw_exit

sw_done_word:
    MOV SI, [hintOffsets + BX]
    XOR DI, DI

sw_hint:
    MOV AL, [fileBuffer + SI]
    CMP AL, '|'
    JE  sw_end_hint
    CMP AL, 13
    JE  sw_end_hint
    CMP AL, 10
    JE  sw_end_hint
    CMP AL, 0
    JE  sw_end_hint

    MOV [hintBuffer + DI], AL
    INC DI
    INC SI
    JMP sw_hint

sw_end_hint:
    MOV BYTE PTR [hintBuffer + DI], '$'
    CLC

sw_exit:
    POP CX
    POP BX
    POP DI
    POP SI
    RET
SELECT_WORD ENDP


ASK_PLAY_AGAIN PROC
    CALL NEWLINE
    CALL UNDER_LINE
    MOV AH, 09h
    LEA DX, play_again_msg
    INT 21h

apa_in:
    MOV AH, 08h
    INT 21h
    CMP AL, 'Y'
    JE  apa_y
    CMP AL, 'y'
    JE  apa_y
    CMP AL, 'N'
    JE  apa_n
    CMP AL, 'n'
    JE  apa_n
    JMP apa_in

apa_y:
    MOV AH, 02h
    MOV DL, AL
    INT 21h
    CALL NEWLINE
    CALL NEWLINE
    MOV AX, 1
    RET

apa_n:
    MOV AH, 02h
    MOV DL, AL
    INT 21h
    CALL NEWLINE
    MOV AH, 09h
    LEA DX, goodbye_msg
    INT 21h
    CALL NEWLINE
    MOV AX, 0
    RET
ASK_PLAY_AGAIN ENDP


; ============================================================
; GAME PROC
; ============================================================
GAME_PROC PROC
game_start:
    CALL READ_FILE_AND_PARSE
    JC   game_return

    CALL PRINT_TUTORIAL
    CALL UNDER_LINE

game_loop:
    MOV AH, 09h
    LEA DX, hint_usage
    INT 21h

    MOV AH, 09h
    LEA DX, msg2
    INT 21h
    CALL NEWLINE

    ; clear guess buffer for length = wordLength
    MOV CX, wordLength
    XOR DI, DI
gg_clr:
    MOV BYTE PTR [fileBuffer + DI], 0
    INC DI
    LOOP gg_clr

    XOR SI, SI               ; typed length

read_guess:
    MOV AH, 08h
    INT 21h

    CMP AL, 1Bh
    JE  gg_surrender
    CMP AL, 08h
    JE  gg_bs
    CMP AL, '?'
    JE  gg_hint
    CMP AL, 13
    JE  gg_submit

    ; accept letters only
    MOV AH, AL
    CMP AH, 'a'
    JB  gg_up_check
    CMP AH, 'z'
    JA  gg_up_check
    SUB AH, 20h
    MOV AL, AH
    JMP gg_accept_input

gg_up_check:
    CMP AH, 'A'
    JB  read_guess
    CMP AH, 'Z'
    JA  read_guess

gg_accept_input:
    MOV BX, wordLength
    CMP SI, BX
    JAE read_guess

    MOV [fileBuffer + SI], AL
    MOV AH, 02h
    MOV DL, AL
    INT 21h
    INC SI
    JMP read_guess

; ---- SURRENDER ----
gg_surrender:
    CALL NEWLINE
    CALL UNDER_LINE
    MOV AH, 09h
    LEA DX, surrender_confirm
    INT 21h

surrender_confirm_loop:
    MOV AH, 08h
    INT 21h
    CMP AL, 'Y'
    JE  confirm_surrender
    CMP AL, 'y'
    JE  confirm_surrender
    CMP AL, 'N'
    JE  cancel_surrender
    CMP AL, 'n'
    JE  cancel_surrender
    JMP surrender_confirm_loop

confirm_surrender:
    MOV AH, 02h
    MOV DL, AL
    INT 21h

    CALL NEWLINE
    CALL UNDER_LINE

    MOV AH, 09h
    LEA DX, word_was_msg
    INT 21h

    MOV CX, wordLength
    XOR SI, SI
print_secret_word:
    MOV AH, 02h
    MOV DL, [reserved + SI]
    INT 21h
    INC SI
    LOOP print_secret_word

    CALL NEWLINE
    CALL UNDER_LINE

    MOV AH, 09h
    LEA DX, surrender_exit
    INT 21h

    CALL ASK_PLAY_AGAIN
    CMP AX, 1
    JE  game_start
    JMP game_return

cancel_surrender:
    MOV AH, 02h
    MOV DL, AL
    INT 21h

    CALL NEWLINE
    CALL UNDER_LINE

    MOV AH, 09h
    LEA DX, msg2
    INT 21h
    CALL NEWLINE

    XOR DI, DI
reecho_after_cancel:
    CMP DI, SI
    JAE read_guess
    MOV DL, [fileBuffer + DI]
    MOV AH, 02h
    INT 21h
    INC DI
    JMP reecho_after_cancel

; ---- BACKSPACE ----
gg_bs:
    CMP SI, 0
    JE  read_guess
    DEC SI

    MOV AH, 02h
    MOV DL, 08h
    INT 21h
    MOV DL, ' '
    INT 21h
    MOV DL, 08h
    INT 21h

    MOV BYTE PTR [fileBuffer + SI], 0
    JMP read_guess

; ---- HINT ( ? ) ----
gg_hint:
    CALL NEWLINE
    CALL UNDER_LINE

    MOV AH, 09h
    LEA DX, hint
    INT 21h
    MOV AH, 09h
    LEA DX, hintBuffer
    INT 21h

    CALL NEWLINE
    CALL UNDER_LINE

    MOV AH, 09h
    LEA DX, msg2
    INT 21h
    CALL NEWLINE

    XOR DI, DI
gg_reecho:
    CMP DI, SI
    JAE read_guess
    MOV DL, [fileBuffer + DI]
    MOV AH, 02h
    INT 21h
    INC DI
    JMP gg_reecho

; ---- SUBMIT (Enter) ----
gg_submit:
    CALL NEWLINE

    MOV BX, wordLength
    CMP SI, BX
    JE  gg_oklen

    ; invalid length
    MOV AH, 09h
    LEA DX, invalid_len_msg
    INT 21h
    MOV AX, wordLength
    CALL PRINT_NUMBER
    CALL NEWLINE

    MOV AH, 09h
    LEA DX, msg2
    INT 21h
    CALL NEWLINE

    XOR DI, DI
gg_reecho2:
    CMP DI, SI
    JAE read_guess
    MOV DL, [fileBuffer + DI]
    MOV AH, 02h
    INT 21h
    INC DI
    JMP gg_reecho2

gg_oklen:
    CALL PRINT_COLORED_GUESS
    CALL NEWLINE

    ; win check
    XOR DI, DI
    MOV CX, wordLength
gg_allgreen:
    MOV AL, [fileBuffer + DI]
    CMP AL, [reserved + DI]
    JNE gg_notwin
    INC DI
    LOOP gg_allgreen
    JMP win

gg_notwin:
    CALL UNDER_LINE
    JMP game_loop

win:
    CALL UNDER_LINE
    MOV AH, 09h
    LEA DX, victory
    INT 21h
    CALL NEWLINE

    CALL ASK_PLAY_AGAIN
    CMP AX, 1
    JE  game_start

game_return:
    RET
GAME_PROC ENDP


; ============================================================
; MAIN SHELL
; ============================================================
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX

start_shell:
    MOV AH, 09h
    LEA DX, START_MSG
    INT 21h

cmd_loop_shell:
    MOV AH, 09h
    LEA DX, PROMPT_MSG
    INT 21h

    CALL get_input

    ; copy buffer -> CMD + compute CMD_LEN
    LEA SI, buffer
    LEA DI, CMD
    XOR CX, CX
cts:
    MOV AL, [SI]
    MOV [DI], AL
    INC SI
    INC DI
    INC CX
    CMP AL, '$'
    JNE cts
    DEC CX
    MOV CMD_LEN, CX

    CALL save_to_history

    MOV AH, 09h
    LEA DX, CRLF
    INT 21h

; ---------- exit ----------
    MOV CX, CMD_LEN
    CMP CX, 4
    JNE chk_clear
    LEA SI, CMD
    LEA DI, EXIT_CMD
    MOV CX, 4
ex_l:
    MOV AL, [SI]
    CMP AL, [DI]
    JNE chk_clear
    INC SI
    INC DI
    LOOP ex_l

    MOV AH, 09h
    LEA DX, EXIT_MSG
    INT 21h
    MOV AH, 4Ch
    INT 21h

; ---------- clear ----------
chk_clear:
    MOV CX, CMD_LEN
    CMP CX, 5
    JNE chk_help
    LEA SI, CMD
    LEA DI, CLEAR_CMD
    MOV CX, 5
cl_l:
    MOV AL, [SI]
    CMP AL, [DI]
    JNE chk_help
    INC SI
    INC DI
    LOOP cl_l

    MOV AX, 0600h
    MOV BH, 07h
    MOV CX, 0000h
    MOV DX, 184Fh
    INT 10h
    MOV AH, 02h
    MOV BH, 00h
    MOV DX, 0000h
    INT 10h
    JMP start_shell

; ---------- help ----------
chk_help:
    MOV CX, CMD_LEN
    CMP CX, 4
    JNE chk_date
    LEA SI, CMD
    LEA DI, HELP_CMD
    MOV CX, 4
hp_l:
    MOV AL, [SI]
    CMP AL, [DI]
    JNE chk_date
    INC SI
    INC DI
    LOOP hp_l

    MOV AH, 3Dh
    MOV AL, 0
    LEA DX, HELPFILE
    INT 21h
    JC  hp_done
    MOV BX, AX
hp_read:
    MOV AH, 3Fh
    MOV CX, 1
    LEA DX, HELP_CHAR
    INT 21h
    JC  hp_close
    CMP AX, 0
    JE  hp_close
    MOV AH, 02h
    MOV DL, HELP_CHAR
    INT 21h
    JMP hp_read
hp_close:
    MOV AH, 3Eh
    INT 21h
hp_done:
    MOV AH, 09h
    LEA DX, CRLF
    INT 21h
    JMP cmd_loop_shell

; ---------- date ----------
chk_date:
    MOV CX, CMD_LEN
    CMP CX, 4
    JNE chk_time
    LEA SI, CMD
    LEA DI, DATE_CMD
    MOV CX, 4
dt_l:
    MOV AL, [SI]
    CMP AL, [DI]
    JNE chk_time
    INC SI
    INC DI
    LOOP dt_l

    MOV AH, 09h
    LEA DX, DATE_MSG
    INT 21h

    MOV AH, 2Ah
    INT 21h

    PUSH CX
    PUSH DX

    XOR AH, AH
    MOV BL, 4
    MUL BL
    LEA SI, DAYS
    ADD SI, AX
    MOV CX, 3
d1:
    MOV AH, 02h
    MOV DL, [SI]
    INT 21h
    INC SI
    LOOP d1

    MOV AH, 02h
    MOV DL, ' '
    INT 21h

    POP DX
    PUSH DX
    MOV AL, DL
    CALL PRINT_TWO_DIGITS

    MOV AH, 02h
    MOV DL, '-'
    INT 21h

    POP DX
    MOV AL, DH
    DEC AL
    XOR AH, AH
    MOV BL, 4
    MUL BL
    LEA SI, MONTHS
    ADD SI, AX
    MOV CX, 3
d2:
    MOV AH, 02h
    MOV DL, [SI]
    INT 21h
    INC SI
    LOOP d2

    MOV AH, 02h
    MOV DL, '-'
    INT 21h

    POP AX
    CALL PRINT_YEAR_4

    MOV AH, 09h
    LEA DX, CRLF
    INT 21h
    JMP cmd_loop_shell

; ---------- time ----------
chk_time:
    MOV CX, CMD_LEN
    CMP CX, 4
    JNE chk_game
    LEA SI, CMD
    LEA DI, TIME_CMD
    MOV CX, 4
tm_l:
    MOV AL, [SI]
    CMP AL, [DI]
    JNE chk_game
    INC SI
    INC DI
    LOOP tm_l

    MOV AH, 09h
    LEA DX, TIME_MSG
    INT 21h

    MOV AH, 2Ch
    INT 21h

    XOR BL, BL
    MOV AL, CH
    CMP AL, 12
    JB  am1
    MOV BL, 1
am1:
    CMP AL, 0
    JNE am2
    MOV AL, 12
    MOV BL, 0
    JMP hrok
am2:
    CMP AL, 12
    JBE hrok
    SUB AL, 12
hrok:
    CALL PRINT_TWO_DIGITS
    MOV AH, 02h
    MOV DL, ':'
    INT 21h

    MOV AL, CL
    CALL PRINT_TWO_DIGITS
    MOV AH, 02h
    MOV DL, ':'
    INT 21h

    MOV AL, DH
    CALL PRINT_TWO_DIGITS
    MOV AH, 02h
    MOV DL, ' '
    INT 21h

    CMP BL, 1
    JE  pm1
    MOV AH, 02h
    MOV DL, 'A'
    INT 21h
    MOV DL, 'M'
    INT 21h
    JMP tm_done
pm1:
    MOV AH, 02h
    MOV DL, 'P'
    INT 21h
    MOV DL, 'M'
    INT 21h
tm_done:
    MOV AH, 09h
    LEA DX, CRLF
    INT 21h
    JMP cmd_loop_shell

; ---------- game ----------
chk_game:
    MOV CX, CMD_LEN
    CMP CX, 4
    JNE chk_calc
    LEA SI, CMD
    LEA DI, GAME_CMD
    MOV CX, 4
gm_l:
    MOV AL, [SI]
    CMP AL, [DI]
    JNE chk_calc
    INC SI
    INC DI
    LOOP gm_l

    CALL GAME_PROC
    JMP cmd_loop_shell

; ---------- calc ----------
chk_calc:
    MOV CX, CMD_LEN
    CMP CX, 4
    JB  chk_print
    LEA SI, CMD
    LEA DI, CALC_CMD
    MOV CX, 4
cc_l:
    MOV AL, [SI]
    CMP AL, [DI]
    JNE chk_print
    INC SI
    INC DI
    LOOP cc_l

    CALL SKIP_SPACES
    CALL PARSE_NUMBER
    JC  calc_err
    MOV NUM1, AX

    CALL SKIP_SPACES
    MOV AL, [SI]
    CMP AL, '+'
    JE  op_ok
    CMP AL, '-'
    JE  op_ok
    CMP AL, '*'
    JE  op_ok
    CMP AL, '/'
    JE  op_ok
    JMP calc_err

op_ok:
    MOV OPERATOR, AL
    INC SI
    CALL SKIP_SPACES

    CALL PARSE_NUMBER
    JC  calc_err
    MOV NUM2, AX

    MOV AX, NUM1
    MOV BX, NUM2
    MOV CL, OPERATOR

    CMP CL, '+'
    JE  do_add
    CMP CL, '-'
    JE  do_sub
    CMP CL, '*'
    JE  do_mul
    CMP CL, '/'
    JE  do_div
    JMP calc_err

do_add:
    ADD AX, BX
    JMP show_res
do_sub:
    SUB AX, BX
    JMP show_res
do_mul:
    IMUL BX
    JMP show_res
do_div:
    CMP BX, 0
    JE  div0
    CWD
    IDIV BX
    JMP show_res

div0:
    MOV AH, 09h
    LEA DX, DIV_ZERO_ERR
    INT 21h
    JMP cmd_loop_shell

show_res:
    MOV RESULT, AX
    MOV AH, 09h
    LEA DX, CALC_RESULT
    INT 21h
    MOV AX, RESULT
    CALL PRINT_SIGNED_NUMBER
    MOV AH, 09h
    LEA DX, CRLF
    INT 21h
    JMP cmd_loop_shell

calc_err:
    MOV AH, 09h
    LEA DX, CALC_ERROR
    INT 21h
    JMP cmd_loop_shell

; ---------- print ----------
chk_print:
    LEA SI, CMD
    LEA DI, PRINT_CMD
    MOV CX, 5
pr_l:
    MOV AL, [SI]
    CMP AL, [DI]
    JNE pr_fail
    INC SI
    INC DI
    LOOP pr_l

    MOV AL, [SI]
    CMP AL, ' '
    JE  pr_skip
    CMP AL, '$'
    JE  pr_nl
    JMP cmd_loop_shell

pr_fail:
    JMP cmd_loop_shell

pr_skip:
    INC SI
pr_skip2:
    MOV AL, [SI]
    CMP AL, ' '
    JNE pr_out
    INC SI
    JMP pr_skip2

pr_out:
    MOV AL, [SI]
    CMP AL, '$'
    JE  pr_nl
    MOV AH, 02h
    MOV DL, AL
    INT 21h
    INC SI
    JMP pr_out

pr_nl:
    MOV AH, 09h
    LEA DX, CRLF
    INT 21h
    JMP cmd_loop_shell

MAIN ENDP
END MAIN