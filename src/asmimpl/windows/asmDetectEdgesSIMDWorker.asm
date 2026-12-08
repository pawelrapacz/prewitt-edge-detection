;
; Project: Prewitt edge detection
; 
; The Prewitt algorithm detects edges in images by calculating
; intensity changes in horizontal and vertical directions using
; two convolution kernels.
; 
; 2026/2027 sem. 5
; Author: Paweł Rapacz
; 
; Version: 1.0
; 
; Version history:
; 1.0 - Initial version of the application.
;      Implemented Prewitt edge detection in C and x86-64 ASM.
;      Created GUI app and benchmark with core functionality.
;

include detect_edges_params_offsets.inc

.code

; int asmDetectEdgesSIMDWorker(detect_edges_params* params);
; ptr in rcx
asmDetectEdgesSIMDWorker proc
    mov r8, qword ptr [rcx + PARAM_INPUT]
    cmp r8, 0       ; check if input not nullptr
    je ret_on_fail

    mov r9, qword ptr [rcx + PARAM_OUTPUT]    
    cmp r9, 0       ; check output not nullptr
    je ret_on_fail

    ; calculate size = width*height
    mov r10, qword ptr [rcx + PARAM_WIDTH]
    mov rax, qword ptr [rcx + PARAM_HEIGHT]
    mul r10             ; size in rax
    test rax, rax
    je ret_on_fail      ; check if size == 0

    ; input in r8
    ; output in r9

    ; check start < end
    mov r11, qword ptr [rcx + PARAM_START]  ; start row
    cmp r11, qword ptr [rcx + PARAM_END]    ; end row
    jnb ret_no_cleanup

    ; save stack
    sub rsp, 72
    movaps XMMWORD PTR [rsp+0],  xmm6
    movaps XMMWORD PTR [rsp+16], xmm7
    movaps XMMWORD PTR [rsp+32], xmm8
    movaps XMMWORD PTR [rsp+48], xmm9
    push rbx
    push r12
    push r13
    push r14
    push r15
    push rdi
    push rsi

    mov r15, qword ptr [rcx + PARAM_FMT] ; channels in r15

    ; check channels < (width - 1) * channels
    mov rax, r10
    sub rax, 1 ; width - 1 in r10
    mul r15
    cmp rax, r15
    jbe ret_and_restore_stack

    mov r10, rax

    ; calculate proper bound for SIMD instructions (widthloop)
    ; r14 = (width - 1) * channels
    mov r14, r10
    ; r14 = r15 - channels
    sub r14, r15
    ; rbx = r14 % 4
    mov rbx, r14
    and rbx, 7  ; and 7 to get modulo 8
    ; r14 = r14 - rbx  which is the bound
    sub r14, rbx

    mov r13, qword ptr [rcx + PARAM_IN_BPL]

    vcvtsd2ss xmm9, xmm9, qword ptr [rcx + PARAM_AMOUNT]
    vbroadcastss ymm9, xmm9

    ; calculate starting address input
    ; start row * inBytesPerLine
    mov rax, r11
    mul r13
    lea r8, [r8 + rax]  ; in address in r8

    ; calculate starting address output
    ; start row * outBytesPerLine
    mov rax, r11
    mul qword ptr [rcx + PARAM_OUT_BPL]
    lea r9, [r9 + rax]  ; out address in r8

