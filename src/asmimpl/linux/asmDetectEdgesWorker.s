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

.file "asmDetectEdgesWorker.s"
.intel_syntax noprefix

.section .rodata
.p2align 2
.Lfloat255:
	.float 255.0

.include "detect_edges_params_offsets.inc"

# redzone (stack) data offsets
.equ RD_FMT,          8
.equ RD_IN_BPL,      16
.equ RD_OUT_BPL,     24
.equ RD_INPUT_END,   32

.text
.global asmDetectEdgesWorker
.p2align 4
.type asmDetectEdgesWorker, @function

# int asmDetectEdgesWorker(detect_edges_params* params);
# ptr in rdi
asmDetectEdgesWorker:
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

    mov r10, rax # (width - 1) * channels in r10

    # read input bytes per line and save on stack
    mov r13, qword ptr [rdi + PARAM_IN_BPL]
    mov qword ptr [rsp - RD_IN_BPL], r13

    # amount in xmm1
    movss xmm1, dword ptr [rdi + PARAM_AMOUNT]
    # 255 in xmm2
    movss xmm2, dword ptr [rip + .Lfloat255]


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
        # break false dependency
        xorps xmm0, xmm0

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

        cvtsi2ss xmm0, ebx # convert to float
        sqrtss xmm0, xmm0 # square root

        mulss xmm0, xmm1 # multiply by amount
        minss xmm0, xmm2 # clamp the value to 255
        cvttss2si ebx, xmm0 # convert back to int32

        mov byte ptr [r9 + rsi], bl # save calculated pixel

        # increment and check the boundry
        inc rsi
        cmp rsi, r10
        jb widthloop
    
    # move to the next row
    add r8, qword ptr [rsp - RD_IN_BPL]
    add r9, qword ptr [rsp - RD_OUT_BPL]

    # check the boundry
    cmp r8, qword ptr [rsp - RD_INPUT_END]
    jb heightloop

ret_and_restore_stack:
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

.size asmDetectEdgesWorker, .-asmDetectEdgesWorker
