/* SPDX-License-Identifier: MIT */
/* Stands in for hekate and the BPMP firmware; layouts follow TF-A's tegra_private.h. */

#define PMC_BASE		0x7000e400
#define PMC_SECURE_SCRATCH108	0xb08
#define PMC_SECURE_SCRATCH109	0xb0c
#define PMC_SECURE_SCRATCH110	0xb10
#define BL31_PARAMS_MAGIC	0x4d415249

#define TZDRAM_BASE		0xff800000
#define TZDRAM_SIZE		0x00800000
#ifndef BL33_BASE
#define BL33_BASE		0xaa000000
#endif
#ifndef BL33_ARG0
#define BL33_ARG0		0
#endif
#ifndef BL33_SPSR
#define BL33_SPSR		0x8		/* EL2t, as hekate passes it */
#endif

	.text
	.global	_start
_start:
	ldr	x0, =PMC_BASE
	adr	x1, bl31_params
	str	w1, [x0, #PMC_SECURE_SCRATCH108]
	adr	x1, plat_params
	str	w1, [x0, #PMC_SECURE_SCRATCH109]
	ldr	w1, =BL31_PARAMS_MAGIC
	str	w1, [x0, #PMC_SECURE_SCRATCH110]
	ldr	x2, =TZDRAM_BASE
	br	x2

	.ltorg
	.balign	8
bl31_params:
	.byte	3, 1			/* PARAM_BL31, VERSION_1 */
	.hword	48
	.word	0			/* secure */
	.quad	0, 0, 0
	.quad	bl33_ep_info
	.quad	0

bl33_ep_info:
	.byte	1, 1			/* PARAM_EP, VERSION_1 */
	.hword	88
	.word	1			/* non-secure */
	.quad	BL33_BASE
	.word	BL33_SPSR
	.word	0
	.quad	BL33_ARG0		/* x0: the DTB for a Linux BL33 */
	.fill	7, 8, 0

plat_params:
	.quad	TZDRAM_SIZE
	.quad	TZDRAM_BASE
	.word	1			/* UART-A */
	.word	0
	.quad	0			/* boot profiler */
	.quad	0, 0			/* no SC7-entry firmware */
	.word	0
	.word	0			/* no extra features */
	.quad	0, 0			/* EMC table */
	.quad	0, 0			/* R2P payload */
	.quad	0x3			/* PMC non-secure, no SC7 base restriction */
