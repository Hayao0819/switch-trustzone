// SPDX-License-Identifier: MIT
//
// BL33 for the emulator: query the trusted OS over SMC and print the replies
// on UART-A, then spin.

#define UART_BASE	0x70006000
#define UART_LSR	0x14
#define UART_LSR_THRE	(1 << 5)

// OP-TEE's reserved shared memory (CFG_SHMEM_START).
#define SHM_ARG		0xf0000000

#define OPTEE_SMC_CALL_WITH_ARG		0x32000004
#define OPTEE_SMC_CALL_RETURN_FROM_RPC	0x32000003
#define OPTEE_MSG_CMD_CLOSE_SESSION	2

	.text
	.global _start
_start:
	adr	x20, fast_calls
1:	ldp	w0, w1, [x20], #8
	cbz	w0, 2f
	mov	w19, w0
	mov	x2, xzr
	mov	x3, xzr
	mov	x4, xzr
	mov	x5, xzr
	mov	x6, xzr
	mov	x7, xzr
	smc	#0
	bl	report
	b	1b

	// A yielding call runs on an OP-TEE thread; closing an unknown
	// session must come back with an error in the message, not the SMC.
2:	ldr	x9, =SHM_ARG
	stp	xzr, xzr, [x9]
	stp	xzr, xzr, [x9, #16]
	mov	w10, #OPTEE_MSG_CMD_CLOSE_SESSION
	str	w10, [x9]
	mov	w10, #0xdead
	str	w10, [x9, #8]
	ldr	w0, =OPTEE_SMC_CALL_WITH_ARG
	mov	x1, xzr
	mov	x2, x9
	mov	x3, xzr
3:	mov	w19, w0
	mov	x4, xzr
	mov	x5, xzr
	mov	x6, xzr
	mov	x7, xzr
	smc	#0
	// Replies 0xffff0000 and up are RPCs; resume with the same a1-a3.
	lsr	w10, w0, #16
	mov	w11, #0xffff
	cmp	w10, w11
	b.ne	4f
	ldr	w0, =OPTEE_SMC_CALL_RETURN_FROM_RPC
	b	3b
4:	bl	report
	ldr	x9, =SHM_ARG
	adr	x0, msg_ret
	bl	puts
	ldr	w0, [x9, #20]
	bl	puthex
	adr	x0, msg_origin
	bl	puts
	ldr	w0, [x9, #24]
	bl	puthex
	adr	x0, msg_done
	bl	puts
5:	wfi
	b	5b

// Print "smc <fid> -> <x0> <x1> <x2> <x3>"; x19 holds the function ID.
report:
	mov	x29, x30
	mov	x21, x0
	mov	x22, x1
	mov	x23, x2
	mov	x24, x3
	adr	x0, msg_smc
	bl	puts
	mov	x0, x19
	bl	puthex
	adr	x0, msg_arrow
	bl	puts
	mov	x0, x21
	bl	puthex
	adr	x0, msg_space
	bl	puts
	mov	x0, x22
	bl	puthex
	adr	x0, msg_space
	bl	puts
	mov	x0, x23
	bl	puthex
	adr	x0, msg_space
	bl	puts
	mov	x0, x24
	bl	puthex
	adr	x0, msg_newline
	bl	puts
	ret	x29

// Print the low 32 bits of x0 as hex; clobbers x0-x3, x8.
puthex:
	mov	x1, #28
1:	lsr	x2, x0, x1
	and	x2, x2, #0xf
	cmp	x2, #10
	add	x3, x2, #'0'
	add	x2, x2, #('a' - 10)
	csel	x2, x3, x2, lo
	ldr	x8, =UART_BASE
2:	ldr	w3, [x8, #UART_LSR]
	tbz	w3, #5, 2b
	str	w2, [x8]
	subs	x1, x1, #4
	b.ge	1b
	ret

// Print the NUL-terminated string at x0; clobbers x0, x2, x3, x8.
puts:
	ldr	x8, =UART_BASE
1:	ldrb	w2, [x0], #1
	cbz	w2, 3f
2:	ldr	w3, [x8, #UART_LSR]
	tbz	w3, #5, 2b
	str	w2, [x8]
	b	1b
3:	ret

	.balign	8
fast_calls:
	.word	0xbf00ff01, 0	// calls UID
	.word	0xbf00ff03, 0	// calls revision
	.word	0xb2000000, 0	// OS UUID
	.word	0xb2000001, 0	// OS revision
	.word	0xb2000009, 0	// exchange capabilities
	.word	0xb2000007, 0	// shared memory config
	.word	0, 0

msg_smc:	.asciz	"smc "
msg_arrow:	.asciz	" -> "
msg_space:	.asciz	" "
msg_newline:	.asciz	"\r\n"
msg_ret:	.asciz	"msg ret "
msg_origin:	.asciz	" origin "
msg_done:	.asciz	"\r\nsmcprobe done\r\n"
	.balign	8
