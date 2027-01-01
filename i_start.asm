; Copyright (C) 1993-1996 Id Software, Inc.
; Copyright (C) 1993-2008 Raven Software
; Copyright (C) 2016-2017 Alexey Khokholov (Nuke.YKT)
; Copyright (C) 2023-2026 Patrick Goncalves (sqpat17)
;
; This program is free software; you can redistribute it and/or
; modify it under the terms of the GNU General Public License
; as published by the Free Software Foundation; either version 2
; of the License, or (at your option) any later version.
;
; This program is distributed in the hope that it will be useful,
; but WITHOUT ANY WARRANTY; without even the implied warranty of
; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
; GNU General Public License for more details.
;
; DESCRIPTION:
;
.MODEL  medium
INCLUDE defs.inc
INSTRUCTION_SET_MACRO




EXTRN D_DoomMain_:NEAR

EXTRN doclose_:NEAR

STACK_SIZE = 0400h


DGROUP group _NULL,STACK



_NULL   segment para use16 public 'BEGDATA'
        __nullarea label word
        dw      8 dup(00101h)
        public  __nullarea
_NULL   ends




STACK   segment para use16 stack 'STACK'
        _stackstart     label byte  ; byte  (start of STACK)
        db      (STACK_SIZE) dup(?)
STACK   ends

.CODE

EXTRN BASE_CHEAT_ADDRESS



PROC    I_START_STARTMARKER_ NEAR
PUBLIC  I_START_STARTMARKER_
ENDP









; PSP offsets
MEMTOP    = 2
CMDLDATA  = 81h

; PROGRAM ENTRY POINT FROM MS-DOS!!!

PROC   _realdoomstart_ NEAR
PUBLIC _realdoomstart_


sti        
mov        dx, DGROUP
mov        es, dx
mov        ax, OFFSET DGROUP:_stackstart 

mov        word ptr es:[__STACKLOW], ax
mov        bx, ax   ; bx holds onto old __STACKLOW

add        ax, sp
add        ax, 00Fh
and        al, 0F0h  ; round up a segment
mov        ss, dx
xchg       ax, sp
mov        word ptr es:[__STACKTOP], sp





push       ds
pop        es  ; es gets PSP for scasb

mov        di, CMDLDATA
mov        cl, byte ptr ds:[di - 1]
xor        ch, ch
cld        

mov        al, ' ' ; 020h
repe       scasb
lea        si, [di - 1]   ; command line
mov        es, dx
mov        di, bx

je         noparameters
inc        cx
rep        movsb
noparameters:

xor        ax, ax ; null terminate parameters
stosw
dec        di



; keep program name ptr for a bit in di

done_with_program_name:
mov        ds, dx  ; dgroup.


mov        word ptr ds:[__STACKLOW], di  ; update stacklow with new end after program name written.
mov        word ptr ds:[_ORIGINAL_CS_SEGMENT_PTR], cs
mov        word ptr ds:[_BASE_CHEAT_ADDRESS_OFFSET_PTR], OFFSET BASE_CHEAT_ADDRESS
mov        ax, cs
add        ax, (_rndtable) SHR 4
mov        word ptr ds:[_RNDTABLE_SEGMENT_PTR], ax

mov        bp, sp


; init argv
; creates a list of pointers to words/params (argv), unescaped


push      ds
pop       es
xchg      ax, di   ; program name ptr
mov       di, OFFSET _myargv

stosw
; di is argv[1] now

mov       si, bx   ; old __stacklow


; inlined  splitparams


; unescapes cmd line and creates argv array
; si has current command line ptr
; di has argv ptr


mov       cx, 1  ; argc plus one for pgm name

check_next_character_in_param_name:
lodsb     
cmp       al, ' '  ; space 020h
je        found_space_delimiter_in_param_name

cmp       al, 9   ; tab
je        found_space_delimiter_in_param_name
test      al, al
je        found_end_of_params
xor       ah, ah  ; ah 0 (quote state none)
dec       si
cmp       al, 022h ; double-quoute "
jne       first_letter_not_quote
mov       ah, 1 ; quote is open
inc       si
first_letter_not_quote:

; new word. store start offsets..

mov       dx, si   ; store start of word in dx
mov       bx, si   ; store start of word in bx for unescaping as we write
get_next_word_character:
lodsb
cmp       al, 022h ; double-quoute "
jne       this_character_not_quote


test      ah, ah
mov       ah, 0
jne       get_next_word_character
mov       ah, 2
jmp       get_next_word_character

found_end_of_word:



; 2nd call, we store argv values.


inc       cx
xchg      ax, dx
stosw                   ; write start (argv ptr)
xchg      ax, dx        ; restore ah

mov       byte ptr ds:[bx], 0   ; null terminate escaped word string
test      al, al
je        found_end_of_params

found_space_delimiter_in_param_name:

jmp       check_next_character_in_param_name

this_character_not_quote:
cmp       al, ' '  ; space 020h
je        this_character_is_space_delimiter
cmp       al, 9    ; tab
jne       this_character_not_space
this_character_is_space_delimiter:
test      ah, ah
je        found_end_of_word

this_character_not_space:
cmp       al, 0
je        found_end_of_word

cmp       al, 05Ch; backslash '\' 
jne       this_character_not_special
; si already incremented.
cmp       byte ptr ds:[si], 022h ; double-quoute "
jne       this_character_not_special

cmp       byte ptr ds:[si - 3], 05Ch; backslash '\' 
je        get_next_word_character

this_character_not_special:

mov       byte ptr ds:[bx], al   ; write character having removed quotes etc.
inc       bx
jmp       get_next_word_character


found_end_of_params:

xor       ax, ax
stosw     ; null term argv
mov       word ptr ds:[_myargc], cx ;




;call  hackDS_

; inlined hackDS_


cli

xor di, di
mov si, di
mov cx, FIXED_DS_SEGMENT

mov es, cx

mov cx, _END_OF_FIXED_DATA
rep movsw

mov cx, es
mov ds, cx
mov ss, cx


;extern uint16_t __near* _GETDS;
;	((uint16_t __near*)(&_GETDS))[1] = FIXED_DS_SEGMENT;


sti


IF REQUIRE_FPU EQ 1

  ; if using FPU
  finit 
  mov   ax, 0FFFh
  push  ax
  mov   bx, sp
  FLDCW WORD PTR DS:[BX]
  FWAIT
  FLD   DWORD PTR CS:[FPU_SHIFT_LEFT_11_MUL_CONSTANT]
  FWAIT
  FLD   QWORD PTR CS:[FPU_FFFFFFFF_CONSTANT]


ENDIF 


jmp   D_DoomMain_
IF REQUIRE_FPU EQ 1
   FPU_SHIFT_LEFT_11_MUL_CONSTANT:
   dw 0000, 04500h
   FPU_FFFFFFFF_CONSTANT:
   dw 00000h, 0FFE0h, 0FFFFh,  041EFh
ENDIF

ENDP




PROC    I_START_ENDMARKER_ NEAR
PUBLIC  I_START_ENDMARKER_
ENDP

END
