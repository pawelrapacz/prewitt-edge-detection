/*
 * Project: Prewitt edge detection
 * 
 * The Prewitt algorithm detects edges in images by calculating
 * intensity changes in horizontal and vertical directions using
 * two convolution kernels.
 * 
 * 2026/2027 sem. 5
 * Author: Paweł Rapacz
 * 
 * Version: 1.0
 * 
 * Version history:
 * 1.0 - Initial version of the application.
 *      Implemented Prewitt edge detection in C and x86-64 ASM.
 *      Created GUI app and benchmark with core functionality.
 */

.file "asmDetectEdgesSIMDWorker.s"
.intel_syntax noprefix

.section .rodata
.p2align 2
.Lfloat255:
	.float 255.0

.include "detect_edges_params_offsets.inc"

# redzone (stack) data offsets
.equ RD_FMT,             8
.equ RD_IN_BPL,         16
.equ RD_OUT_BPL,        24
.equ RD_INPUT_END,      32
.equ RD_ROW_LEN,        40

.text
.global asmDetectEdgesSIMDWorker
.type asmDetectEdgesSIMDWorker, @function

# int asmDetectEdgesSIMDWorker(detect_edges_params* params);
# ptr in rdi
asmDetectEdgesSIMDWorker:
    mov r8, qword ptr [rdi + PARAM_INPUT]
    cmp r8, 0       # check if input not nullptr
    je ret_on_fail

    mov r9, qword ptr [rdi + PARAM_OUTPUT]    
    cmp r9, 0       # check output not nullptr
    je ret_on_fail

    # calculate size = width*height
    mov r10, qword ptr [rdi + PARAM_WIDTH]
    mov rax, qword ptr [rdi + PARAM_HEIGHT]
    mul r10             # size in rax
    test rax, rax
    je ret_on_fail      # check if size == 0

    # check start < end
    mov r11, qword ptr [rdi + PARAM_START]  # start row
    mov rcx, qword ptr [rdi + PARAM_END]
    cmp r11, rcx    # end row
    jnb ret_no_cleanup

    # save stack
    push rbx
    push r12
    push r13
    push r14
    push r15
    push rbp

    # fmt is the count of bytes in one pixel
    mov r15d, dword ptr [rdi + PARAM_FMT] # channels in r15
    mov qword ptr [rsp - RD_FMT], r15 # save on stack
    
    # check channels < (width - 1) * channels
    mov rax, r10
    sub rax, 1 # width - 1 in r10
    mul r15
    cmp rax, r15
    jbe ret_and_restore_stack

    mov qword ptr [rsp - RD_ROW_LEN], rax # (width - 1) * channels in red zone

    # calculate proper bound for SIMD instructions (widthloop)
    mov r10, rax
    sub r10, 16

    # read input bytes per line and save on stack
    mov r13, qword ptr [rdi + PARAM_IN_BPL]
    mov qword ptr [rsp - RD_IN_BPL], r13

    # amount in ymm5
    vbroadcastss ymm5, dword ptr [rdi + PARAM_AMOUNT]
    # 255 in xmm6
    vmovss xmm6, dword ptr [rip + .Lfloat255]

    # calculate starting input address
    # (start row - 1) * inBytesPerLine - fmt
    # address in r8
    mov r12, r11
    dec r12 # substract 1 to find upper row
    imul r12, r13
    add r8, r12 # add the calculated offset
    sub r8, r15 # substract width to find column to the left

    # calculate starting output address
    # start row * outBytesPerLine
    # address in r9
    mov r14, qword ptr [rdi + PARAM_OUT_BPL]
    mov qword ptr [rsp - RD_OUT_BPL], r14
    imul r14, r11
    add r9, r14

    # calculate ending input address
    # (end row - 1) * inBytesPerLine - fmt
    # use the same operations as in starting address
    mov r11, rcx
    dec r11
    imul r11, r13
    add r11, qword ptr [rdi + PARAM_INPUT]
    sub r11, r15
    # save calculated adddess on stack
    mov qword ptr [rsp - RD_INPUT_END], r11