heightloop:
    mov rsi, r15 ; start from channel to omit the first pixel

    widthloop:
        cmp rsi, r14    ; rsi < bound
        jae leftover

        ; calculate current pixel index - channel
        lea rdx, [r8 + rsi]
        sub rdx, r15

        ; calculate index - channel - bytesPerLine (upper row)
        mov rax, rdx
        sub rax, r13

        ; load 8 bytes into 8 dwords
        ; top left
        vpmovzxbd ymm0, qword ptr [rax]
        ; top center
        vpmovzxbd ymm1, qword ptr [rax + r15]
        ; top right
        vpmovzxbd ymm2, qword ptr [rax + r15 * 2]
        ; center left
        vpmovzxbd ymm3, qword ptr [rdx]
        ; center right
        vpmovzxbd ymm4, qword ptr [rdx + r15 * 2]
        ; bottom left
        lea rdx, [rdx + r13]
        vpmovzxbd ymm5, qword ptr [rdx]
        ; bottom center
        vpmovzxbd ymm6, qword ptr [rdx + r15]
        ; bottom right
        vpmovzxbd ymm7, qword ptr [rdx + r15 * 2]

        ; calculate gx and gy
        vmovdqa ymm8, ymm0
        vpaddd ymm8, ymm8, ymm1
        vpaddd ymm8, ymm8, ymm2
        vpsubd ymm8, ymm8, ymm5
        vpsubd ymm8, ymm8, ymm6
        vpsubd ymm8, ymm8, ymm7

        vpmulld ymm8, ymm8, ymm8    ; square ymm8

        vpaddd ymm0, ymm0, ymm3
        vpaddd ymm0, ymm0, ymm5
        vpsubd ymm0, ymm0, ymm2
        vpsubd ymm0, ymm0, ymm4
        vpsubd ymm0, ymm0, ymm7

        vpmulld ymm0, ymm0, ymm0    ; square ymm0

        vpaddd ymm0, ymm0, ymm8     ; ymm0 + ymm8

        vcvtdq2ps ymm0, ymm0        ; convert to float

        vsqrtps ymm0, ymm0          ; square root
        vmulps ymm0, ymm0, ymm9     ; multiply by amont
        vcvttps2dq ymm0, ymm0       ; float to int32

        vextracti128 xmm1, ymm0, 1  ; extract upper 128 bits to get 4 dwords in xmm1
        vpackssdw xmm0, xmm0, xmm1  ; pack 8 dwords into 8 words (4 from xmm0 and 2 from xmm1)
        vpackuswb xmm0, xmm0, xmm0  ; pack words into bytes

        ; Store only 8 bytes
        vmovq qword ptr [r9 + rsi], xmm0

        ; widthloop increment and condition check
        add rsi, 8
        jmp widthloop

    leftover:
        cmp rsi, r10
        jae leftover_done

        ; break false dependency
        vxorps xmm0, xmm0, xmm0

        ; calculate current pixel index - channel
        lea rdx, [r8 + rsi]
        sub rdx, r15

        ; calculate index - channel - bytesPerLine (upper row)
        mov rax, rdx
        sub rax, r13

        ; perform read and addition/substraction
        ; top left
        movzx edi, byte ptr [rax]
        
        ; top center
        movzx ebx, byte ptr [rax + r15]

        ; top right
        movzx r12d, byte ptr [rax + r15 * 2]

        add ebx, edi
        sub edi, r12d
        add ebx, r12d

        ; center left
        movzx eax, byte ptr [rdx]

        ; center right
        movzx r12d, byte ptr [rdx + r15 * 2]

        add edi, eax
        sub edi, r12d

        ; bottom left
        lea rdx, [rdx + r13]
        movzx eax, byte ptr [rdx]

        ; bottom center
        movzx r12d, byte ptr [rdx + r15]

        sub ebx, eax
        add edi, eax
        sub ebx, r12d

        ; bottom right
        movzx eax,  byte ptr [rdx + r15 * 2]
        
        sub ebx, eax
        sub edi, eax

        ; calculate sqrt(gx * gx + gy * gy)
        imul ebx, ebx
        imul edi, edi
        add ebx, edi
        ; convert to float
        vcvtsi2ss xmm0, xmm0, ebx
        vsqrtss xmm0, xmm0, xmm0

        ; multiply by amount
        vmulss xmm0, xmm0, xmm9

        ; convert to int
        vcvttss2si edx, xmm0

        ; check if the value is higher than 255
        mov eax, 255
        cmp edx, eax

        cmovg edx, eax  ; if higher than 255 change to 255
        mov byte ptr [r9 + rsi], dl ; write result

        inc rsi
        jmp leftover

    leftover_done:

    ; increment output and input pointers to the next row
    lea r8, [r8 + r13]  ; startRow + inBytesPerLine
    mov rax, qword ptr [rcx + PARAM_OUT_BPL]
    lea r9, [r9 + rax]  ; startRow + outBytesPerLine

    ; heightloop increment and condition check
    inc r11
    cmp r11, qword ptr [rcx + PARAM_END]    ; startRow < endRow
    jb heightloop

ret_and_restore_stack:
    vzeroupper ; clear upper half of ymm
    ; restore stack and return 0
    pop rsi
    pop rdi
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    movaps xmm6, XMMWORD PTR [rsp+0]
    movaps xmm7, XMMWORD PTR [rsp+16]
    movaps xmm8, XMMWORD PTR [rsp+32]
    movaps xmm9, XMMWORD PTR [rsp+48]
    add rsp, 72
ret_no_cleanup:
    xor eax, eax
    ret

ret_on_fail:
    ; return fail (-1)
    mov eax, -1
    ret
asmDetectEdgesSIMDWorker endp

end