.p2align 4
heightloop:
    mov rsi, qword ptr [rsp - RD_FMT] # start from channel to omit the first pixel
    mov rbx, qword ptr [rsp - RD_IN_BPL] # get row width (with padding)

    # set starting addresses of all needed pixels
    # this means the upper, lower and the row that processed pixels are in

    # lea r8, [r8] # top left
    lea rax, [r8 + rsi] # top center
    lea r15, [r8 + rsi * 2] # top right
    lea r14, [r8 + rbx] # center left
    lea r13, [r14 + rsi * 2] # center right
    lea rdx, [r8 + rbx * 2] # bottom left
    lea rbp, [rdx + rsi] # bottom center
    lea r11, [rdx + rsi * 2] # bottom right

    .p2align 4
    widthloop:
        cmp rsi, r10    # rsi < bound
        jg leftover

        # load 16 bytes into 16 words
        # top left
        vpmovzxbw ymm0, xmmword ptr [r8 + rsi]
        # bottom right
        vpmovzxbw ymm1, xmmword ptr [r11 + rsi]
        vpsubw ymm0, ymm0, ymm1 # = tl - br

        # top center
        vpmovzxbw ymm1, xmmword ptr [rax + rsi]
        # bottom center
        vpmovzxbw ymm2, xmmword ptr [rbp + rsi]
        vpsubw ymm1, ymm1, ymm2 # = tc - bc

        # top right
        vpmovzxbw ymm2, xmmword ptr [r15 + rsi]
        # bottom left
        vpmovzxbw ymm3, xmmword ptr [rdx + rsi]
        vpsubw ymm2, ymm2, ymm3 # = tr - bl

        # center left
        vpmovzxbw ymm3, xmmword ptr [r14 + rsi]
        # center right
        vpmovzxbw ymm4, xmmword ptr [r13 + rsi]
        vpsubw ymm3, ymm3, ymm4 # = cl - cr

        # calculate gy and gx
        vmovdqa ymm4, ymm0

        # gy
        vpaddw ymm0, ymm0, ymm1
        vpaddw ymm0, ymm0, ymm2

        # gx
        vpsubw ymm4, ymm4, ymm2
        vpaddw ymm4, ymm4, ymm3

        # interleave gy and gx:
        # gy1 gx1 gy2 gx2 ...
        vpunpcklwd ymm1, ymm0, ymm4
        vpunpckhwd ymm2, ymm0, ymm4

        # multiply and add (gy * gy) + (gx * gx)
        # results in dword values (int32_t)
        vpmaddwd ymm1, ymm1, ymm1
        vpmaddwd ymm2, ymm2, ymm2

        # convert to float
        vcvtdq2ps ymm1, ymm1
        vcvtdq2ps ymm2, ymm2

        # square root
        vsqrtps ymm1, ymm1
        vsqrtps ymm2, ymm2

        # multiply by amont
        vmulps ymm1, ymm1, ymm5
        vmulps ymm2, ymm2, ymm5

        # float to int32
        vcvttps2dq ymm1, ymm1
        vcvttps2dq ymm2, ymm2

        vpackssdw ymm0, ymm1, ymm2  # convert results from ymm1 and ymm2 to words (already in order)
        vextracti128 xmm1, ymm0, 1  # extract upper 128 bits to get 8 words in xmm1
        vpackuswb xmm0, xmm0, xmm1  # pack words into bytes

        # Store 16 bytes
        vmovdqu xmmword ptr [r9 + rsi], xmm0

        # widthloop increment
        add rsi, 16
        jmp widthloop
    
    leftover:
        cmp rsi, qword ptr [rsp - RD_ROW_LEN]
        jae leftover_done   # nothing left in row
        cmp r10, qword ptr [rsp - RD_FMT]
        jl leftoverloop     # row too short for a full block, use scalar loop
        mov rsi, r10        # last full block, overlaps already processed bytes
        jmp widthloop

    .p2align 4
    leftoverloop:
        cmp rsi, qword ptr [rsp - RD_ROW_LEN]
        jae leftover_done

        # break false dependency
        vxorps xmm0, xmm0, xmm0

        # read bytes and calculae gx and gy
        movzx ebx, byte ptr [r8 + rsi] # top left
        movzx ecx, byte ptr [r11 + rsi] # bottom right
        sub ebx, ecx
        mov ecx, ebx

        movzx r12d, byte ptr [rax + rsi] # top center
        add ebx, r12d

        movzx r12d, byte ptr [r15 + rsi] # top right
        add ebx, r12d
        sub ecx, r12d

        movzx r12d, byte ptr [r14 + rsi] # center left
        add ecx, r12d
        movzx r12d, byte ptr [r13 + rsi] # center right
        sub ecx, r12d

        movzx r12d, byte ptr [rdx + rsi] # bottom left
        sub ebx, r12d
        add ecx, r12d

        movzx r12d, byte ptr [rbp + rsi] # bottom center
        sub ebx, r12d

        # gx^2 + gy^2
        imul ebx, ebx
        imul ecx, ecx
        add ebx, ecx

        vcvtsi2ss xmm0, xmm0, ebx # convert to float
        vsqrtss xmm0, xmm0, xmm0 # square root

        vmulss xmm0, xmm0, xmm5 # multiply by amount
        vminss xmm0, xmm0, xmm6 # clamp the value to 255
        vcvttss2si ebx, xmm0 # convert back to int32

        mov byte ptr [r9 + rsi], bl # save calculated pixel

        inc rsi
        jmp leftoverloop

    leftover_done:

    # move to the next row
    add r8, qword ptr [rsp - RD_IN_BPL]
    add r9, qword ptr [rsp - RD_OUT_BPL]

    # check the boundry
    cmp r8, qword ptr [rsp - RD_INPUT_END]
    jb heightloop

ret_and_restore_stack:
    vzeroupper # clear upper half of ymm
    # restore stack and return 0
    pop rbp
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
ret_no_cleanup:
    xor eax, eax
    ret

ret_on_fail:
    # return fail (-1)
    mov eax, -1
    ret

.size asmDetectEdgesSIMDWorker, .-asmDetectEdgesSIMDWorker
