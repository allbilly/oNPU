	.text
	.file	"attn_bench.c"
	.section	.rodata.cst8,"aM",@progbits,8
	.p2align	3                               // -- Begin function main
.LCPI0_0:
	.word	40                              // 0x28
	.word	128                             // 0x80
.LCPI0_2:
	.word	256                             // 0x100
	.word	639                             // 0x27f
.LCPI0_3:
	.xword	0x3e112e0be826d695              // double 1.0000000000000001E-9
	.section	.rodata.cst16,"aM",@progbits,16
	.p2align	4
.LCPI0_1:
	.word	512                             // 0x200
	.word	288                             // 0x120
	.word	256                             // 0x100
	.word	32                              // 0x20
	.text
	.globl	main
	.p2align	4
	.type	main,@function
main:                                   // @main
	.cfi_startproc
// %bb.0:
	stp	d11, d10, [sp, #-128]!          // 16-byte Folded Spill
	stp	d9, d8, [sp, #16]               // 16-byte Folded Spill
	stp	x29, x30, [sp, #32]             // 16-byte Folded Spill
	stp	x28, x27, [sp, #48]             // 16-byte Folded Spill
	stp	x26, x25, [sp, #64]             // 16-byte Folded Spill
	stp	x24, x23, [sp, #80]             // 16-byte Folded Spill
	stp	x22, x21, [sp, #96]             // 16-byte Folded Spill
	stp	x20, x19, [sp, #112]            // 16-byte Folded Spill
	add	x29, sp, #32
	sub	sp, sp, #400
	.cfi_def_cfa w29, 96
	.cfi_offset w19, -8
	.cfi_offset w20, -16
	.cfi_offset w21, -24
	.cfi_offset w22, -32
	.cfi_offset w23, -40
	.cfi_offset w24, -48
	.cfi_offset w25, -56
	.cfi_offset w26, -64
	.cfi_offset w27, -72
	.cfi_offset w28, -80
	.cfi_offset w30, -88
	.cfi_offset w29, -96
	.cfi_offset b8, -104
	.cfi_offset b9, -112
	.cfi_offset b10, -120
	.cfi_offset b11, -128
	mov	x19, x1
	mov	w20, w0
	adrp	x8, :got:stdout
	ldr	x8, [x8, :got_lo12:stdout]
	ldr	x0, [x8]
	mov	x1, xzr
	mov	w2, #2
	mov	x3, xzr
	bl	setvbuf
	cmp	w20, #2
	b.lt	.LBB0_3
// %bb.1:
	ldr	x0, [x19, #8]
	adrp	x1, .L.str
	add	x1, x1, :lo12:.L.str
	bl	strcmp
	cmp	w0, #0
	cset	w8, eq
	str	w8, [sp, #4]                    // 4-byte Folded Spill
	cmp	w20, #2
	b.ne	.LBB0_83
// %bb.2:
	mov	w22, wzr
	b	.LBB0_4
.LBB0_3:
	mov	w22, wzr
	str	wzr, [sp, #4]                   // 4-byte Folded Spill
.LBB0_4:
	mov	w23, #128
.LBB0_5:
	mov	w0, #589824
	bl	malloc
	mov	x25, x0
	mov	w0, #5242880
	bl	malloc
	mov	x24, x0
	mov	w0, #655360
	bl	malloc
	mov	x26, x0
	mov	w0, #1310720
	mov	w1, #4
	bl	calloc
	mov	x21, x0
	mov	w0, #1310720
	mov	w1, #4
	bl	calloc
	str	x0, [sp, #8]                    // 8-byte Folded Spill
	mov	w0, #11
	bl	srand
	mov	x19, xzr
	mov	x20, #281474972516352
	movk	x20, #16863, lsl #48
	fmov	d8, #-0.50000000
.LBB0_6:                                // =>This Inner Loop Header: Depth=1
	bl	rand
	scvtf	d0, w0
	fmov	d1, x20
	fdiv	d0, d0, d1
	fadd	d0, d0, d8
	fadd	d0, d0, d0
	fcvt	s0, d0
	str	s0, [x25, x19]
	add	x19, x19, #4
	cmp	x19, #144, lsl #12              // =589824
	b.ne	.LBB0_6
// %bb.7:
	mov	x19, xzr
	mov	x20, #281474972516352
	movk	x20, #16863, lsl #48
	fmov	d8, #-0.50000000
.LBB0_8:                                // =>This Inner Loop Header: Depth=1
	bl	rand
	scvtf	d0, w0
	fmov	d1, x20
	fdiv	d0, d0, d1
	fadd	d0, d0, d8
	fcvt	s0, d0
	str	s0, [x24, x19]
	add	x19, x19, #4
	cmp	x19, #1280, lsl #12             // =5242880
	b.ne	.LBB0_8
// %bb.9:
	str	x24, [sp, #24]                  // 8-byte Folded Spill
	str	x21, [sp, #48]                  // 8-byte Folded Spill
	mov	x19, xzr
	mov	x20, #281474972516352
	movk	x20, #16863, lsl #48
	fmov	d8, #-0.50000000
.LBB0_10:                               // =>This Inner Loop Header: Depth=1
	bl	rand
	scvtf	d0, w0
	fmov	d1, x20
	fdiv	d0, d0, d1
	fadd	d0, d0, d8
	fcvt	s0, d0
	str	s0, [x26, x19]
	add	x19, x19, #4
	cmp	x19, #160, lsl #12              // =655360
	b.ne	.LBB0_10
// %bb.11:
	str	x26, [sp, #16]                  // 8-byte Folded Spill
	mov	w0, #4608
	movk	w0, #9, lsl #16
	bl	malloc
	mov	x24, x0
	mov	x20, xzr
	add	w21, w23, w22
	stp	x23, x22, [sp, #32]             // 16-byte Folded Spill
	mvn	w8, w22
	add	w9, w21, #15
	mov	w10, w21
	and	x11, x21, #0xfffffffe
	and	w28, w9, #0xfffffff0
	sbfiz	x9, x10, #2, #32
	str	x9, [sp, #96]                   // 8-byte Folded Spill
	add	w8, w28, w8
	sub	w8, w8, w23
	lsl	x8, x8, #2
	sub	x9, x11, #2
	add	x8, x8, #4
	stp	x11, x8, [sp, #80]              // 16-byte Folded Spill
	lsr	x8, x9, #1
	add	x8, x8, #1
	stp	x8, x9, [sp, #64]               // 16-byte Folded Spill
	and	x8, x8, #0xfffffffffffffffe
	str	x8, [sp, #56]                   // 8-byte Folded Spill
	add	x19, x0, #8
	mov	w27, #2
	mov	w22, #4608
	mov	x26, x0
	mov	x23, x25
	b	.LBB0_13
.LBB0_12:                               //   in Loop: Header=BB0_13 Depth=1
	add	x20, x20, #1
	add	x23, x23, #4
	add	x19, x19, #2064
	add	x26, x26, #2064
	add	x27, x27, #516
	cmp	x20, #288
	b.eq	.LBB0_30
.LBB0_13:                               // =>This Loop Header: Depth=1
                                        //     Child Loop BB0_18 Depth 2
                                        //     Child Loop BB0_24 Depth 2
                                        //     Child Loop BB0_27 Depth 2
	cmp	w21, #1
	b.lt	.LBB0_28
// %bb.14:                              //   in Loop: Header=BB0_13 Depth=1
	cmp	w21, #1
	b.ne	.LBB0_16
// %bb.15:                              //   in Loop: Header=BB0_13 Depth=1
	mov	x8, xzr
	b	.LBB0_22
.LBB0_16:                               //   in Loop: Header=BB0_13 Depth=1
	ldr	x8, [sp, #72]                   // 8-byte Folded Reload
	cbz	x8, .LBB0_19
// %bb.17:                              //   in Loop: Header=BB0_13 Depth=1
	mov	x8, xzr
	mov	x9, x19
	mov	x10, x23
	ldr	x11, [sp, #56]                  // 8-byte Folded Reload
.LBB0_18:                               //   Parent Loop BB0_13 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	s0, [x10]
	ldr	s1, [x10, #1152]
	ldr	s2, [x10, #2304]
	ldr	s3, [x10, #3456]
	stp	s0, s1, [x9, #-8]
	add	x8, x8, #4
	subs	x11, x11, #2
	stp	s2, s3, [x9], #16
	add	x10, x10, x22
	b.ne	.LBB0_18
.LBB0_19:                               //   in Loop: Header=BB0_13 Depth=1
	ldr	x9, [sp, #64]                   // 8-byte Folded Reload
	tbz	w9, #0, .LBB0_21
// %bb.20:                              //   in Loop: Header=BB0_13 Depth=1
	add	x9, x20, x20, lsl #7
	lsl	x9, x9, #2
	orr	x10, x8, #0x1
	mov	w12, #288
	madd	x11, x8, x12, x20
	madd	x12, x10, x12, x20
	ldr	s0, [x25, x11, lsl #2]
	ldr	s1, [x25, x12, lsl #2]
	add	x8, x9, x8
	str	s0, [x24, x8, lsl #2]
	add	x8, x9, x10
	str	s1, [x24, x8, lsl #2]
.LBB0_21:                               //   in Loop: Header=BB0_13 Depth=1
	ldr	x8, [sp, #80]                   // 8-byte Folded Reload
	cmp	x8, x21
	b.eq	.LBB0_28
.LBB0_22:                               //   in Loop: Header=BB0_13 Depth=1
	sub	w9, w21, w8
	ands	x10, x9, #0x3
	mov	x9, x8
	b.eq	.LBB0_25
// %bb.23:                              //   in Loop: Header=BB0_13 Depth=1
	add	x9, x8, x8, lsl #3
	lsl	x11, x9, #7
	mov	x9, x8
.LBB0_24:                               //   Parent Loop BB0_13 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	s0, [x23, x11]
	str	s0, [x26, x9, lsl #2]
	add	x9, x9, #1
	add	x11, x11, #1152
	subs	x10, x10, #1
	b.ne	.LBB0_24
.LBB0_25:                               //   in Loop: Header=BB0_13 Depth=1
	mvn	x8, x8
	add	x8, x8, x21
	cmp	x8, #3
	b.lo	.LBB0_28
// %bb.26:                              //   in Loop: Header=BB0_13 Depth=1
	sub	x8, x21, x9
	mov	w10, #1152
	madd	x10, x9, x10, x23
	add	x9, x9, x27
	add	x9, x24, x9, lsl #2
.LBB0_27:                               //   Parent Loop BB0_13 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	s0, [x10]
	ldr	s1, [x10, #1152]
	ldr	s2, [x10, #2304]
	stp	s0, s1, [x9, #-8]
	ldr	s0, [x10, #3456]
	subs	x8, x8, #4
	stp	s2, s0, [x9], #16
	add	x10, x10, x22
	b.ne	.LBB0_27
.LBB0_28:                               //   in Loop: Header=BB0_13 Depth=1
	cmp	w21, w28
	b.ge	.LBB0_12
// %bb.29:                              //   in Loop: Header=BB0_13 Depth=1
	ldp	x2, x8, [sp, #88]               // 16-byte Folded Reload
	mov	w9, #2064
	madd	x8, x20, x9, x8
	add	x0, x24, x8
	mov	w1, wzr
	bl	memset
	b	.LBB0_12
.LBB0_30:
	ldp	x21, x22, [sp, #40]             // 16-byte Folded Reload
	ldp	x8, x28, [sp, #24]              // 16-byte Folded Reload
	stp	x22, x8, [x29, #-176]
	ldr	x8, [sp, #16]                   // 8-byte Folded Reload
	stp	x8, x25, [x29, #-160]
	stur	x24, [x29, #-144]
	adrp	x8, .LCPI0_0
	ldr	d0, [x8, :lo12:.LCPI0_0]
	stur	d0, [x29, #-136]
	stp	w28, w21, [x29, #-128]
	adrp	x8, .LCPI0_1
	adrp	x9, .LCPI0_2
	ldr	d0, [x9, :lo12:.LCPI0_2]
	stur	d0, [x29, #-104]
	ldr	q0, [x8, :lo12:.LCPI0_1]
	mov	w8, #1516
	movk	w8, #15825, lsl #16
	stur	w8, [x29, #-96]
	sub	x20, x29, #176
	stur	xzr, [x20, #92]
	stur	xzr, [x20, #84]
	mov	x8, #4294967296
	stur	x8, [x20, #100]
	stur	q0, [x20, #56]
	adrp	x23, worker
	add	x23, x23, :lo12:worker
	sub	x19, x29, #208
	sub	x0, x29, #208
	mov	x1, xzr
	mov	x2, x23
	mov	x3, xzr
	bl	pthread_create
	add	x0, x19, #8
	mov	x1, xzr
	mov	x2, x23
	mov	w3, #1
	bl	pthread_create
	add	x0, x19, #16
	mov	x1, xzr
	mov	x2, x23
	mov	w3, #2
	bl	pthread_create
	add	x0, x19, #24
	mov	x1, xzr
	mov	x2, x23
	mov	w3, #3
	bl	pthread_create
	ldur	w8, [x29, #-124]
	tbnz	w8, #31, .LBB0_103
// %bb.31:
	ldur	w9, [x29, #-128]
	cmp	w9, #1
	b.lt	.LBB0_103
// %bb.32:
	ldur	w10, [x29, #-132]
	cmp	w9, w10
	b.gt	.LBB0_103
// %bb.33:
	add	x9, x9, x8
	ldur	w8, [x29, #-120]
	cmp	w9, w8
	b.gt	.LBB0_103
// %bb.34:
	cmp	w10, #2
	b.lt	.LBB0_39
// %bb.35:
	mov	w8, wzr
	ldur	s0, [x29, #-96]
	fcmp	s0, #0.0
	b.le	.LBB0_40
// %bb.36:
	mov	w10, #1149239296
	fmov	s1, w10
	fcmp	s0, s1
	b.hi	.LBB0_40
// %bb.37:
	ldursw	x8, [x29, #-116]
	mul	x8, x8, x9
	cbz	x8, .LBB0_85
// %bb.38:
	ldur	x10, [x29, #-152]
	ldr	w9, [x10]
	and	w9, w9, #0x7fffffff
	mov	w11, #1484783616
	cmp	w9, w11
	b.ls	.LBB0_88
.LBB0_39:
	mov	w8, wzr
.LBB0_40:
	mov	w9, #1
	stp	w8, w9, [x29, #-76]
	stp	xzr, xzr, [sp, #128]
	sub	x8, x29, #176
	stp	x8, xzr, [sp, #112]
	adrp	x0, mtx
	add	x0, x0, :lo12:mtx
	bl	pthread_mutex_lock
	adrp	x25, cur_args
	add	x8, sp, #112
	str	x8, [x25, :lo12:cur_args]
	adrp	x26, gen
	ldr	w8, [x26, :lo12:gen]
	add	w8, w8, #1
	str	w8, [x26, :lo12:gen]
	adrp	x27, ack
	str	wzr, [x27, :lo12:ack]
	adrp	x0, cv
	add	x0, x0, :lo12:cv
	bl	pthread_cond_broadcast
	ldr	w8, [x27, :lo12:ack]
	cmp	w8, #3
	b.gt	.LBB0_43
// %bb.41:
	adrp	x23, cv
	add	x23, x23, :lo12:cv
	adrp	x24, mtx
	add	x24, x24, :lo12:mtx
.LBB0_42:                               // =>This Inner Loop Header: Depth=1
	mov	x0, x23
	mov	x1, x24
	bl	pthread_cond_wait
	ldr	w8, [x27, :lo12:ack]
	cmp	w8, #4
	b.lt	.LBB0_42
.LBB0_43:
	adrp	x0, mtx
	add	x0, x0, :lo12:mtx
	bl	pthread_mutex_unlock
	ldur	q0, [x20, #84]
	cmeq	v0.4s, v0.4s, #0
	xtn	v0.4h, v0.4s
	umov	w8, v0.h[0]
	umov	w9, v0.h[1]
	and	w9, w9, #0x1
	bfi	w8, w9, #1, #1
	umov	w9, v0.h[2]
	and	w9, w9, #0x1
	umov	w10, v0.h[3]
	bfi	w8, w9, #2, #1
	bfi	w8, w10, #3, #29
	tst	w8, #0xf
	b.ne	.LBB0_103
// %bb.44:
	ldur	w8, [x29, #-124]
	tbnz	w8, #31, .LBB0_103
// %bb.45:
	ldur	w9, [x29, #-128]
	cmp	w9, #1
	b.lt	.LBB0_103
// %bb.46:
	ldur	w10, [x29, #-132]
	cmp	w9, w10
	b.gt	.LBB0_103
// %bb.47:
	add	x9, x9, x8
	ldur	w8, [x29, #-120]
	cmp	w9, w8
	b.gt	.LBB0_103
// %bb.48:
	cmp	w10, #2
	b.lt	.LBB0_53
// %bb.49:
	mov	w8, wzr
	ldur	s0, [x29, #-96]
	fcmp	s0, #0.0
	b.le	.LBB0_54
// %bb.50:
	mov	w10, #1149239296
	fmov	s1, w10
	fcmp	s0, s1
	b.hi	.LBB0_54
// %bb.51:
	ldursw	x8, [x29, #-116]
	mul	x8, x8, x9
	cbz	x8, .LBB0_86
// %bb.52:
	ldur	x10, [x29, #-152]
	ldr	w9, [x10]
	and	w9, w9, #0x7fffffff
	mov	w11, #1484783616
	cmp	w9, w11
	b.ls	.LBB0_91
.LBB0_53:
	mov	w8, wzr
.LBB0_54:
	mov	w9, #1
	stp	w8, w9, [x29, #-76]
	stp	xzr, xzr, [sp, #128]
	sub	x8, x29, #176
	stp	x8, xzr, [sp, #112]
	adrp	x0, mtx
	add	x0, x0, :lo12:mtx
	bl	pthread_mutex_lock
	add	x8, sp, #112
	str	x8, [x25, :lo12:cur_args]
	ldr	w8, [x26, :lo12:gen]
	add	w8, w8, #1
	str	w8, [x26, :lo12:gen]
	str	wzr, [x27, :lo12:ack]
	adrp	x0, cv
	add	x0, x0, :lo12:cv
	bl	pthread_cond_broadcast
	ldr	w8, [x27, :lo12:ack]
	cmp	w8, #3
	b.gt	.LBB0_57
// %bb.55:
	adrp	x23, cv
	add	x23, x23, :lo12:cv
	adrp	x24, mtx
	add	x24, x24, :lo12:mtx
.LBB0_56:                               // =>This Inner Loop Header: Depth=1
	mov	x0, x23
	mov	x1, x24
	bl	pthread_cond_wait
	ldr	w8, [x27, :lo12:ack]
	cmp	w8, #4
	b.lt	.LBB0_56
.LBB0_57:
	adrp	x0, mtx
	add	x0, x0, :lo12:mtx
	bl	pthread_mutex_unlock
	ldur	q0, [x20, #84]
	cmeq	v0.4s, v0.4s, #0
	xtn	v0.4h, v0.4s
	umov	w8, v0.h[0]
	umov	w9, v0.h[1]
	and	w9, w9, #0x1
	bfi	w8, w9, #1, #1
	umov	w9, v0.h[2]
	and	w9, w9, #0x1
	umov	w10, v0.h[3]
	bfi	w8, w9, #2, #1
	bfi	w8, w10, #3, #29
	tst	w8, #0xf
	b.ne	.LBB0_103
// %bb.58:
	mov	x8, xzr
	mov	w9, #403
	movk	w9, #256, lsl #16
	mov	w4, #40389
	movk	w4, #33052, lsl #16
.LBB0_59:                               // =>This Inner Loop Header: Depth=1
	add	x10, x22, x8
	ldrb	w11, [x10]
	eor	w11, w4, w11
	mul	w11, w11, w9
	ldrb	w10, [x10, #1]
	eor	w10, w11, w10
	mul	w4, w10, w9
	add	x8, x8, #2
	cmp	x8, #1280, lsl #12              // =5242880
	b.ne	.LBB0_59
// %bb.60:
	adrp	x0, .L.str.1
	add	x0, x0, :lo12:.L.str.1
	mov	w1, w28
	mov	w2, w21
	mov	w3, #2
	bl	printf
	ldr	w8, [sp, #4]                    // 4-byte Folded Reload
	tbz	w8, #0, .LBB0_62
// %bb.61:
	adrp	x0, .L.str.3
	add	x0, x0, :lo12:.L.str.3
	adrp	x1, .L.str.4
	add	x1, x1, :lo12:.L.str.4
	bl	fopen
	mov	x21, x0
	mov	x0, x22
	mov	w1, #4
	mov	w2, #1310720
	mov	x3, x21
	bl	fwrite
	mov	x0, x21
	bl	fclose
	b	.LBB0_72
.LBB0_62:
	stp	xzr, xzr, [sp, #128]
	sub	x8, x29, #176
	stp	x8, xzr, [sp, #112]
	adrp	x0, mtx
	add	x0, x0, :lo12:mtx
	bl	pthread_mutex_lock
	add	x19, sp, #112
	str	x19, [x25, :lo12:cur_args]
	ldr	w8, [x26, :lo12:gen]
	add	w8, w8, #1
	str	w8, [x26, :lo12:gen]
	str	wzr, [x27, :lo12:ack]
	adrp	x0, cv
	add	x0, x0, :lo12:cv
	bl	pthread_cond_broadcast
	ldr	w8, [x27, :lo12:ack]
	cmp	w8, #3
	b.gt	.LBB0_65
// %bb.63:
	adrp	x21, cv
	add	x21, x21, :lo12:cv
	adrp	x22, mtx
	add	x22, x22, :lo12:mtx
.LBB0_64:                               // =>This Inner Loop Header: Depth=1
	mov	x0, x21
	mov	x1, x22
	bl	pthread_cond_wait
	ldr	w8, [x27, :lo12:ack]
	cmp	w8, #4
	b.lt	.LBB0_64
.LBB0_65:
	adrp	x21, mtx
	add	x21, x21, :lo12:mtx
	mov	x0, x21
	bl	pthread_mutex_unlock
	mov	w20, wzr
	mov	x8, #225833675390976
	movk	x8, #16845, lsl #48
	fmov	d8, x8
	adrp	x8, .LCPI0_3
	ldr	d9, [x8, :lo12:.LCPI0_3]
	fmov	d10, #20.00000000
	adrp	x22, cv
	add	x22, x22, :lo12:cv
	b	.LBB0_67
.LBB0_66:                               //   in Loop: Header=BB0_67 Depth=1
	scvtf	d0, x23
	scvtf	d1, x24
	fmadd	d11, d0, d9, d1
	sub	x1, x29, #64
	mov	w0, #1
	bl	clock_gettime
	ldp	d0, d1, [x29, #-64]
	scvtf	d0, d0
	scvtf	d1, d1
	fmadd	d0, d1, d9, d0
	fsub	d0, d0, d11
	fdiv	d0, d0, d10
	mov	x8, #70368744177664
	movk	x8, #16527, lsl #48
	fmov	d1, x8
	fmul	d0, d0, d1
	fcmp	d0, d8
	fcsel	d8, d0, d8, mi
	add	w20, w20, #1
	cmp	w20, #7
	b.eq	.LBB0_71
.LBB0_67:                               // =>This Loop Header: Depth=1
                                        //     Child Loop BB0_69 Depth 2
                                        //       Child Loop BB0_70 Depth 3
	sub	x1, x29, #64
	mov	w0, #1
	bl	clock_gettime
	mov	w28, wzr
	ldp	x24, x23, [x29, #-64]
	b	.LBB0_69
.LBB0_68:                               //   in Loop: Header=BB0_69 Depth=2
	mov	x0, x21
	bl	pthread_mutex_unlock
	add	w28, w28, #1
	cmp	w28, #20
	b.eq	.LBB0_66
.LBB0_69:                               //   Parent Loop BB0_67 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB0_70 Depth 3
	mov	x0, x21
	bl	pthread_mutex_lock
	str	x19, [x25, :lo12:cur_args]
	ldr	w8, [x26, :lo12:gen]
	add	w8, w8, #1
	str	w8, [x26, :lo12:gen]
	str	wzr, [x27, :lo12:ack]
	mov	x0, x22
	bl	pthread_cond_broadcast
	ldr	w8, [x27, :lo12:ack]
	cmp	w8, #3
	b.gt	.LBB0_68
.LBB0_70:                               //   Parent Loop BB0_67 Depth=1
                                        //     Parent Loop BB0_69 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	mov	x0, x22
	mov	x1, x21
	bl	pthread_cond_wait
	ldr	w8, [x27, :lo12:ack]
	cmp	w8, #4
	b.lt	.LBB0_70
	b	.LBB0_68
.LBB0_71:
	mov	x8, #4633922541587529728
	fmov	d0, x8
	fmul	d1, d8, d0
	adrp	x0, .L.str.2
	add	x0, x0, :lo12:.L.str.2
	fmov	d0, d8
	bl	printf
	ldr	x22, [sp, #48]                  // 8-byte Folded Reload
	sub	x20, x29, #176
.LBB0_72:
	ldr	x19, [sp, #8]                   // 8-byte Folded Reload
	mov	x0, x19
	mov	w1, wzr
	mov	w2, #5242880
	bl	memset
	ldp	q0, q1, [x20, #64]
	ldr	q2, [x20, #96]
	stp	q0, q1, [sp, #176]
	str	q2, [sp, #208]
	ldp	q0, q1, [x20]
	stp	q0, q1, [sp, #112]
	ldp	q1, q0, [x20, #32]
	stp	q1, q0, [sp, #144]
	str	x19, [sp, #112]
	ldr	w8, [sp, #164]
	tbnz	w8, #31, .LBB0_103
// %bb.73:
	ldr	w9, [sp, #160]
	cmp	w9, #1
	b.lt	.LBB0_103
// %bb.74:
	ldr	w10, [sp, #156]
	cmp	w9, w10
	b.gt	.LBB0_103
// %bb.75:
	add	x9, x9, x8
	ldr	w8, [sp, #168]
	cmp	w9, w8
	b.gt	.LBB0_103
// %bb.76:
	cmp	w10, #2
	b.lt	.LBB0_81
// %bb.77:
	mov	w8, wzr
	ldr	s0, [sp, #192]
	fcmp	s0, #0.0
	b.le	.LBB0_82
// %bb.78:
	mov	w10, #1149239296
	fmov	s1, w10
	fcmp	s0, s1
	b.hi	.LBB0_82
// %bb.79:
	ldrsw	x8, [sp, #172]
	mul	x8, x8, x9
	cbz	x8, .LBB0_87
// %bb.80:
	ldr	x10, [sp, #136]
	ldr	w9, [x10]
	and	w9, w9, #0x7fffffff
	mov	w11, #1484783616
	cmp	w9, w11
	b.ls	.LBB0_94
.LBB0_81:
	mov	w8, wzr
.LBB0_82:
	mov	w20, #1
	stp	w8, w20, [sp, #212]
	add	x0, sp, #112
	mov	w1, wzr
	mov	w2, #1
	mov	w3, #1
	bl	mla_qk_softmax_part
	mov	x0, x22
	mov	x1, x19
	mov	w2, #5242880
	bl	bcmp
	cmp	w0, #0
	cset	w1, eq
	adrp	x0, .L.str.5
	add	x0, x0, :lo12:.L.str.5
	bl	printf
	adrp	x19, mtx
	add	x19, x19, :lo12:mtx
	mov	x0, x19
	bl	pthread_mutex_lock
	adrp	x8, stop
	strb	w20, [x8, :lo12:stop]
	adrp	x0, cv
	add	x0, x0, :lo12:cv
	bl	pthread_cond_broadcast
	mov	x0, x19
	bl	pthread_mutex_unlock
	ldur	x0, [x29, #-208]
	mov	x1, xzr
	bl	pthread_join
	ldur	x0, [x29, #-200]
	mov	x1, xzr
	bl	pthread_join
	ldur	x0, [x29, #-192]
	mov	x1, xzr
	bl	pthread_join
	ldur	x0, [x29, #-184]
	mov	x1, xzr
	bl	pthread_join
	mov	w0, wzr
	add	sp, sp, #400
	ldp	x20, x19, [sp, #112]            // 16-byte Folded Reload
	ldp	x22, x21, [sp, #96]             // 16-byte Folded Reload
	ldp	x24, x23, [sp, #80]             // 16-byte Folded Reload
	ldp	x26, x25, [sp, #64]             // 16-byte Folded Reload
	ldp	x28, x27, [sp, #48]             // 16-byte Folded Reload
	ldp	x29, x30, [sp, #32]             // 16-byte Folded Reload
	ldp	d9, d8, [sp, #16]               // 16-byte Folded Reload
	ldp	d11, d10, [sp], #128            // 16-byte Folded Reload
	ret
.LBB0_83:
	ldr	x0, [x19, #16]
	mov	x1, xzr
	mov	w2, #10
	bl	strtol
	mov	x22, x0
	cmp	w20, #4
	b.lo	.LBB0_4
// %bb.84:
	ldr	x0, [x19, #24]
	mov	x1, xzr
	mov	w2, #10
	bl	strtol
	mov	x23, x0
	b	.LBB0_5
.LBB0_85:
	mov	w8, #1
	b	.LBB0_40
.LBB0_86:
	mov	w8, #1
	b	.LBB0_54
.LBB0_87:
	mov	w8, #1
	b	.LBB0_82
.LBB0_88:
	mov	x9, xzr
	add	x10, x10, #4
	sub	x11, x8, #1
	mov	w12, #1
	movk	w12, #22656, lsl #16
.LBB0_89:                               // =>This Inner Loop Header: Depth=1
	cmp	x11, x9
	b.eq	.LBB0_97
// %bb.90:                              //   in Loop: Header=BB0_89 Depth=1
	ldr	w13, [x10, x9, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x9, x9, #1
	cmp	w13, w12
	b.lo	.LBB0_89
	b	.LBB0_98
.LBB0_91:
	mov	x9, xzr
	add	x10, x10, #4
	sub	x11, x8, #1
	mov	w12, #1
	movk	w12, #22656, lsl #16
.LBB0_92:                               // =>This Inner Loop Header: Depth=1
	cmp	x11, x9
	b.eq	.LBB0_99
// %bb.93:                              //   in Loop: Header=BB0_92 Depth=1
	ldr	w13, [x10, x9, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x9, x9, #1
	cmp	w13, w12
	b.lo	.LBB0_92
	b	.LBB0_100
.LBB0_94:
	mov	x9, xzr
	add	x10, x10, #4
	sub	x11, x8, #1
	mov	w12, #1
	movk	w12, #22656, lsl #16
.LBB0_95:                               // =>This Inner Loop Header: Depth=1
	cmp	x11, x9
	b.eq	.LBB0_101
// %bb.96:                              //   in Loop: Header=BB0_95 Depth=1
	ldr	w13, [x10, x9, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x9, x9, #1
	cmp	w13, w12
	b.lo	.LBB0_95
	b	.LBB0_102
.LBB0_97:
	mov	x9, x8
.LBB0_98:
	cmp	x9, x8
	cset	w8, hs
	b	.LBB0_40
.LBB0_99:
	mov	x9, x8
.LBB0_100:
	cmp	x9, x8
	cset	w8, hs
	b	.LBB0_54
.LBB0_101:
	mov	x9, x8
.LBB0_102:
	cmp	x9, x8
	cset	w8, hs
	b	.LBB0_82
.LBB0_103:
	brk	#0x1
.Lfunc_end0:
	.size	main, .Lfunc_end0-main
	.cfi_endproc
                                        // -- End function
	.p2align	4                               // -- Begin function worker
	.type	worker,@function
worker:                                 // @worker
	.cfi_startproc
// %bb.0:
	stp	x29, x30, [sp, #-96]!           // 16-byte Folded Spill
	str	x27, [sp, #16]                  // 8-byte Folded Spill
	stp	x26, x25, [sp, #32]             // 16-byte Folded Spill
	stp	x24, x23, [sp, #48]             // 16-byte Folded Spill
	stp	x22, x21, [sp, #64]             // 16-byte Folded Spill
	stp	x20, x19, [sp, #80]             // 16-byte Folded Spill
	mov	x29, sp
	.cfi_def_cfa w29, 96
	.cfi_offset w19, -8
	.cfi_offset w20, -16
	.cfi_offset w21, -24
	.cfi_offset w22, -32
	.cfi_offset w23, -40
	.cfi_offset w24, -48
	.cfi_offset w25, -56
	.cfi_offset w26, -64
	.cfi_offset w27, -80
	.cfi_offset w30, -88
	.cfi_offset w29, -96
	mov	x19, x0
	mov	w24, wzr
	adrp	x20, mtx
	add	x20, x20, :lo12:mtx
	adrp	x22, gen
	adrp	x23, stop
	adrp	x25, cur_args
	adrp	x26, ack
	adrp	x21, cv
	add	x21, x21, :lo12:cv
.LBB1_1:                                // =>This Loop Header: Depth=1
                                        //     Child Loop BB1_2 Depth 2
	mov	x0, x20
	bl	pthread_mutex_lock
.LBB1_2:                                //   Parent Loop BB1_1 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	w8, [x22, :lo12:gen]
	ldrb	w27, [x23, :lo12:stop]
	cmp	w8, w24
	ccmp	w27, #0, #0, eq
	b.ne	.LBB1_4
// %bb.3:                               //   in Loop: Header=BB1_2 Depth=2
	mov	x0, x21
	mov	x1, x20
	bl	pthread_cond_wait
	b	.LBB1_2
.LBB1_4:                                //   in Loop: Header=BB1_1 Depth=1
	mov	w24, w8
	mov	x0, x20
	bl	pthread_mutex_unlock
	cbnz	w27, .LBB1_6
// %bb.5:                               //   in Loop: Header=BB1_1 Depth=1
	ldr	x0, [x25, :lo12:cur_args]
	mov	w1, wzr
	mov	w2, w19
	bl	mla_qk_softmax_worker
	mov	x0, x20
	bl	pthread_mutex_lock
	ldr	w8, [x26, :lo12:ack]
	add	w8, w8, #1
	str	w8, [x26, :lo12:ack]
	mov	x0, x21
	bl	pthread_cond_broadcast
	mov	x0, x20
	bl	pthread_mutex_unlock
	b	.LBB1_1
.LBB1_6:
	mov	x0, xzr
	ldp	x20, x19, [sp, #80]             // 16-byte Folded Reload
	ldp	x22, x21, [sp, #64]             // 16-byte Folded Reload
	ldp	x24, x23, [sp, #48]             // 16-byte Folded Reload
	ldp	x26, x25, [sp, #32]             // 16-byte Folded Reload
	ldr	x27, [sp, #16]                  // 8-byte Folded Reload
	ldp	x29, x30, [sp], #96             // 16-byte Folded Reload
	ret
.Lfunc_end1:
	.size	worker, .Lfunc_end1-worker
	.cfi_endproc
                                        // -- End function
	.section	.rodata.cst16,"aM",@progbits,16
	.p2align	4                               // -- Begin function mla_qk_softmax_part
.LCPI2_0:
	.xword	0                               // 0x0
	.xword	1                               // 0x1
.LCPI2_1:
	.xword	1                               // 0x1
	.xword	2                               // 0x2
	.text
	.p2align	4
	.type	mla_qk_softmax_part,@function
mla_qk_softmax_part:                    // @mla_qk_softmax_part
	.cfi_startproc
// %bb.0:
	stp	d11, d10, [sp, #-128]!          // 16-byte Folded Spill
	stp	d9, d8, [sp, #16]               // 16-byte Folded Spill
	stp	x29, x30, [sp, #32]             // 16-byte Folded Spill
	stp	x28, x27, [sp, #48]             // 16-byte Folded Spill
	stp	x26, x25, [sp, #64]             // 16-byte Folded Spill
	stp	x24, x23, [sp, #80]             // 16-byte Folded Spill
	stp	x22, x21, [sp, #96]             // 16-byte Folded Spill
	stp	x20, x19, [sp, #112]            // 16-byte Folded Spill
	add	x29, sp, #32
	sub	sp, sp, #4, lsl #12             // =16384
	sub	sp, sp, #576
	.cfi_def_cfa w29, 96
	.cfi_offset w19, -8
	.cfi_offset w20, -16
	.cfi_offset w21, -24
	.cfi_offset w22, -32
	.cfi_offset w23, -40
	.cfi_offset w24, -48
	.cfi_offset w25, -56
	.cfi_offset w26, -64
	.cfi_offset w27, -72
	.cfi_offset w28, -80
	.cfi_offset w30, -88
	.cfi_offset w29, -96
	.cfi_offset b8, -104
	.cfi_offset b9, -112
	.cfi_offset b10, -120
	.cfi_offset b11, -128
	str	w3, [sp, #540]                  // 4-byte Folded Spill
                                        // kill: def $w2 killed $w2 def $x2
                                        // kill: def $w1 killed $w1 def $x1
	mov	x20, x0
	ldr	w8, [x0, #40]
	and	w9, w8, #0x1
	ldp	w14, w10, [x0, #48]
	and	w11, w14, #0x3
	orr	w9, w9, w11
	fmov	v30.4s, #1.00000000
	str	q30, [sp, #304]                 // 16-byte Folded Spill
	cbnz	w9, .LBB2_373
// %bb.1:
	cmp	w8, #0
	cinc	w8, w8, lt
	asr	w9, w8, #1
	cmp	w9, w1
	b.le	.LBB2_619
// %bb.2:
	str	wzr, [sp, #160]                 // 4-byte Folded Spill
	add	w26, w10, w14
	ldrsw	x10, [x20, #56]
	add	x4, sp, #568
	lsl	w15, w1, #1
	ldrsw	x11, [x20, #44]
	lsl	w8, w2, #1
	str	w8, [sp, #80]                   // 4-byte Folded Spill
	sxtw	x8, w1
	str	x8, [sp, #152]                  // 8-byte Folded Spill
	add	x30, x4, #1, lsl #12            // =4096
	add	x3, x4, #2, lsl #12             // =8192
	ldpsw	x8, x12, [x20, #64]
	add	x5, x4, #3, lsl #12             // =12288
	mov	w13, w26
	sxtw	x25, w13
	mul	x8, x8, x11
	add	x10, x10, #15
	mul	x11, x12, x11
	str	x11, [sp, #384]                 // 8-byte Folded Spill
	and	x10, x10, #0xfffffffffffffff0
	orr	x10, x10, #0x4
	sxtw	x11, w2
	sxtw	x9, w9
	stp	x9, x11, [sp, #64]              // 16-byte Folded Spill
	lsl	x9, x26, #2
	add	x11, x5, x9
	str	x11, [sp, #136]                 // 8-byte Folded Spill
	add	x11, x3, x9
	str	x11, [sp, #128]                 // 8-byte Folded Spill
	add	x11, x30, x9
	add	x9, x4, x9
	stp	x9, x11, [sp, #112]             // 16-byte Folded Spill
	and	x28, x26, #0xfffffff8
	sub	x2, x28, #8
	lsr	x9, x2, #3
	add	x7, x9, #1
	mov	w9, #8304
	add	x9, x4, x9
	str	x9, [sp, #192]                  // 8-byte Folded Spill
	mov	w9, #8208
	add	x9, x4, x9
	str	x9, [sp, #224]                  // 8-byte Folded Spill
	mov	w9, #4208
	add	x9, x4, x9
	str	x9, [sp, #184]                  // 8-byte Folded Spill
	mov	w9, #4112
	add	x9, x4, x9
	str	x9, [sp, #216]                  // 8-byte Folded Spill
	mov	w9, #12400
	add	x9, x4, x9
	str	x9, [sp, #176]                  // 8-byte Folded Spill
	mov	w9, #12304
	add	x9, x4, x9
	str	x9, [sp, #208]                  // 8-byte Folded Spill
	and	x9, x26, #0xfffffffc
	neg	x23, x9
	mov	w9, #4108
	add	x9, x4, x9
	str	x9, [sp, #104]                  // 8-byte Folded Spill
	mov	w9, #8204
	add	x9, x4, x9
	str	x9, [sp, #96]                   // 8-byte Folded Spill
	mov	w9, #12300
	add	x9, x4, x9
	str	x9, [sp, #88]                   // 8-byte Folded Spill
	add	x9, x8, #1
	str	x9, [sp, #200]                  // 8-byte Folded Spill
	lsl	x24, x8, #2
	mvni	v31.4s, #127, msl #16
	movi	v8.4s, #63, lsl #24
	movi	v9.4s, #191, lsl #24
	movi	v10.4s, #67, lsl #24
	add	x8, x20, #80
	str	x8, [sp, #560]                  // 8-byte Folded Spill
	sub	x19, x26, #1
	and	x27, x26, #0x3
	and	x1, x7, #0x3ffffffffffffffe
	and	x8, x7, #0x3
	str	x8, [sp, #256]                  // 8-byte Folded Spill
	and	x8, x7, #0x3ffffffffffffffc
	str	x8, [sp, #144]                  // 8-byte Folded Spill
	and	x9, x26, #0x7
	str	x10, [sp, #344]                 // 8-byte Folded Spill
	lsl	x21, x10, #2
	add	x8, x4, #64
	str	x8, [sp, #168]                  // 8-byte Folded Spill
	add	x8, x4, #16
	stp	x8, x9, [sp, #232]              // 16-byte Folded Spill
	add	x6, x4, #8
	add	x0, x4, #32
	mov	w22, #43579
	movk	w22, #16312, lsl #16
	str	w15, [sp, #60]                  // 4-byte Folded Spill
	mov	w8, w15
	stp	x3, x30, [sp, #456]             // 16-byte Folded Spill
	str	x5, [sp, #472]                  // 8-byte Folded Spill
	stp	x7, x2, [sp, #440]              // 16-byte Folded Spill
	stp	x6, x1, [sp, #360]              // 16-byte Folded Spill
	str	x0, [sp, #376]                  // 8-byte Folded Spill
	b	.LBB2_4
.LBB2_3:                                //   in Loop: Header=BB2_4 Depth=1
	ldr	x9, [sp, #152]                  // 8-byte Folded Reload
	ldr	x8, [sp, #72]                   // 8-byte Folded Reload
	add	x9, x9, x8
	ldr	w8, [sp, #160]                  // 4-byte Folded Reload
	add	w8, w8, #1
	str	w8, [sp, #160]                  // 4-byte Folded Spill
	ldr	w8, [sp, #80]                   // 4-byte Folded Reload
	ldr	x10, [sp, #432]                 // 8-byte Folded Reload
	add	w8, w10, w8
	str	x9, [sp, #152]                  // 8-byte Folded Spill
	ldr	x10, [sp, #64]                  // 8-byte Folded Reload
	cmp	x9, x10
	b.ge	.LBB2_619
.LBB2_4:                                // =>This Loop Header: Depth=1
                                        //     Child Loop BB2_9 Depth 2
                                        //       Child Loop BB2_15 Depth 3
                                        //       Child Loop BB2_20 Depth 3
                                        //       Child Loop BB2_26 Depth 3
                                        //       Child Loop BB2_31 Depth 3
                                        //       Child Loop BB2_38 Depth 3
                                        //       Child Loop BB2_43 Depth 3
                                        //       Child Loop BB2_49 Depth 3
                                        //       Child Loop BB2_369 Depth 3
                                        //       Child Loop BB2_59 Depth 3
                                        //         Child Loop BB2_61 Depth 4
                                        //         Child Loop BB2_65 Depth 4
                                        //       Child Loop BB2_259 Depth 3
                                        //       Child Loop BB2_262 Depth 3
                                        //       Child Loop BB2_266 Depth 3
                                        //       Child Loop BB2_272 Depth 3
                                        //       Child Loop BB2_275 Depth 3
                                        //       Child Loop BB2_279 Depth 3
                                        //       Child Loop BB2_285 Depth 3
                                        //       Child Loop BB2_288 Depth 3
                                        //       Child Loop BB2_292 Depth 3
                                        //       Child Loop BB2_298 Depth 3
                                        //       Child Loop BB2_301 Depth 3
                                        //       Child Loop BB2_305 Depth 3
                                        //       Child Loop BB2_308 Depth 3
                                        //         Child Loop BB2_310 Depth 4
                                        //           Child Loop BB2_315 Depth 5
                                        //           Child Loop BB2_318 Depth 5
                                        //           Child Loop BB2_322 Depth 5
                                        //           Child Loop BB2_325 Depth 5
                                        //           Child Loop BB2_331 Depth 5
                                        //           Child Loop BB2_336 Depth 5
                                        //       Child Loop BB2_339 Depth 3
                                        //       Child Loop BB2_342 Depth 3
                                        //       Child Loop BB2_200 Depth 3
                                        //       Child Loop BB2_203 Depth 3
                                        //       Child Loop BB2_351 Depth 3
                                        //       Child Loop BB2_354 Depth 3
                                        //       Child Loop BB2_219 Depth 3
                                        //       Child Loop BB2_222 Depth 3
                                        //       Child Loop BB2_357 Depth 3
                                        //       Child Loop BB2_360 Depth 3
                                        //       Child Loop BB2_234 Depth 3
                                        //       Child Loop BB2_237 Depth 3
                                        //       Child Loop BB2_363 Depth 3
                                        //       Child Loop BB2_366 Depth 3
                                        //       Child Loop BB2_249 Depth 3
                                        //       Child Loop BB2_252 Depth 3
	sxtw	x8, w8
	cmp	w14, #1
	str	x8, [sp, #432]                  // 8-byte Folded Spill
	b.lt	.LBB2_3
// %bb.5:                               //   in Loop: Header=BB2_4 Depth=1
	mov	x13, xzr
	str	xzr, [sp, #488]                 // 8-byte Folded Spill
	add	x8, x8, #1
	str	x8, [sp, #336]                  // 8-byte Folded Spill
	ldr	w8, [sp, #160]                  // 4-byte Folded Reload
	ldr	w9, [sp, #60]                   // 4-byte Folded Reload
	ldr	w10, [sp, #80]                  // 4-byte Folded Reload
	madd	w8, w10, w8, w9
	ldr	x9, [sp, #152]                  // 8-byte Folded Reload
	lsl	w9, w9, #1
	sxtw	x10, w9
	orr	w9, w9, #0x1
	sxtw	x9, w9
	str	x9, [sp, #352]                  // 8-byte Folded Spill
	sxtw	x9, w8
	orr	w8, w8, #0x1
	sxtw	x8, w8
	stp	x8, x9, [sp, #288]              // 16-byte Folded Spill
	str	x10, [sp, #392]                 // 8-byte Folded Spill
	orr	x8, x10, #0x1
	str	x8, [sp, #280]                  // 8-byte Folded Spill
	mov	w8, #1
	str	x8, [sp, #496]                  // 8-byte Folded Spill
	b	.LBB2_9
.LBB2_6:                                //   in Loop: Header=BB2_9 Depth=2
	ldr	x15, [x20]
	ldr	w8, [sp, #540]                  // 4-byte Folded Reload
	cbz	w8, .LBB2_193
// %bb.7:                               //   in Loop: Header=BB2_9 Depth=2
	ldrsw	x8, [x20, #72]
	ldr	x9, [sp, #424]                  // 8-byte Folded Reload
	mul	x9, x9, x8
	add	x5, x15, x9, lsl #2
	ldr	x11, [sp, #520]                 // 8-byte Folded Reload
	ldr	x9, [sp, #352]                  // 8-byte Folded Reload
	ldr	x10, [sp, #504]                 // 8-byte Folded Reload
	madd	x9, x10, x9, x11
	mul	x9, x9, x8
	add	x6, x15, x9, lsl #2
	ldr	x10, [sp, #416]                 // 8-byte Folded Reload
	mul	x10, x10, x8
	add	x7, x15, x10, lsl #2
	add	x8, x8, x9
	add	x8, x15, x8, lsl #2
	add	x1, sp, #568
	str	w11, [sp, #8]
	str	x8, [sp]
	mov	x0, x20
	mov	x2, x30
	ldr	x4, [sp, #472]                  // 8-byte Folded Reload
	bl	mla_pv_row2x2
	ldr	x13, [sp, #520]                 // 8-byte Folded Reload
	movi	v10.4s, #67, lsl #24
	movi	v9.4s, #191, lsl #24
	movi	v8.4s, #63, lsl #24
	mvni	v31.4s, #127, msl #16
	ldp	x7, x2, [sp, #440]              // 16-byte Folded Reload
	ldp	x30, x5, [sp, #464]             // 16-byte Folded Reload
	ldr	x3, [sp, #456]                  // 8-byte Folded Reload
	add	x4, sp, #568
	ldr	q30, [sp, #304]                 // 16-byte Folded Reload
	ldr	w14, [x20, #48]
.LBB2_8:                                //   in Loop: Header=BB2_9 Depth=2
	add	x13, x13, #2
	ldr	x8, [sp, #488]                  // 8-byte Folded Reload
	add	x9, x8, #1
	ldr	x8, [sp, #496]                  // 8-byte Folded Reload
	add	x8, x8, #2
	stp	x9, x8, [sp, #488]              // 16-byte Folded Spill
	cmp	w14, w13
	b.le	.LBB2_3
.LBB2_9:                                //   Parent Loop BB2_4 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB2_15 Depth 3
                                        //       Child Loop BB2_20 Depth 3
                                        //       Child Loop BB2_26 Depth 3
                                        //       Child Loop BB2_31 Depth 3
                                        //       Child Loop BB2_38 Depth 3
                                        //       Child Loop BB2_43 Depth 3
                                        //       Child Loop BB2_49 Depth 3
                                        //       Child Loop BB2_369 Depth 3
                                        //       Child Loop BB2_59 Depth 3
                                        //         Child Loop BB2_61 Depth 4
                                        //         Child Loop BB2_65 Depth 4
                                        //       Child Loop BB2_259 Depth 3
                                        //       Child Loop BB2_262 Depth 3
                                        //       Child Loop BB2_266 Depth 3
                                        //       Child Loop BB2_272 Depth 3
                                        //       Child Loop BB2_275 Depth 3
                                        //       Child Loop BB2_279 Depth 3
                                        //       Child Loop BB2_285 Depth 3
                                        //       Child Loop BB2_288 Depth 3
                                        //       Child Loop BB2_292 Depth 3
                                        //       Child Loop BB2_298 Depth 3
                                        //       Child Loop BB2_301 Depth 3
                                        //       Child Loop BB2_305 Depth 3
                                        //       Child Loop BB2_308 Depth 3
                                        //         Child Loop BB2_310 Depth 4
                                        //           Child Loop BB2_315 Depth 5
                                        //           Child Loop BB2_318 Depth 5
                                        //           Child Loop BB2_322 Depth 5
                                        //           Child Loop BB2_325 Depth 5
                                        //           Child Loop BB2_331 Depth 5
                                        //           Child Loop BB2_336 Depth 5
                                        //       Child Loop BB2_339 Depth 3
                                        //       Child Loop BB2_342 Depth 3
                                        //       Child Loop BB2_200 Depth 3
                                        //       Child Loop BB2_203 Depth 3
                                        //       Child Loop BB2_351 Depth 3
                                        //       Child Loop BB2_354 Depth 3
                                        //       Child Loop BB2_219 Depth 3
                                        //       Child Loop BB2_222 Depth 3
                                        //       Child Loop BB2_357 Depth 3
                                        //       Child Loop BB2_360 Depth 3
                                        //       Child Loop BB2_234 Depth 3
                                        //       Child Loop BB2_237 Depth 3
                                        //       Child Loop BB2_363 Depth 3
                                        //       Child Loop BB2_366 Depth 3
                                        //       Child Loop BB2_249 Depth 3
                                        //       Child Loop BB2_252 Depth 3
	ldrsw	x9, [x20, #44]
	ldp	x15, x8, [sp, #384]             // 16-byte Folded Reload
	str	x9, [sp, #504]                  // 8-byte Folded Spill
	mul	x8, x9, x8
	str	x13, [sp, #520]                 // 8-byte Folded Spill
	stp	x8, x14, [sp, #400]             // 16-byte Folded Spill
	add	x16, x8, x13
	ldpsw	x12, x11, [x20, #64]
	mul	x8, x16, x12
	orr	x17, x16, #0x1
	ldr	x6, [x20, #8]
	mul	x9, x17, x12
	add	x10, x6, x8, lsl #2
	add	x8, x10, x24
	str	x8, [sp, #544]                  // 8-byte Folded Spill
	add	x1, x6, x9, lsl #2
	str	x10, [sp, #552]                 // 8-byte Folded Spill
	mov	x13, x1
	cbz	w11, .LBB2_11
// %bb.10:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	x13, [x20, #16]
	mul	x9, x16, x11
	add	x9, x13, x9, lsl #2
	str	x9, [sp, #552]                  // 8-byte Folded Spill
	add	x9, x9, x15, lsl #2
	str	x9, [sp, #544]                  // 8-byte Folded Spill
	mul	x14, x17, x11
	add	x13, x13, x14, lsl #2
.LBB2_11:                               //   in Loop: Header=BB2_9 Depth=2
	stp	x17, x16, [sp, #416]            // 16-byte Folded Spill
	add	x0, x1, x24
	add	x14, x13, x15, lsl #2
	cmp	w11, #0
	csel	x9, x0, x14, eq
	str	x9, [sp, #528]                  // 8-byte Folded Spill
	ldr	w14, [x20, #100]
	mov	w9, w26
	str	x9, [sp, #512]                  // 8-byte Folded Spill
	cbz	w14, .LBB2_54
// %bb.12:                              //   in Loop: Header=BB2_9 Depth=2
	cbz	w12, .LBB2_23
// %bb.13:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	w10, [x10]
	and	w10, w10, #0x7fffffff
	mov	w9, #1484783616
	cmp	w10, w9
	mov	w9, #1
	movk	w9, #22656, lsl #16
	mov	w10, w26
	str	x10, [sp, #512]                 // 8-byte Folded Spill
	b.hi	.LBB2_36
// %bb.14:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x15, xzr
	ldr	x10, [sp, #432]                 // 8-byte Folded Reload
	ldr	x14, [sp, #520]                 // 8-byte Folded Reload
	ldr	x16, [sp, #504]                 // 8-byte Folded Reload
	madd	x10, x10, x16, x14
	mul	x14, x10, x12
	add	x10, x6, x14, lsl #2
	add	x16, x10, #4
	sub	x10, x12, #1
.LBB2_15:                               //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x10, x15
	b.eq	.LBB2_18
// %bb.16:                              //   in Loop: Header=BB2_15 Depth=3
	ldr	w17, [x16, x15, lsl #2]
	and	w17, w17, #0x7fffffff
	add	x15, x15, #1
	cmp	w17, w9
	b.lo	.LBB2_15
// %bb.17:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x15, x12
	mov	w9, w26
	str	x9, [sp, #512]                  // 8-byte Folded Spill
	b.lo	.LBB2_35
.LBB2_18:                               //   in Loop: Header=BB2_9 Depth=2
	ldr	w8, [x8]
	and	w8, w8, #0x7fffffff
	mov	w9, #1484783616
	cmp	w8, w9
	mov	w8, w26
	str	x8, [sp, #512]                  // 8-byte Folded Spill
	b.hi	.LBB2_35
// %bb.19:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #200]                  // 8-byte Folded Reload
	add	x15, x6, x9, lsl #2
	mov	w9, #1
	movk	w9, #22656, lsl #16
	add	x14, x15, x14, lsl #2
.LBB2_20:                               //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x10, x8
	b.eq	.LBB2_23
// %bb.21:                              //   in Loop: Header=BB2_20 Depth=3
	ldr	w15, [x14, x8, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x8, x8, #1
	cmp	w15, w9
	b.lo	.LBB2_20
// %bb.22:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x8, x12
	mov	w8, w26
	str	x8, [sp, #512]                  // 8-byte Folded Spill
	b.lo	.LBB2_35
.LBB2_23:                               //   in Loop: Header=BB2_9 Depth=2
	cbz	w11, .LBB2_34
// %bb.24:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #552]                  // 8-byte Folded Reload
	ldr	w8, [x8]
	and	w8, w8, #0x7fffffff
	mov	w9, #1484783616
	cmp	w8, w9
	mov	w9, #1
	movk	w9, #22656, lsl #16
	mov	w8, w26
	str	x8, [sp, #512]                  // 8-byte Folded Spill
	b.hi	.LBB2_35
// %bb.25:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x10, xzr
	ldr	x8, [sp, #552]                  // 8-byte Folded Reload
	add	x14, x8, #4
	sub	x8, x11, #1
.LBB2_26:                               //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x8, x10
	b.eq	.LBB2_29
// %bb.27:                              //   in Loop: Header=BB2_26 Depth=3
	ldr	w15, [x14, x10, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x10, x10, #1
	cmp	w15, w9
	b.lo	.LBB2_26
// %bb.28:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x10, x11
	mov	w9, w26
	str	x9, [sp, #512]                  // 8-byte Folded Spill
	b.lo	.LBB2_35
.LBB2_29:                               //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #544]                  // 8-byte Folded Reload
	ldr	w10, [x9]
	and	w10, w10, #0x7fffffff
	mov	w9, #1484783616
	cmp	w10, w9
	mov	w9, #1
	movk	w9, #22656, lsl #16
	mov	w10, w26
	str	x10, [sp, #512]                 // 8-byte Folded Spill
	b.hi	.LBB2_35
// %bb.30:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x10, xzr
	ldr	x14, [sp, #544]                 // 8-byte Folded Reload
	add	x14, x14, #4
.LBB2_31:                               //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x8, x10
	b.eq	.LBB2_34
// %bb.32:                              //   in Loop: Header=BB2_31 Depth=3
	ldr	w15, [x14, x10, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x10, x10, #1
	cmp	w15, w9
	b.lo	.LBB2_31
// %bb.33:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x10, x11
	mov	w8, w26
	str	x8, [sp, #512]                  // 8-byte Folded Spill
	b.lo	.LBB2_35
.LBB2_34:                               //   in Loop: Header=BB2_9 Depth=2
	ldr	w8, [x20, #52]
	ldr	x9, [sp, #520]                  // 8-byte Folded Reload
	orr	w10, w9, #0x1
	add	w8, w10, w8
	str	x8, [sp, #512]                  // 8-byte Folded Spill
.LBB2_35:                               //   in Loop: Header=BB2_9 Depth=2
	cbz	w12, .LBB2_46
.LBB2_36:                               //   in Loop: Header=BB2_9 Depth=2
	ldr	w8, [x1]
	and	w8, w8, #0x7fffffff
	mov	w9, #1484783616
	cmp	w8, w9
	b.hi	.LBB2_53
// %bb.37:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x14, xzr
	ldr	x8, [sp, #432]                  // 8-byte Folded Reload
	ldp	x9, x10, [sp, #496]             // 16-byte Folded Reload
	madd	x8, x8, x10, x9
	mul	x10, x8, x12
	add	x8, x6, x10, lsl #2
	add	x15, x8, #4
	sub	x8, x12, #1
	mov	w9, #1
	movk	w9, #22656, lsl #16
.LBB2_38:                               //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x8, x14
	b.eq	.LBB2_41
// %bb.39:                              //   in Loop: Header=BB2_38 Depth=3
	ldr	w16, [x15, x14, lsl #2]
	and	w16, w16, #0x7fffffff
	add	x14, x14, #1
	cmp	w16, w9
	b.lo	.LBB2_38
// %bb.40:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x14, x12
	b.lo	.LBB2_53
.LBB2_41:                               //   in Loop: Header=BB2_9 Depth=2
	ldr	w14, [x0]
	and	w14, w14, #0x7fffffff
	mov	w9, #1484783616
	cmp	w14, w9
	b.hi	.LBB2_53
// %bb.42:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x14, xzr
	ldr	x9, [sp, #200]                  // 8-byte Folded Reload
	add	x15, x6, x9, lsl #2
	add	x10, x15, x10, lsl #2
	mov	w9, #1
	movk	w9, #22656, lsl #16
.LBB2_43:                               //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x8, x14
	b.eq	.LBB2_46
// %bb.44:                              //   in Loop: Header=BB2_43 Depth=3
	ldr	w15, [x10, x14, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x14, x14, #1
	cmp	w15, w9
	b.lo	.LBB2_43
// %bb.45:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x14, x12
	mov	w9, w26
	b.lo	.LBB2_54
.LBB2_46:                               //   in Loop: Header=BB2_9 Depth=2
	cbz	w11, .LBB2_372
// %bb.47:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	w8, [x13]
	and	w8, w8, #0x7fffffff
	mov	w9, #1484783616
	cmp	w8, w9
	b.hi	.LBB2_53
// %bb.48:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x10, xzr
	add	x14, x13, #4
	sub	x8, x11, #1
	mov	w9, #1
	movk	w9, #22656, lsl #16
.LBB2_49:                               //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x8, x10
	b.eq	.LBB2_52
// %bb.50:                              //   in Loop: Header=BB2_49 Depth=3
	ldr	w15, [x14, x10, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x10, x10, #1
	cmp	w15, w9
	b.lo	.LBB2_49
// %bb.51:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x10, x11
	b.lo	.LBB2_53
.LBB2_52:                               //   in Loop: Header=BB2_9 Depth=2
	ldr	x14, [sp, #528]                 // 8-byte Folded Reload
	ldr	w10, [x14]
	and	w10, w10, #0x7fffffff
	mov	w9, #1484783616
	cmp	w10, w9
	b.ls	.LBB2_368
.LBB2_53:                               //   in Loop: Header=BB2_9 Depth=2
	mov	w9, w26
.LBB2_54:                               //   in Loop: Header=BB2_9 Depth=2
	ldr	x14, [sp, #512]                 // 8-byte Folded Reload
	cmp	w14, w9
	csel	w1, w14, w9, gt
	cmp	w1, #0
	str	x9, [sp, #480]                  // 8-byte Folded Spill
	b.le	.LBB2_205
// %bb.55:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x2, xzr
	and	x8, x11, #0xffffffff
	mov	w10, w9
	sxtw	x11, w10
	mov	w10, w14
	sxtw	x0, w10
	and	x9, x12, #0xffffffff
	ldr	x10, [sp, #432]                 // 8-byte Folded Reload
	ldr	x14, [sp, #504]                 // 8-byte Folded Reload
	mul	x10, x10, x14
	ldr	x14, [sp, #496]                 // 8-byte Folded Reload
	add	x14, x14, x10
	mul	x14, x14, x12
	add	x5, x6, x14, lsl #2
	ldr	x14, [sp, #520]                 // 8-byte Folded Reload
	add	x10, x14, x10
	mul	x10, x10, x12
	add	x6, x6, x10, lsl #2
	ldr	x10, [sp, #344]                 // 8-byte Folded Reload
	orr	x14, xzr, #0x8
	madd	x7, x10, x12, x14
	mov	w30, #8
	b	.LBB2_59
.LBB2_56:                               //   in Loop: Header=BB2_59 Depth=3
	ldr	s2, [x15]
	fmul	s1, s2, v1.s[3]
	fmul	s0, s2, v0.s[3]
.LBB2_57:                               //   in Loop: Header=BB2_59 Depth=3
	str	s1, [x14, #8192]
	str	s0, [x14, #12288]
.LBB2_58:                               //   in Loop: Header=BB2_59 Depth=3
	add	x2, x2, #16
	add	x30, x30, #16
	add	x7, x7, #16
	cmp	x2, x1
	b.hs	.LBB2_192
.LBB2_59:                               //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_61 Depth 4
                                        //         Child Loop BB2_65 Depth 4
	cmp	w12, #1
	b.lt	.LBB2_63
// %bb.60:                              //   in Loop: Header=BB2_59 Depth=3
	movi	v22.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	ldr	x14, [x20, #32]
	movi	v7.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	mov	x3, x6
	movi	v23.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	mov	x17, x5
	movi	v6.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	mov	x10, x9
	movi	v21.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	add	x14, x14, x30, lsl #2
	movi	v5.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	mov	x15, x6
	mov	x16, x5
	movi	v0.2d, #0000000000000000
.LBB2_61:                               //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        //       Parent Loop BB2_59 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	q25, q26, [x14, #-32]
	ldp	q27, q24, [x14]
	ld1r	{ v28.4s }, [x15], #4
	fmla	v22.4s, v25.4s, v28.4s
	fmla	v19.4s, v26.4s, v28.4s
	fmla	v7.4s, v27.4s, v28.4s
	fmla	v3.4s, v24.4s, v28.4s
	ldr	s28, [x3, x24]
	fmla	v23.4s, v25.4s, v28.s[0]
	fmla	v18.4s, v26.4s, v28.s[0]
	ld1r	{ v29.4s }, [x16], #4
	fmla	v6.4s, v27.4s, v28.s[0]
	fmla	v2.4s, v24.4s, v28.s[0]
	fmla	v21.4s, v25.4s, v29.4s
	fmla	v17.4s, v26.4s, v29.4s
	fmla	v5.4s, v27.4s, v29.4s
	fmla	v1.4s, v24.4s, v29.4s
	ldr	s28, [x17, x24]
	fmla	v20.4s, v25.4s, v28.s[0]
	fmla	v16.4s, v26.4s, v28.s[0]
	subs	x10, x10, #1
	fmla	v4.4s, v27.4s, v28.s[0]
	add	x14, x14, x21
	mov	x3, x15
	mov	x17, x16
	fmla	v0.4s, v24.4s, v28.s[0]
	b.ne	.LBB2_61
// %bb.62:                              //   in Loop: Header=BB2_59 Depth=3
	cmp	w8, #1
	b.ge	.LBB2_64
	b	.LBB2_66
.LBB2_63:                               //   in Loop: Header=BB2_59 Depth=3
	movi	v0.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	cmp	w8, #1
	b.lt	.LBB2_66
.LBB2_64:                               //   in Loop: Header=BB2_59 Depth=3
	ldr	x14, [sp, #552]                 // 8-byte Folded Reload
	ldr	x10, [x20, #32]
	ldr	x15, [sp, #544]                 // 8-byte Folded Reload
	mov	x16, x13
	add	x10, x10, x7, lsl #2
	ldr	x17, [sp, #528]                 // 8-byte Folded Reload
	mov	x3, x8
.LBB2_65:                               //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        //       Parent Loop BB2_59 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	q24, q25, [x10, #-32]
	ldp	q26, q27, [x10]
	ld1r	{ v28.4s }, [x14], #4
	fmla	v22.4s, v24.4s, v28.4s
	fmla	v19.4s, v25.4s, v28.4s
	fmla	v7.4s, v26.4s, v28.4s
	ld1r	{ v29.4s }, [x15], #4
	fmla	v3.4s, v27.4s, v28.4s
	fmla	v23.4s, v24.4s, v29.4s
	fmla	v18.4s, v25.4s, v29.4s
	ld1r	{ v28.4s }, [x16], #4
	fmla	v6.4s, v26.4s, v29.4s
	fmla	v2.4s, v27.4s, v29.4s
	fmla	v21.4s, v24.4s, v28.4s
	fmla	v17.4s, v25.4s, v28.4s
	fmla	v5.4s, v26.4s, v28.4s
	fmla	v1.4s, v27.4s, v28.4s
	ld1r	{ v28.4s }, [x17], #4
	fmla	v20.4s, v24.4s, v28.4s
	fmla	v16.4s, v25.4s, v28.4s
	fmla	v4.4s, v26.4s, v28.4s
	subs	x3, x3, #1
	add	x10, x10, x21
	fmla	v0.4s, v27.4s, v28.4s
	b.ne	.LBB2_65
.LBB2_66:                               //   in Loop: Header=BB2_59 Depth=3
	cmp	x2, x25
	add	x4, sp, #568
	ldr	x15, [sp, #560]                 // 8-byte Folded Reload
	b.ge	.LBB2_74
// %bb.67:                              //   in Loop: Header=BB2_59 Depth=3
	cmp	x2, x0
	b.ge	.LBB2_69
// %bb.68:                              //   in Loop: Header=BB2_59 Depth=3
	ldr	s25, [x15]
	fmul	s24, s25, v22.s[0]
	fmul	s25, s25, v23.s[0]
	b	.LBB2_70
.LBB2_69:                               //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s24, w10
	fmov	s25, s24
.LBB2_70:                               //   in Loop: Header=BB2_59 Depth=3
	add	x10, x4, x2, lsl #2
	str	s24, [x10]
	str	s25, [x10, #4096]
	cmp	x2, x11
	b.ge	.LBB2_72
// %bb.71:                              //   in Loop: Header=BB2_59 Depth=3
	ldr	s25, [x15]
	fmul	s24, s25, v21.s[0]
	fmul	s25, s25, v20.s[0]
	b	.LBB2_73
.LBB2_72:                               //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s24, w14
	fmov	s25, s24
.LBB2_73:                               //   in Loop: Header=BB2_59 Depth=3
	str	s24, [x10, #8192]
	str	s25, [x10, #12288]
.LBB2_74:                               //   in Loop: Header=BB2_59 Depth=3
	orr	x10, x2, #0x1
	cmp	x10, x25
	b.ge	.LBB2_82
// %bb.75:                              //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_77
// %bb.76:                              //   in Loop: Header=BB2_59 Depth=3
	ldr	s25, [x15]
	fmul	s24, s25, v22.s[1]
	fmul	s25, s25, v23.s[1]
	b	.LBB2_78
.LBB2_77:                               //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s24, w14
	fmov	s25, s24
.LBB2_78:                               //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s24, [x14]
	str	s25, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_80
// %bb.79:                              //   in Loop: Header=BB2_59 Depth=3
	ldr	s25, [x15]
	fmul	s24, s25, v21.s[1]
	fmul	s25, s25, v20.s[1]
	b	.LBB2_81
.LBB2_80:                               //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s24, w10
	fmov	s25, s24
.LBB2_81:                               //   in Loop: Header=BB2_59 Depth=3
	str	s24, [x14, #8192]
	str	s25, [x14, #12288]
.LBB2_82:                               //   in Loop: Header=BB2_59 Depth=3
	orr	x10, x2, #0x2
	cmp	x10, x25
	b.ge	.LBB2_90
// %bb.83:                              //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_85
// %bb.84:                              //   in Loop: Header=BB2_59 Depth=3
	ldr	s25, [x15]
	fmul	s24, s25, v22.s[2]
	fmul	s25, s25, v23.s[2]
	b	.LBB2_86
.LBB2_85:                               //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s24, w14
	fmov	s25, s24
.LBB2_86:                               //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s24, [x14]
	str	s25, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_88
// %bb.87:                              //   in Loop: Header=BB2_59 Depth=3
	ldr	s25, [x15]
	fmul	s24, s25, v21.s[2]
	fmul	s25, s25, v20.s[2]
	b	.LBB2_89
.LBB2_88:                               //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s24, w10
	fmov	s25, s24
.LBB2_89:                               //   in Loop: Header=BB2_59 Depth=3
	str	s24, [x14, #8192]
	str	s25, [x14, #12288]
.LBB2_90:                               //   in Loop: Header=BB2_59 Depth=3
	orr	x10, x2, #0x3
	cmp	x10, x25
	b.ge	.LBB2_98
// %bb.91:                              //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_93
// %bb.92:                              //   in Loop: Header=BB2_59 Depth=3
	ldr	s24, [x15]
	fmul	s22, s24, v22.s[3]
	fmul	s23, s24, v23.s[3]
	b	.LBB2_94
.LBB2_93:                               //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s22, w14
	fmov	s23, s22
.LBB2_94:                               //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s22, [x14]
	str	s23, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_96
// %bb.95:                              //   in Loop: Header=BB2_59 Depth=3
	ldr	s22, [x15]
	fmul	s21, s22, v21.s[3]
	fmul	s20, s22, v20.s[3]
	b	.LBB2_97
.LBB2_96:                               //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s21, w10
	fmov	s20, s21
.LBB2_97:                               //   in Loop: Header=BB2_59 Depth=3
	str	s21, [x14, #8192]
	str	s20, [x14, #12288]
.LBB2_98:                               //   in Loop: Header=BB2_59 Depth=3
	orr	x10, x2, #0x4
	cmp	x10, x25
	b.ge	.LBB2_106
// %bb.99:                              //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_101
// %bb.100:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s21, [x15]
	fmul	s20, s21, v19.s[0]
	fmul	s21, s21, v18.s[0]
	b	.LBB2_102
.LBB2_101:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s20, w14
	fmov	s21, s20
.LBB2_102:                              //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s20, [x14]
	str	s21, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_104
// %bb.103:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s21, [x15]
	fmul	s20, s21, v17.s[0]
	fmul	s21, s21, v16.s[0]
	b	.LBB2_105
.LBB2_104:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s20, w10
	fmov	s21, s20
.LBB2_105:                              //   in Loop: Header=BB2_59 Depth=3
	str	s20, [x14, #8192]
	str	s21, [x14, #12288]
.LBB2_106:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #5
	orr	x10, x2, x10
	cmp	x10, x25
	b.ge	.LBB2_114
// %bb.107:                             //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_109
// %bb.108:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s21, [x15]
	fmul	s20, s21, v19.s[1]
	fmul	s21, s21, v18.s[1]
	b	.LBB2_110
.LBB2_109:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s20, w14
	fmov	s21, s20
.LBB2_110:                              //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s20, [x14]
	str	s21, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_112
// %bb.111:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s21, [x15]
	fmul	s20, s21, v17.s[1]
	fmul	s21, s21, v16.s[1]
	b	.LBB2_113
.LBB2_112:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s20, w10
	fmov	s21, s20
.LBB2_113:                              //   in Loop: Header=BB2_59 Depth=3
	str	s20, [x14, #8192]
	str	s21, [x14, #12288]
.LBB2_114:                              //   in Loop: Header=BB2_59 Depth=3
	orr	x10, x2, #0x6
	cmp	x10, x25
	b.ge	.LBB2_122
// %bb.115:                             //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_117
// %bb.116:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s21, [x15]
	fmul	s20, s21, v19.s[2]
	fmul	s21, s21, v18.s[2]
	b	.LBB2_118
.LBB2_117:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s20, w14
	fmov	s21, s20
.LBB2_118:                              //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s20, [x14]
	str	s21, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_120
// %bb.119:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s21, [x15]
	fmul	s20, s21, v17.s[2]
	fmul	s21, s21, v16.s[2]
	b	.LBB2_121
.LBB2_120:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s20, w10
	fmov	s21, s20
.LBB2_121:                              //   in Loop: Header=BB2_59 Depth=3
	str	s20, [x14, #8192]
	str	s21, [x14, #12288]
.LBB2_122:                              //   in Loop: Header=BB2_59 Depth=3
	orr	x10, x2, #0x7
	cmp	x10, x25
	b.ge	.LBB2_130
// %bb.123:                             //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_125
// %bb.124:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s20, [x15]
	fmul	s19, s20, v19.s[3]
	fmul	s18, s20, v18.s[3]
	b	.LBB2_126
.LBB2_125:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s19, w14
	fmov	s18, s19
.LBB2_126:                              //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s19, [x14]
	str	s18, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_128
// %bb.127:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s18, [x15]
	fmul	s17, s18, v17.s[3]
	fmul	s16, s18, v16.s[3]
	b	.LBB2_129
.LBB2_128:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s17, w10
	fmov	s16, s17
.LBB2_129:                              //   in Loop: Header=BB2_59 Depth=3
	str	s17, [x14, #8192]
	str	s16, [x14, #12288]
.LBB2_130:                              //   in Loop: Header=BB2_59 Depth=3
	orr	x10, x2, #0x8
	cmp	x10, x25
	b.ge	.LBB2_138
// %bb.131:                             //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_133
// %bb.132:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s17, [x15]
	fmul	s16, s17, v7.s[0]
	fmul	s17, s17, v6.s[0]
	b	.LBB2_134
.LBB2_133:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s16, w14
	fmov	s17, s16
.LBB2_134:                              //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s16, [x14]
	str	s17, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_136
// %bb.135:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s17, [x15]
	fmul	s16, s17, v5.s[0]
	fmul	s17, s17, v4.s[0]
	b	.LBB2_137
.LBB2_136:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s16, w10
	fmov	s17, s16
.LBB2_137:                              //   in Loop: Header=BB2_59 Depth=3
	str	s16, [x14, #8192]
	str	s17, [x14, #12288]
.LBB2_138:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #9
	orr	x10, x2, x10
	cmp	x10, x25
	b.ge	.LBB2_146
// %bb.139:                             //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_141
// %bb.140:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s17, [x15]
	fmul	s16, s17, v7.s[1]
	fmul	s17, s17, v6.s[1]
	b	.LBB2_142
.LBB2_141:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s16, w14
	fmov	s17, s16
.LBB2_142:                              //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s16, [x14]
	str	s17, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_144
// %bb.143:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s17, [x15]
	fmul	s16, s17, v5.s[1]
	fmul	s17, s17, v4.s[1]
	b	.LBB2_145
.LBB2_144:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s16, w10
	fmov	s17, s16
.LBB2_145:                              //   in Loop: Header=BB2_59 Depth=3
	str	s16, [x14, #8192]
	str	s17, [x14, #12288]
.LBB2_146:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #10
	orr	x10, x2, x10
	cmp	x10, x25
	b.ge	.LBB2_154
// %bb.147:                             //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_149
// %bb.148:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s17, [x15]
	fmul	s16, s17, v7.s[2]
	fmul	s17, s17, v6.s[2]
	b	.LBB2_150
.LBB2_149:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s16, w14
	fmov	s17, s16
.LBB2_150:                              //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s16, [x14]
	str	s17, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_152
// %bb.151:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s17, [x15]
	fmul	s16, s17, v5.s[2]
	fmul	s17, s17, v4.s[2]
	b	.LBB2_153
.LBB2_152:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s16, w10
	fmov	s17, s16
.LBB2_153:                              //   in Loop: Header=BB2_59 Depth=3
	str	s16, [x14, #8192]
	str	s17, [x14, #12288]
.LBB2_154:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #11
	orr	x10, x2, x10
	cmp	x10, x25
	b.ge	.LBB2_162
// %bb.155:                             //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_157
// %bb.156:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s16, [x15]
	fmul	s7, s16, v7.s[3]
	fmul	s6, s16, v6.s[3]
	b	.LBB2_158
.LBB2_157:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s7, w14
	fmov	s6, s7
.LBB2_158:                              //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s7, [x14]
	str	s6, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_160
// %bb.159:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s6, [x15]
	fmul	s5, s6, v5.s[3]
	fmul	s4, s6, v4.s[3]
	b	.LBB2_161
.LBB2_160:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s5, w10
	fmov	s4, s5
.LBB2_161:                              //   in Loop: Header=BB2_59 Depth=3
	str	s5, [x14, #8192]
	str	s4, [x14, #12288]
.LBB2_162:                              //   in Loop: Header=BB2_59 Depth=3
	orr	x10, x2, #0xc
	cmp	x10, x25
	b.ge	.LBB2_170
// %bb.163:                             //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_165
// %bb.164:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s5, [x15]
	fmul	s4, s5, v3.s[0]
	fmul	s5, s5, v2.s[0]
	b	.LBB2_166
.LBB2_165:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s4, w14
	fmov	s5, s4
.LBB2_166:                              //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s4, [x14]
	str	s5, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_168
// %bb.167:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s5, [x15]
	fmul	s4, s5, v1.s[0]
	fmul	s5, s5, v0.s[0]
	b	.LBB2_169
.LBB2_168:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s4, w10
	fmov	s5, s4
.LBB2_169:                              //   in Loop: Header=BB2_59 Depth=3
	str	s4, [x14, #8192]
	str	s5, [x14, #12288]
.LBB2_170:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #13
	orr	x10, x2, x10
	cmp	x10, x25
	b.ge	.LBB2_178
// %bb.171:                             //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_173
// %bb.172:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s5, [x15]
	fmul	s4, s5, v3.s[1]
	fmul	s5, s5, v2.s[1]
	b	.LBB2_174
.LBB2_173:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s4, w14
	fmov	s5, s4
.LBB2_174:                              //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s4, [x14]
	str	s5, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_176
// %bb.175:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s5, [x15]
	fmul	s4, s5, v1.s[1]
	fmul	s5, s5, v0.s[1]
	b	.LBB2_177
.LBB2_176:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s4, w10
	fmov	s5, s4
.LBB2_177:                              //   in Loop: Header=BB2_59 Depth=3
	str	s4, [x14, #8192]
	str	s5, [x14, #12288]
.LBB2_178:                              //   in Loop: Header=BB2_59 Depth=3
	orr	x10, x2, #0xe
	cmp	x10, x25
	b.ge	.LBB2_186
// %bb.179:                             //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_181
// %bb.180:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s5, [x15]
	fmul	s4, s5, v3.s[2]
	fmul	s5, s5, v2.s[2]
	b	.LBB2_182
.LBB2_181:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s4, w14
	fmov	s5, s4
.LBB2_182:                              //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s4, [x14]
	str	s5, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_184
// %bb.183:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s5, [x15]
	fmul	s4, s5, v1.s[2]
	fmul	s5, s5, v0.s[2]
	b	.LBB2_185
.LBB2_184:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s4, w10
	fmov	s5, s4
.LBB2_185:                              //   in Loop: Header=BB2_59 Depth=3
	str	s4, [x14, #8192]
	str	s5, [x14, #12288]
.LBB2_186:                              //   in Loop: Header=BB2_59 Depth=3
	orr	x10, x2, #0xf
	cmp	x10, x25
	b.ge	.LBB2_58
// %bb.187:                             //   in Loop: Header=BB2_59 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_189
// %bb.188:                             //   in Loop: Header=BB2_59 Depth=3
	ldr	s4, [x15]
	fmul	s3, s4, v3.s[3]
	fmul	s2, s4, v2.s[3]
	b	.LBB2_190
.LBB2_189:                              //   in Loop: Header=BB2_59 Depth=3
	mov	w14, #-8388608
	fmov	s3, w14
	fmov	s2, s3
.LBB2_190:                              //   in Loop: Header=BB2_59 Depth=3
	add	x14, x4, x10, lsl #2
	str	s3, [x14]
	str	s2, [x14, #4096]
	cmp	x10, x11
	b.lt	.LBB2_56
// %bb.191:                             //   in Loop: Header=BB2_59 Depth=3
	mov	w10, #-8388608
	fmov	s1, w10
	fmov	s0, s1
	b	.LBB2_57
.LBB2_192:                              //   in Loop: Header=BB2_9 Depth=2
	ldp	x3, x30, [sp, #456]             // 16-byte Folded Reload
	ldr	x5, [sp, #472]                  // 8-byte Folded Reload
	ldp	x7, x2, [sp, #440]              // 16-byte Folded Reload
	ldp	x6, x1, [sp, #360]              // 16-byte Folded Reload
	mov	w15, #-8388608
	ldr	x14, [sp, #512]                 // 8-byte Folded Reload
	cmp	w14, w26
	b.lt	.LBB2_206
	b	.LBB2_267
.LBB2_193:                              //   in Loop: Header=BB2_9 Depth=2
	ldrsw	x16, [x20, #76]
	cmp	w26, #1
	b.lt	.LBB2_209
// %bb.194:                             //   in Loop: Header=BB2_9 Depth=2
	cmp	w26, #8
	b.lo	.LBB2_197
// %bb.195:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #424]                  // 8-byte Folded Reload
	mul	x8, x8, x16
	add	x9, x15, x8, lsl #2
	add	x10, x15, x26, lsl #2
	add	x8, x10, x8, lsl #2
	cmp	x4, x8
	cset	w8, lo
	ldr	x10, [sp, #112]                 // 8-byte Folded Reload
	cmp	x9, x10
	b.hs	.LBB2_337
// %bb.196:                             //   in Loop: Header=BB2_9 Depth=2
	tbz	w8, #0, .LBB2_337
.LBB2_197:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x8, xzr
	ldr	x13, [sp, #520]                 // 8-byte Folded Reload
	ldr	x14, [sp, #504]                 // 8-byte Folded Reload
.LBB2_198:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x10, x8
	ldr	x9, [sp, #240]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_201
// %bb.199:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #432]                  // 8-byte Folded Reload
	madd	x9, x9, x14, x13
	mul	x9, x9, x16
	add	x9, x15, x9, lsl #2
	ldr	x11, [sp, #240]                 // 8-byte Folded Reload
	mov	x10, x8
.LBB2_200:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x12, x10, #2
	ldr	s0, [x4, x12]
	str	s0, [x9, x12]
	add	x10, x10, #1
	subs	x11, x11, #1
	b.ne	.LBB2_200
.LBB2_201:                              //   in Loop: Header=BB2_9 Depth=2
	mvn	x8, x8
	add	x8, x8, x26
	cmp	x8, #7
	mov	w9, w26
	b.lo	.LBB2_210
// %bb.202:                             //   in Loop: Header=BB2_9 Depth=2
	sub	x8, x26, x10
	ldr	x9, [sp, #432]                  // 8-byte Folded Reload
	madd	x9, x9, x14, x13
	madd	x9, x9, x16, x10
	add	x9, x15, x9, lsl #2
	add	x9, x9, #16
	ldr	x11, [sp, #232]                 // 8-byte Folded Reload
	add	x10, x11, x10, lsl #2
.LBB2_203:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldur	s0, [x10, #-16]
	stur	s0, [x9, #-16]
	ldur	s0, [x10, #-12]
	stur	s0, [x9, #-12]
	ldur	s0, [x10, #-8]
	stur	s0, [x9, #-8]
	ldur	s0, [x10, #-4]
	stur	s0, [x9, #-4]
	ldr	s0, [x10]
	str	s0, [x9]
	ldr	s0, [x10, #4]
	str	s0, [x9, #4]
	ldr	s0, [x10, #8]
	str	s0, [x9, #8]
	ldr	s0, [x10, #12]
	subs	x8, x8, #8
	str	s0, [x9, #12]
	add	x9, x9, #32
	add	x10, x10, #32
	b.ne	.LBB2_203
// %bb.204:                             //   in Loop: Header=BB2_9 Depth=2
	mov	w9, w26
	b	.LBB2_210
.LBB2_205:                              //   in Loop: Header=BB2_9 Depth=2
	sxtw	x0, w14
	sxtw	x11, w9
	ldp	x6, x1, [sp, #360]              // 16-byte Folded Reload
	mov	w15, #-8388608
	cmp	w14, w26
	b.ge	.LBB2_267
.LBB2_206:                              //   in Loop: Header=BB2_9 Depth=2
	sub	x8, x25, x0
	cmp	x8, #8
	mov	x9, x0
	b.lo	.LBB2_265
// %bb.207:                             //   in Loop: Header=BB2_9 Depth=2
	and	x9, x8, #0xfffffffffffffff8
	sub	x12, x9, #8
	lsr	x10, x12, #3
	add	x10, x10, #1
	cmp	x12, #24
	b.hs	.LBB2_258
// %bb.208:                             //   in Loop: Header=BB2_9 Depth=2
	mov	x12, xzr
	b	.LBB2_260
.LBB2_209:                              //   in Loop: Header=BB2_9 Depth=2
	mov	w9, wzr
	ldr	x13, [sp, #520]                 // 8-byte Folded Reload
	ldr	x14, [sp, #504]                 // 8-byte Folded Reload
.LBB2_210:                              //   in Loop: Header=BB2_9 Depth=2
	sub	w17, w16, #1
	ldr	x8, [sp, #296]                  // 8-byte Folded Reload
	mul	x8, x14, x8
	str	x8, [sp, #480]                  // 8-byte Folded Spill
	cmp	w9, w16
	str	x15, [sp, #544]                 // 8-byte Folded Spill
	str	x16, [sp, #528]                 // 8-byte Folded Spill
	str	w17, [sp, #512]                 // 4-byte Folded Spill
	b.ge	.LBB2_212
// %bb.211:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #552]                  // 8-byte Folded Reload
	ldr	x10, [sp, #480]                 // 8-byte Folded Reload
	add	x8, x10, x8
	mul	x8, x8, x16
	add	x8, x8, w9, uxtw
	add	x0, x15, x8, lsl #2
	sub	w8, w17, w9
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	bl	memset
	ldr	w17, [sp, #512]                 // 4-byte Folded Reload
	ldr	x16, [sp, #528]                 // 8-byte Folded Reload
	ldr	x15, [sp, #544]                 // 8-byte Folded Reload
	ldr	x14, [sp, #504]                 // 8-byte Folded Reload
	ldr	x13, [sp, #520]                 // 8-byte Folded Reload
	movi	v10.4s, #67, lsl #24
	movi	v9.4s, #191, lsl #24
	movi	v8.4s, #63, lsl #24
	mvni	v31.4s, #127, msl #16
	ldp	x7, x2, [sp, #440]              // 16-byte Folded Reload
	ldp	x30, x5, [sp, #464]             // 16-byte Folded Reload
	ldr	x3, [sp, #456]                  // 8-byte Folded Reload
	add	x4, sp, #568
	ldr	q30, [sp, #304]                 // 16-byte Folded Reload
.LBB2_212:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #280]                  // 8-byte Folded Reload
	mul	x8, x8, x14
	cmp	w26, #1
	str	x8, [sp, #416]                  // 8-byte Folded Spill
	b.lt	.LBB2_224
// %bb.213:                             //   in Loop: Header=BB2_9 Depth=2
	cmp	w26, #8
	b.lo	.LBB2_216
// %bb.214:                             //   in Loop: Header=BB2_9 Depth=2
	add	x8, x8, x13
	mul	x8, x8, x16
	add	x9, x15, x8, lsl #2
	ldr	x10, [sp, #120]                 // 8-byte Folded Reload
	cmp	x9, x10
	b.hs	.LBB2_344
// %bb.215:                             //   in Loop: Header=BB2_9 Depth=2
	add	x9, x15, x26, lsl #2
	add	x8, x9, x8, lsl #2
	cmp	x30, x8
	b.hs	.LBB2_344
.LBB2_216:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x8, xzr
.LBB2_217:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x9, x8
	cbz	x27, .LBB2_220
// %bb.218:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #336]                  // 8-byte Folded Reload
	madd	x9, x9, x14, x13
	mul	x9, x9, x16
	add	x10, x15, x9, lsl #2
	mov	x11, x27
	mov	x9, x8
.LBB2_219:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x12, x9, #2
	ldr	s0, [x30, x12]
	str	s0, [x10, x12]
	add	x9, x9, #1
	subs	x11, x11, #1
	b.ne	.LBB2_219
.LBB2_220:                              //   in Loop: Header=BB2_9 Depth=2
	mvn	x8, x8
	add	x8, x8, x26
	cmp	x8, #3
	mov	w10, w26
	b.lo	.LBB2_225
// %bb.221:                             //   in Loop: Header=BB2_9 Depth=2
	sub	x8, x26, x9
	ldr	x10, [sp, #336]                 // 8-byte Folded Reload
	madd	x10, x10, x14, x13
	madd	x10, x10, x16, x9
	add	x10, x15, x10, lsl #2
	add	x10, x10, #8
	ldr	x11, [sp, #104]                 // 8-byte Folded Reload
	add	x9, x11, x9, lsl #2
.LBB2_222:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldur	s0, [x9, #-12]
	stur	s0, [x10, #-8]
	ldur	s0, [x9, #-8]
	stur	s0, [x10, #-4]
	ldur	s0, [x9, #-4]
	str	s0, [x10]
	ldr	s0, [x9], #16
	subs	x8, x8, #4
	str	s0, [x10, #4]
	add	x10, x10, #16
	b.ne	.LBB2_222
// %bb.223:                             //   in Loop: Header=BB2_9 Depth=2
	mov	w10, w26
	b	.LBB2_225
.LBB2_224:                              //   in Loop: Header=BB2_9 Depth=2
	mov	w10, wzr
.LBB2_225:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #288]                  // 8-byte Folded Reload
	mul	x8, x14, x8
	str	x8, [sp, #424]                  // 8-byte Folded Spill
	cmp	w10, w16
	b.ge	.LBB2_227
// %bb.226:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #552]                  // 8-byte Folded Reload
	ldr	x9, [sp, #424]                  // 8-byte Folded Reload
	add	x8, x9, x8
	mul	x8, x8, x16
	add	x8, x8, w10, uxtw
	add	x0, x15, x8, lsl #2
	sub	w8, w17, w10
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	bl	memset
	ldr	w17, [sp, #512]                 // 4-byte Folded Reload
	ldr	x16, [sp, #528]                 // 8-byte Folded Reload
	ldr	x15, [sp, #544]                 // 8-byte Folded Reload
	ldr	x14, [sp, #504]                 // 8-byte Folded Reload
	ldr	x13, [sp, #520]                 // 8-byte Folded Reload
	movi	v10.4s, #67, lsl #24
	movi	v9.4s, #191, lsl #24
	movi	v8.4s, #63, lsl #24
	mvni	v31.4s, #127, msl #16
	ldp	x7, x2, [sp, #440]              // 16-byte Folded Reload
	ldp	x30, x5, [sp, #464]             // 16-byte Folded Reload
	ldr	x3, [sp, #456]                  // 8-byte Folded Reload
	add	x4, sp, #568
	ldr	q30, [sp, #304]                 // 16-byte Folded Reload
.LBB2_227:                              //   in Loop: Header=BB2_9 Depth=2
	orr	x9, x13, #0x1
	cmp	w26, #1
	str	x9, [sp, #328]                  // 8-byte Folded Spill
	b.lt	.LBB2_239
// %bb.228:                             //   in Loop: Header=BB2_9 Depth=2
	cmp	w26, #8
	b.lo	.LBB2_231
// %bb.229:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #400]                  // 8-byte Folded Reload
	add	x8, x8, x9
	mul	x8, x8, x16
	add	x9, x15, x8, lsl #2
	ldr	x10, [sp, #128]                 // 8-byte Folded Reload
	cmp	x9, x10
	b.hs	.LBB2_346
// %bb.230:                             //   in Loop: Header=BB2_9 Depth=2
	add	x9, x15, x26, lsl #2
	add	x8, x9, x8, lsl #2
	cmp	x3, x8
	b.hs	.LBB2_346
.LBB2_231:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x8, xzr
.LBB2_232:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x9, x8
	cbz	x27, .LBB2_235
// %bb.233:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #432]                  // 8-byte Folded Reload
	ldr	x10, [sp, #496]                 // 8-byte Folded Reload
	madd	x9, x9, x14, x10
	mul	x9, x9, x16
	add	x10, x15, x9, lsl #2
	mov	x11, x27
	mov	x9, x8
.LBB2_234:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x12, x9, #2
	ldr	s0, [x3, x12]
	str	s0, [x10, x12]
	add	x9, x9, #1
	subs	x11, x11, #1
	b.ne	.LBB2_234
.LBB2_235:                              //   in Loop: Header=BB2_9 Depth=2
	mvn	x8, x8
	add	x8, x8, x26
	cmp	x8, #3
	mov	w10, w26
	b.lo	.LBB2_240
// %bb.236:                             //   in Loop: Header=BB2_9 Depth=2
	sub	x8, x26, x9
	ldr	x10, [sp, #432]                 // 8-byte Folded Reload
	ldr	x11, [sp, #496]                 // 8-byte Folded Reload
	madd	x10, x10, x14, x11
	madd	x10, x10, x16, x9
	add	x10, x15, x10, lsl #2
	add	x10, x10, #8
	ldr	x11, [sp, #96]                  // 8-byte Folded Reload
	add	x9, x11, x9, lsl #2
.LBB2_237:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldur	s0, [x9, #-12]
	stur	s0, [x10, #-8]
	ldur	s0, [x9, #-8]
	stur	s0, [x10, #-4]
	ldur	s0, [x9, #-4]
	str	s0, [x10]
	ldr	s0, [x9], #16
	subs	x8, x8, #4
	str	s0, [x10, #4]
	add	x10, x10, #16
	b.ne	.LBB2_237
// %bb.238:                             //   in Loop: Header=BB2_9 Depth=2
	mov	w10, w26
	b	.LBB2_240
.LBB2_239:                              //   in Loop: Header=BB2_9 Depth=2
	mov	w10, wzr
.LBB2_240:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #552]                  // 8-byte Folded Reload
	orr	x8, x8, #0x1
	str	x8, [sp, #552]                  // 8-byte Folded Spill
	cmp	w10, w16
	b.ge	.LBB2_242
// %bb.241:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #480]                  // 8-byte Folded Reload
	ldr	x9, [sp, #552]                  // 8-byte Folded Reload
	add	x8, x8, x9
	mul	x8, x8, x16
	add	x8, x8, w10, uxtw
	add	x0, x15, x8, lsl #2
	sub	w8, w17, w10
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	bl	memset
	ldr	w17, [sp, #512]                 // 4-byte Folded Reload
	ldr	x16, [sp, #528]                 // 8-byte Folded Reload
	ldr	x15, [sp, #544]                 // 8-byte Folded Reload
	ldr	x14, [sp, #504]                 // 8-byte Folded Reload
	ldr	x13, [sp, #520]                 // 8-byte Folded Reload
	movi	v10.4s, #67, lsl #24
	movi	v9.4s, #191, lsl #24
	movi	v8.4s, #63, lsl #24
	mvni	v31.4s, #127, msl #16
	ldp	x7, x2, [sp, #440]              // 16-byte Folded Reload
	ldp	x30, x5, [sp, #464]             // 16-byte Folded Reload
	ldr	x3, [sp, #456]                  // 8-byte Folded Reload
	add	x4, sp, #568
	ldr	q30, [sp, #304]                 // 16-byte Folded Reload
.LBB2_242:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	w26, #1
	b.lt	.LBB2_254
// %bb.243:                             //   in Loop: Header=BB2_9 Depth=2
	cmp	w26, #8
	b.lo	.LBB2_246
// %bb.244:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #416]                  // 8-byte Folded Reload
	ldr	x9, [sp, #328]                  // 8-byte Folded Reload
	add	x8, x8, x9
	mul	x8, x8, x16
	add	x9, x15, x8, lsl #2
	ldr	x10, [sp, #136]                 // 8-byte Folded Reload
	cmp	x9, x10
	b.hs	.LBB2_348
// %bb.245:                             //   in Loop: Header=BB2_9 Depth=2
	add	x9, x15, x26, lsl #2
	add	x8, x9, x8, lsl #2
	cmp	x5, x8
	b.hs	.LBB2_348
.LBB2_246:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x8, xzr
.LBB2_247:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x9, x8
	cbz	x27, .LBB2_250
// %bb.248:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #336]                  // 8-byte Folded Reload
	ldr	x10, [sp, #496]                 // 8-byte Folded Reload
	madd	x9, x9, x14, x10
	mul	x9, x9, x16
	add	x10, x15, x9, lsl #2
	mov	x11, x27
	mov	x9, x8
.LBB2_249:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x12, x9, #2
	ldr	s0, [x5, x12]
	str	s0, [x10, x12]
	add	x9, x9, #1
	subs	x11, x11, #1
	b.ne	.LBB2_249
.LBB2_250:                              //   in Loop: Header=BB2_9 Depth=2
	mvn	x8, x8
	add	x8, x8, x26
	cmp	x8, #3
	mov	w10, w26
	b.lo	.LBB2_255
// %bb.251:                             //   in Loop: Header=BB2_9 Depth=2
	sub	x8, x26, x9
	ldr	x10, [sp, #336]                 // 8-byte Folded Reload
	ldr	x11, [sp, #496]                 // 8-byte Folded Reload
	madd	x10, x10, x14, x11
	madd	x10, x10, x16, x9
	add	x10, x15, x10, lsl #2
	add	x10, x10, #8
	ldr	x11, [sp, #88]                  // 8-byte Folded Reload
	add	x9, x11, x9, lsl #2
.LBB2_252:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldur	s0, [x9, #-12]
	stur	s0, [x10, #-8]
	ldur	s0, [x9, #-8]
	stur	s0, [x10, #-4]
	ldur	s0, [x9, #-4]
	str	s0, [x10]
	ldr	s0, [x9], #16
	subs	x8, x8, #4
	str	s0, [x10, #4]
	add	x10, x10, #16
	b.ne	.LBB2_252
// %bb.253:                             //   in Loop: Header=BB2_9 Depth=2
	mov	w10, w26
	b	.LBB2_255
.LBB2_254:                              //   in Loop: Header=BB2_9 Depth=2
	mov	w10, wzr
.LBB2_255:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	w10, w16
	b.ge	.LBB2_257
// %bb.256:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #424]                  // 8-byte Folded Reload
	ldr	x9, [sp, #552]                  // 8-byte Folded Reload
	add	x8, x8, x9
	mul	x8, x8, x16
	add	x8, x8, w10, uxtw
	add	x0, x15, x8, lsl #2
	sub	w8, w17, w10
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	bl	memset
	ldr	x13, [sp, #520]                 // 8-byte Folded Reload
	movi	v10.4s, #67, lsl #24
	movi	v9.4s, #191, lsl #24
	movi	v8.4s, #63, lsl #24
	mvni	v31.4s, #127, msl #16
	ldp	x7, x2, [sp, #440]              // 16-byte Folded Reload
	ldp	x30, x5, [sp, #464]             // 16-byte Folded Reload
	ldr	x3, [sp, #456]                  // 8-byte Folded Reload
	add	x4, sp, #568
	ldr	q30, [sp, #304]                 // 16-byte Folded Reload
.LBB2_257:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	x14, [sp, #408]                 // 8-byte Folded Reload
	b	.LBB2_8
.LBB2_258:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x12, xzr
	and	x13, x10, #0x3ffffffffffffffc
	ldr	x14, [sp, #168]                 // 8-byte Folded Reload
	add	x14, x14, x0, lsl #2
.LBB2_259:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x14]
	stp	q31, q31, [x14, #32]
	stp	q31, q31, [x14, #-64]
	add	x12, x12, #32
	subs	x13, x13, #4
	stp	q31, q31, [x14, #-32]
	add	x14, x14, #128
	b.ne	.LBB2_259
.LBB2_260:                              //   in Loop: Header=BB2_9 Depth=2
	and	x10, x10, #0x3
	cbz	x10, .LBB2_263
// %bb.261:                             //   in Loop: Header=BB2_9 Depth=2
	add	x12, x0, x12
	ldr	x13, [sp, #232]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_262:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x12, #-16]
	add	x12, x12, #32
	subs	x10, x10, #1
	b.ne	.LBB2_262
.LBB2_263:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x8, x9
	ldr	x14, [sp, #512]                 // 8-byte Folded Reload
	b.eq	.LBB2_267
// %bb.264:                             //   in Loop: Header=BB2_9 Depth=2
	add	x9, x0, x9
.LBB2_265:                              //   in Loop: Header=BB2_9 Depth=2
	sub	x8, x25, x9
	add	x9, x4, x9, lsl #2
.LBB2_266:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	subs	x8, x8, #1
	str	w15, [x9], #4
	b.ne	.LBB2_266
.LBB2_267:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #480]                  // 8-byte Folded Reload
	cmp	w8, w26
	b.ge	.LBB2_280
// %bb.268:                             //   in Loop: Header=BB2_9 Depth=2
	sub	x8, x25, x11
	cmp	x8, #8
	mov	x9, x11
	b.lo	.LBB2_278
// %bb.269:                             //   in Loop: Header=BB2_9 Depth=2
	and	x9, x8, #0xfffffffffffffff8
	sub	x12, x9, #8
	lsr	x10, x12, #3
	add	x10, x10, #1
	cmp	x12, #24
	b.hs	.LBB2_271
// %bb.270:                             //   in Loop: Header=BB2_9 Depth=2
	mov	x12, xzr
	b	.LBB2_273
.LBB2_271:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x12, xzr
	and	x13, x10, #0x3ffffffffffffffc
	ldr	x14, [sp, #192]                 // 8-byte Folded Reload
	add	x14, x14, x11, lsl #2
.LBB2_272:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x14, #-112]
	stp	q31, q31, [x14, #-80]
	stp	q31, q31, [x14, #-48]
	stp	q31, q31, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_272
.LBB2_273:                              //   in Loop: Header=BB2_9 Depth=2
	and	x10, x10, #0x3
	cbz	x10, .LBB2_276
// %bb.274:                             //   in Loop: Header=BB2_9 Depth=2
	add	x12, x11, x12
	ldr	x13, [sp, #224]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_275:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x12, #-16]
	add	x12, x12, #32
	subs	x10, x10, #1
	b.ne	.LBB2_275
.LBB2_276:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x8, x9
	ldr	x14, [sp, #512]                 // 8-byte Folded Reload
	b.eq	.LBB2_280
// %bb.277:                             //   in Loop: Header=BB2_9 Depth=2
	add	x9, x11, x9
.LBB2_278:                              //   in Loop: Header=BB2_9 Depth=2
	sub	x8, x25, x9
	add	x9, x3, x9, lsl #2
.LBB2_279:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	subs	x8, x8, #1
	str	w15, [x9], #4
	b.ne	.LBB2_279
.LBB2_280:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	w14, w26
	b.ge	.LBB2_293
// %bb.281:                             //   in Loop: Header=BB2_9 Depth=2
	sub	x8, x25, x0
	cmp	x8, #8
	b.lo	.LBB2_291
// %bb.282:                             //   in Loop: Header=BB2_9 Depth=2
	and	x9, x8, #0xfffffffffffffff8
	sub	x12, x9, #8
	lsr	x10, x12, #3
	add	x10, x10, #1
	cmp	x12, #24
	b.hs	.LBB2_284
// %bb.283:                             //   in Loop: Header=BB2_9 Depth=2
	mov	x12, xzr
	b	.LBB2_286
.LBB2_284:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x12, xzr
	and	x13, x10, #0x3ffffffffffffffc
	ldr	x14, [sp, #184]                 // 8-byte Folded Reload
	add	x14, x14, x0, lsl #2
.LBB2_285:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x14, #-112]
	stp	q31, q31, [x14, #-80]
	stp	q31, q31, [x14, #-48]
	stp	q31, q31, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_285
.LBB2_286:                              //   in Loop: Header=BB2_9 Depth=2
	and	x10, x10, #0x3
	cbz	x10, .LBB2_289
// %bb.287:                             //   in Loop: Header=BB2_9 Depth=2
	add	x12, x0, x12
	ldr	x13, [sp, #216]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_288:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x12, #-16]
	add	x12, x12, #32
	subs	x10, x10, #1
	b.ne	.LBB2_288
.LBB2_289:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x8, x9
	b.eq	.LBB2_293
// %bb.290:                             //   in Loop: Header=BB2_9 Depth=2
	add	x0, x0, x9
.LBB2_291:                              //   in Loop: Header=BB2_9 Depth=2
	sub	x8, x25, x0
	add	x9, x30, x0, lsl #2
.LBB2_292:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	subs	x8, x8, #1
	str	w15, [x9], #4
	b.ne	.LBB2_292
.LBB2_293:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	x8, [sp, #480]                  // 8-byte Folded Reload
	cmp	w8, w26
	ldr	x0, [sp, #376]                  // 8-byte Folded Reload
	b.ge	.LBB2_306
// %bb.294:                             //   in Loop: Header=BB2_9 Depth=2
	sub	x8, x25, x11
	cmp	x8, #8
	b.lo	.LBB2_304
// %bb.295:                             //   in Loop: Header=BB2_9 Depth=2
	and	x9, x8, #0xfffffffffffffff8
	sub	x12, x9, #8
	lsr	x10, x12, #3
	add	x10, x10, #1
	cmp	x12, #24
	b.hs	.LBB2_297
// %bb.296:                             //   in Loop: Header=BB2_9 Depth=2
	mov	x12, xzr
	b	.LBB2_299
.LBB2_297:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x12, xzr
	and	x13, x10, #0x3ffffffffffffffc
	ldr	x14, [sp, #176]                 // 8-byte Folded Reload
	add	x14, x14, x11, lsl #2
.LBB2_298:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x14, #-112]
	stp	q31, q31, [x14, #-80]
	stp	q31, q31, [x14, #-48]
	stp	q31, q31, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_298
.LBB2_299:                              //   in Loop: Header=BB2_9 Depth=2
	and	x10, x10, #0x3
	cbz	x10, .LBB2_302
// %bb.300:                             //   in Loop: Header=BB2_9 Depth=2
	add	x12, x11, x12
	ldr	x13, [sp, #208]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_301:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x12, #-16]
	add	x12, x12, #32
	subs	x10, x10, #1
	b.ne	.LBB2_301
.LBB2_302:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x8, x9
	b.eq	.LBB2_306
// %bb.303:                             //   in Loop: Header=BB2_9 Depth=2
	add	x11, x11, x9
.LBB2_304:                              //   in Loop: Header=BB2_9 Depth=2
	sub	x8, x25, x11
	add	x9, x5, x11, lsl #2
.LBB2_305:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	subs	x8, x8, #1
	str	w15, [x9], #4
	b.ne	.LBB2_305
.LBB2_306:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x10, xzr
	ldr	x8, [sp, #488]                  // 8-byte Folded Reload
	lsl	x8, x8, #1
	str	x8, [sp, #552]                  // 8-byte Folded Spill
	mov	w8, #1
	b	.LBB2_308
.LBB2_307:                              //   in Loop: Header=BB2_308 Depth=3
	mov	w8, wzr
	mov	w10, #1
	tbz	w11, #0, .LBB2_6
.LBB2_308:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_310 Depth 4
                                        //           Child Loop BB2_315 Depth 5
                                        //           Child Loop BB2_318 Depth 5
                                        //           Child Loop BB2_322 Depth 5
                                        //           Child Loop BB2_325 Depth 5
                                        //           Child Loop BB2_331 Depth 5
                                        //           Child Loop BB2_336 Depth 5
	mov	x16, xzr
	mov	w11, w8
	lsl	x8, x10, #13
	add	x12, x6, x8
	add	x13, x4, x8
	add	x14, x0, x8
	mov	w8, #1
	b	.LBB2_310
.LBB2_309:                              //   in Loop: Header=BB2_310 Depth=4
	mov	w8, wzr
	mov	w16, #1
	tbz	w15, #0, .LBB2_307
.LBB2_310:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        //       Parent Loop BB2_308 Depth=3
                                        // =>      This Loop Header: Depth=4
                                        //           Child Loop BB2_315 Depth 5
                                        //           Child Loop BB2_318 Depth 5
                                        //           Child Loop BB2_322 Depth 5
                                        //           Child Loop BB2_325 Depth 5
                                        //           Child Loop BB2_331 Depth 5
                                        //           Child Loop BB2_336 Depth 5
	mov	w15, w8
	cmp	w26, #1
	b.lt	.LBB2_313
// %bb.311:                             //   in Loop: Header=BB2_310 Depth=4
	cmp	x19, #3
	b.hs	.LBB2_314
// %bb.312:                             //   in Loop: Header=BB2_310 Depth=4
	mov	x8, xzr
	mov	w9, #-8388608
	fmov	s1, w9
	cbnz	x27, .LBB2_317
	b	.LBB2_319
.LBB2_313:                              //   in Loop: Header=BB2_310 Depth=4
	mov	w8, #-8388608
	fmov	s1, w8
	b	.LBB2_319
.LBB2_314:                              //   in Loop: Header=BB2_310 Depth=4
	mov	x8, xzr
	add	x9, x12, x16, lsl #12
	mov	w17, #-8388608
	fmov	s1, w17
.LBB2_315:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        //       Parent Loop BB2_308 Depth=3
                                        //         Parent Loop BB2_310 Depth=4
                                        // =>        This Inner Loop Header: Depth=5
	ldp	s0, s2, [x9, #-8]
	fcmp	s1, s0
	fcsel	s0, s0, s1, mi
	fcmp	s0, s2
	fcsel	s0, s2, s0, mi
	ldp	s1, s2, [x9], #16
	fcmp	s0, s1
	fcsel	s0, s1, s0, mi
	fcmp	s0, s2
	fcsel	s1, s2, s0, mi
	sub	x8, x8, #4
	cmp	x23, x8
	b.ne	.LBB2_315
// %bb.316:                             //   in Loop: Header=BB2_310 Depth=4
	neg	x8, x8
	cbz	x27, .LBB2_319
.LBB2_317:                              //   in Loop: Header=BB2_310 Depth=4
	add	x8, x8, x16, lsl #10
	add	x8, x13, x8, lsl #2
	mov	x9, x27
.LBB2_318:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        //       Parent Loop BB2_308 Depth=3
                                        //         Parent Loop BB2_310 Depth=4
                                        // =>        This Inner Loop Header: Depth=5
	ldr	s0, [x8], #4
	fcmp	s1, s0
	fcsel	s1, s0, s1, mi
	subs	x9, x9, #1
	b.ne	.LBB2_318
.LBB2_319:                              //   in Loop: Header=BB2_310 Depth=4
	mov	w8, #2139095040
	dup	v2.4s, w8
	mov	w8, #3472
	movk	w8, #14625, lsl #16
	dup	v3.4s, w8
	mov	w8, #35379
	movk	w8, #15023, lsl #16
	dup	v4.4s, w8
	mov	w8, #38510
	movk	w8, #15389, lsl #16
	dup	v5.4s, w8
	mov	w8, #22428
	movk	w8, #15715, lsl #16
	dup	v6.4s, w8
	mov	w8, #65004
	movk	w8, #15989, lsl #16
	dup	v7.4s, w8
	mov	w8, #29208
	movk	w8, #16177, lsl #16
	dup	v16.4s, w8
	mov	w8, #-1021968384
	dup	v17.4s, w8
	cmp	w26, #4
	mov	w8, #2143289344
	dup	v18.4s, w8
	b.ge	.LBB2_321
// %bb.320:                             //   in Loop: Header=BB2_310 Depth=4
	mov	w8, wzr
	movi	d0, #0000000000000000
	b	.LBB2_323
.LBB2_321:                              //   in Loop: Header=BB2_310 Depth=4
	mov	x8, xzr
	dup	v19.4s, v1.s[0]
	add	x9, x13, x16, lsl #12
	movi	d0, #0000000000000000
.LBB2_322:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        //       Parent Loop BB2_308 Depth=3
                                        //         Parent Loop BB2_310 Depth=4
                                        // =>        This Inner Loop Header: Depth=5
	ldr	q20, [x9]
	fsub	v20.4s, v20.4s, v19.4s
	dup	v21.4s, w22
	fmul	v20.4s, v20.4s, v21.4s
	fcmge	v21.4s, v20.4s, #0.0
	fcmlt	v22.4s, v20.4s, #0.0
	fcmeq	v23.4s, v20.4s, v2.4s
	fcmeq	v24.4s, v20.4s, v31.4s
	orr	v21.16b, v22.16b, v21.16b
	orr	v22.16b, v23.16b, v24.16b
	orn	v22.16b, v22.16b, v21.16b
	bic	v22.16b, v20.16b, v22.16b
	fcmlt	v23.4s, v22.4s, #0.0
	bsl	v23.16b, v9.16b, v8.16b
	fadd	v23.4s, v22.4s, v23.4s
	fcvtzs	v23.4s, v23.4s
	sshr	v24.4s, v23.4s, #1
	scvtf	v25.4s, v23.4s
	fsub	v22.4s, v22.4s, v25.4s
	mov	v25.16b, v4.16b
	fmla	v25.4s, v3.4s, v22.4s
	mov	v26.16b, v5.16b
	fmla	v26.4s, v22.4s, v25.4s
	mov	v25.16b, v6.16b
	fmla	v25.4s, v22.4s, v26.4s
	mov	v26.16b, v7.16b
	fmla	v26.4s, v22.4s, v25.4s
	mov	v25.16b, v16.16b
	fmla	v25.4s, v22.4s, v26.4s
	mov	v26.16b, v30.16b
	fmla	v26.4s, v22.4s, v25.4s
	shl	v22.4s, v24.4s, #23
	add	v22.4s, v22.4s, v30.4s
	fmul	v22.4s, v26.4s, v22.4s
	sub	v23.4s, v23.4s, v24.4s
	shl	v23.4s, v23.4s, #23
	add	v23.4s, v23.4s, v30.4s
	fmul	v22.4s, v22.4s, v23.4s
	fcmge	v23.4s, v20.4s, v10.4s
	bit	v22.16b, v2.16b, v23.16b
	fcmgt	v20.4s, v17.4s, v20.4s
	orn	v20.16b, v20.16b, v21.16b
	bic	v20.16b, v22.16b, v20.16b
	bic	v21.16b, v18.16b, v21.16b
	orr	v20.16b, v20.16b, v21.16b
	str	q20, [x9], #16
	add	x17, x8, #8
	add	x8, x8, #4
	mov	s21, v20.s[1]
	fadd	s0, s0, s20
	mov	s22, v20.s[2]
	fadd	s0, s21, s0
	mov	s20, v20.s[3]
	fadd	s0, s22, s0
	fadd	s0, s20, s0
	cmp	x17, x25
	b.le	.LBB2_322
.LBB2_323:                              //   in Loop: Header=BB2_310 Depth=4
	cmp	w8, w26
	b.ge	.LBB2_326
// %bb.324:                             //   in Loop: Header=BB2_310 Depth=4
	mov	w9, w8
	sub	x8, x26, x9
	add	x9, x9, x16, lsl #10
	add	x9, x13, x9, lsl #2
.LBB2_325:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        //       Parent Loop BB2_308 Depth=3
                                        //         Parent Loop BB2_310 Depth=4
                                        // =>        This Inner Loop Header: Depth=5
	ldr	s19, [x9]
	fsub	s19, s19, s1
	fmov	s20, w22
	fmul	s19, s19, s20
	dup	v19.4s, v19.s[0]
	fcmge	v20.4s, v19.4s, #0.0
	fcmlt	v21.4s, v19.4s, #0.0
	fcmeq	v22.4s, v19.4s, v2.4s
	fcmeq	v23.4s, v19.4s, v31.4s
	orr	v20.16b, v21.16b, v20.16b
	orr	v21.16b, v22.16b, v23.16b
	orn	v21.16b, v21.16b, v20.16b
	bic	v21.16b, v19.16b, v21.16b
	fcmlt	v22.4s, v21.4s, #0.0
	bsl	v22.16b, v9.16b, v8.16b
	fadd	v22.4s, v21.4s, v22.4s
	fcvtzs	v22.4s, v22.4s
	sshr	v23.4s, v22.4s, #1
	scvtf	v24.4s, v22.4s
	fsub	v21.4s, v21.4s, v24.4s
	mov	v24.16b, v4.16b
	fmla	v24.4s, v3.4s, v21.4s
	mov	v25.16b, v5.16b
	fmla	v25.4s, v21.4s, v24.4s
	mov	v24.16b, v6.16b
	fmla	v24.4s, v21.4s, v25.4s
	mov	v25.16b, v7.16b
	fmla	v25.4s, v21.4s, v24.4s
	mov	v24.16b, v16.16b
	fmla	v24.4s, v21.4s, v25.4s
	mov	v25.16b, v30.16b
	fmla	v25.4s, v21.4s, v24.4s
	shl	v21.4s, v23.4s, #23
	add	v21.4s, v21.4s, v30.4s
	fmul	v21.4s, v25.4s, v21.4s
	sub	v22.4s, v22.4s, v23.4s
	shl	v22.4s, v22.4s, #23
	add	v22.4s, v22.4s, v30.4s
	fmul	v21.4s, v21.4s, v22.4s
	fcmge	v22.4s, v19.4s, v10.4s
	bit	v21.16b, v2.16b, v22.16b
	fcmgt	v19.4s, v17.4s, v19.4s
	orn	v19.16b, v19.16b, v20.16b
	bic	v19.16b, v21.16b, v19.16b
	bic	v20.16b, v18.16b, v20.16b
	orr	v19.16b, v19.16b, v20.16b
	st1	{ v19.s }[0], [x9], #4
	fadd	s0, s0, s19
	subs	x8, x8, #1
	b.ne	.LBB2_325
.LBB2_326:                              //   in Loop: Header=BB2_310 Depth=4
	cmp	w26, #1
	b.lt	.LBB2_309
// %bb.327:                             //   in Loop: Header=BB2_310 Depth=4
	cmp	w26, #8
	b.hs	.LBB2_329
// %bb.328:                             //   in Loop: Header=BB2_310 Depth=4
	mov	x9, xzr
	b	.LBB2_335
.LBB2_329:                              //   in Loop: Header=BB2_310 Depth=4
	dup	v1.4s, v0.s[0]
	mov	x8, xzr
	cbz	x2, .LBB2_332
// %bb.330:                             //   in Loop: Header=BB2_310 Depth=4
	add	x9, x14, x16, lsl #12
	mov	x17, x1
.LBB2_331:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        //       Parent Loop BB2_308 Depth=3
                                        //         Parent Loop BB2_310 Depth=4
                                        // =>        This Inner Loop Header: Depth=5
	ldp	q2, q3, [x9, #-32]
	fdiv	v2.4s, v2.4s, v1.4s
	fdiv	v3.4s, v3.4s, v1.4s
	stp	q2, q3, [x9, #-32]
	ldp	q2, q3, [x9]
	fdiv	v2.4s, v2.4s, v1.4s
	fdiv	v3.4s, v3.4s, v1.4s
	stp	q2, q3, [x9], #64
	add	x8, x8, #16
	subs	x17, x17, #2
	b.ne	.LBB2_331
.LBB2_332:                              //   in Loop: Header=BB2_310 Depth=4
	tbz	w7, #0, .LBB2_334
// %bb.333:                             //   in Loop: Header=BB2_310 Depth=4
	add	x9, x4, x10, lsl #13
	add	x9, x9, x16, lsl #12
	add	x8, x9, x8, lsl #2
	ldp	q2, q3, [x8]
	fdiv	v2.4s, v2.4s, v1.4s
	fdiv	v1.4s, v3.4s, v1.4s
	stp	q2, q1, [x8]
.LBB2_334:                              //   in Loop: Header=BB2_310 Depth=4
	cmp	x28, x26
	mov	x9, x28
	b.eq	.LBB2_309
.LBB2_335:                              //   in Loop: Header=BB2_310 Depth=4
	sub	x8, x26, x9
	add	x9, x9, x16, lsl #10
	add	x9, x13, x9, lsl #2
.LBB2_336:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        //       Parent Loop BB2_308 Depth=3
                                        //         Parent Loop BB2_310 Depth=4
                                        // =>        This Inner Loop Header: Depth=5
	ldr	s1, [x9]
	fdiv	s1, s1, s0
	str	s1, [x9], #4
	subs	x8, x8, #1
	b.ne	.LBB2_336
	b	.LBB2_309
.LBB2_337:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x2, #24
	ldr	x13, [sp, #520]                 // 8-byte Folded Reload
	ldr	x14, [sp, #504]                 // 8-byte Folded Reload
	mov	x8, xzr
	b.lo	.LBB2_340
// %bb.338:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #432]                  // 8-byte Folded Reload
	madd	x9, x9, x14, x13
	mul	x9, x9, x16
	add	x9, x15, x9, lsl #2
	add	x9, x9, #64
	ldr	x10, [sp, #168]                 // 8-byte Folded Reload
	ldr	x11, [sp, #144]                 // 8-byte Folded Reload
.LBB2_339:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x10, #-64]
	stp	q0, q1, [x9, #-64]
	ldp	q0, q1, [x10, #-32]
	stp	q0, q1, [x9, #-32]
	ldp	q0, q1, [x10]
	stp	q0, q1, [x9]
	ldp	q0, q1, [x10, #32]
	add	x8, x8, #32
	stp	q0, q1, [x9, #32]
	subs	x11, x11, #4
	add	x10, x10, #128
	add	x9, x9, #128
	b.ne	.LBB2_339
.LBB2_340:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #256]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_343
// %bb.341:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #432]                  // 8-byte Folded Reload
	madd	x9, x9, x14, x13
	madd	x9, x9, x16, x8
	add	x9, x15, x9, lsl #2
	add	x9, x9, #16
	ldr	x10, [sp, #232]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	ldr	x10, [sp, #256]                 // 8-byte Folded Reload
.LBB2_342:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x8, #-16]
	stp	q0, q1, [x9, #-16]
	subs	x10, x10, #1
	add	x9, x9, #32
	add	x8, x8, #32
	b.ne	.LBB2_342
.LBB2_343:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x28, x26
	mov	x8, x28
	mov	w9, w26
	b.ne	.LBB2_198
	b	.LBB2_210
.LBB2_344:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x2, #24
	b.hs	.LBB2_350
// %bb.345:                             //   in Loop: Header=BB2_9 Depth=2
	mov	x8, xzr
	b	.LBB2_352
.LBB2_346:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x2, #24
	b.hs	.LBB2_356
// %bb.347:                             //   in Loop: Header=BB2_9 Depth=2
	mov	x8, xzr
	b	.LBB2_358
.LBB2_348:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x2, #24
	b.hs	.LBB2_362
// %bb.349:                             //   in Loop: Header=BB2_9 Depth=2
	mov	x8, xzr
	b	.LBB2_364
.LBB2_350:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #336]                  // 8-byte Folded Reload
	madd	x9, x9, x14, x13
	mul	x9, x9, x16
	add	x9, x15, x9, lsl #2
	add	x9, x9, #64
	ldr	x10, [sp, #184]                 // 8-byte Folded Reload
	ldr	x11, [sp, #144]                 // 8-byte Folded Reload
.LBB2_351:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x10, #-112]
	stp	q0, q1, [x9, #-64]
	ldp	q0, q1, [x10, #-80]
	stp	q0, q1, [x9, #-32]
	ldp	q0, q1, [x10, #-48]
	stp	q0, q1, [x9]
	ldp	q0, q1, [x10, #-16]
	add	x8, x8, #32
	stp	q0, q1, [x9, #32]
	subs	x11, x11, #4
	add	x10, x10, #128
	add	x9, x9, #128
	b.ne	.LBB2_351
.LBB2_352:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #256]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_355
// %bb.353:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #336]                  // 8-byte Folded Reload
	madd	x9, x9, x14, x13
	madd	x9, x9, x16, x8
	add	x9, x15, x9, lsl #2
	add	x9, x9, #16
	ldr	x10, [sp, #216]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	ldr	x10, [sp, #256]                 // 8-byte Folded Reload
.LBB2_354:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x8, #-16]
	stp	q0, q1, [x9, #-16]
	subs	x10, x10, #1
	add	x9, x9, #32
	add	x8, x8, #32
	b.ne	.LBB2_354
.LBB2_355:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x28, x26
	mov	x8, x28
	mov	w10, w26
	b.eq	.LBB2_225
	b	.LBB2_217
.LBB2_356:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #432]                  // 8-byte Folded Reload
	ldr	x10, [sp, #496]                 // 8-byte Folded Reload
	madd	x9, x9, x14, x10
	mul	x9, x9, x16
	add	x9, x15, x9, lsl #2
	add	x9, x9, #64
	ldr	x10, [sp, #192]                 // 8-byte Folded Reload
	ldr	x11, [sp, #144]                 // 8-byte Folded Reload
.LBB2_357:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x10, #-112]
	stp	q0, q1, [x9, #-64]
	ldp	q0, q1, [x10, #-80]
	stp	q0, q1, [x9, #-32]
	ldp	q0, q1, [x10, #-48]
	stp	q0, q1, [x9]
	ldp	q0, q1, [x10, #-16]
	add	x8, x8, #32
	stp	q0, q1, [x9, #32]
	subs	x11, x11, #4
	add	x10, x10, #128
	add	x9, x9, #128
	b.ne	.LBB2_357
.LBB2_358:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #256]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_361
// %bb.359:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #432]                  // 8-byte Folded Reload
	ldr	x10, [sp, #496]                 // 8-byte Folded Reload
	madd	x9, x9, x14, x10
	madd	x9, x9, x16, x8
	add	x9, x15, x9, lsl #2
	add	x9, x9, #16
	ldr	x10, [sp, #224]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	ldr	x10, [sp, #256]                 // 8-byte Folded Reload
.LBB2_360:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x8, #-16]
	stp	q0, q1, [x9, #-16]
	subs	x10, x10, #1
	add	x9, x9, #32
	add	x8, x8, #32
	b.ne	.LBB2_360
.LBB2_361:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x28, x26
	mov	x8, x28
	mov	w10, w26
	b.eq	.LBB2_240
	b	.LBB2_232
.LBB2_362:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #336]                  // 8-byte Folded Reload
	ldr	x10, [sp, #496]                 // 8-byte Folded Reload
	madd	x9, x9, x14, x10
	mul	x9, x9, x16
	add	x9, x15, x9, lsl #2
	add	x9, x9, #64
	ldr	x10, [sp, #176]                 // 8-byte Folded Reload
	ldr	x11, [sp, #144]                 // 8-byte Folded Reload
.LBB2_363:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x10, #-112]
	stp	q0, q1, [x9, #-64]
	ldp	q0, q1, [x10, #-80]
	stp	q0, q1, [x9, #-32]
	ldp	q0, q1, [x10, #-48]
	stp	q0, q1, [x9]
	ldp	q0, q1, [x10, #-16]
	add	x8, x8, #32
	stp	q0, q1, [x9, #32]
	subs	x11, x11, #4
	add	x10, x10, #128
	add	x9, x9, #128
	b.ne	.LBB2_363
.LBB2_364:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #256]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_367
// %bb.365:                             //   in Loop: Header=BB2_9 Depth=2
	ldr	x9, [sp, #336]                  // 8-byte Folded Reload
	ldr	x10, [sp, #496]                 // 8-byte Folded Reload
	madd	x9, x9, x14, x10
	madd	x9, x9, x16, x8
	add	x9, x15, x9, lsl #2
	add	x9, x9, #16
	ldr	x10, [sp, #208]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	ldr	x10, [sp, #256]                 // 8-byte Folded Reload
.LBB2_366:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x8, #-16]
	stp	q0, q1, [x9, #-16]
	subs	x10, x10, #1
	add	x9, x9, #32
	add	x8, x8, #32
	b.ne	.LBB2_366
.LBB2_367:                              //   in Loop: Header=BB2_9 Depth=2
	cmp	x28, x26
	mov	x8, x28
	mov	w10, w26
	b.eq	.LBB2_255
	b	.LBB2_247
.LBB2_368:                              //   in Loop: Header=BB2_9 Depth=2
	mov	x10, xzr
	add	x14, x14, #4
	mov	w9, #1
	movk	w9, #22656, lsl #16
.LBB2_369:                              //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_9 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x8, x10
	b.eq	.LBB2_372
// %bb.370:                             //   in Loop: Header=BB2_369 Depth=3
	ldr	w15, [x14, x10, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x10, x10, #1
	cmp	w15, w9
	b.lo	.LBB2_369
// %bb.371:                             //   in Loop: Header=BB2_9 Depth=2
	cmp	x10, x11
	b.lo	.LBB2_53
.LBB2_372:                              //   in Loop: Header=BB2_9 Depth=2
	ldr	w8, [x20, #52]
	ldr	x9, [sp, #520]                  // 8-byte Folded Reload
	add	w8, w9, w8
	add	w9, w8, #2
	b	.LBB2_54
.LBB2_373:
	add	w9, w8, #3
	add	w11, w8, #6
	cmp	w9, #0
	csel	w9, w11, w9, lt
	asr	w9, w9, #2
	cmp	w9, w1
	b.le	.LBB2_619
// %bb.374:
	add	w19, w14, w10
	ldr	w10, [sp, #540]                 // 4-byte Folded Reload
	cmp	w10, #0
	ldrsw	x10, [x20, #56]
	add	x13, sp, #568
	mov	w11, w1
	cset	w12, eq
	str	w12, [sp, #56]                  // 4-byte Folded Spill
	add	x15, x13, #1, lsl #12           // =4096
	add	x12, x13, #2, lsl #12           // =8192
	stp	x12, x15, [sp, #104]            // 16-byte Folded Spill
	add	x12, x13, #3, lsl #12           // =12288
	str	x12, [sp, #96]                  // 8-byte Folded Spill
	mov	w12, w19
	sxtw	x11, w11
	sxtw	x27, w12
	add	x10, x10, #15
	and	x10, x10, #0xfffffffffffffff0
	orr	x12, x10, #0x4
	mov	w10, w2
	sxtw	x10, w10
	sxtw	x9, w9
	stp	x9, x10, [sp, #64]              // 16-byte Folded Spill
	lsl	w9, w1, #2
	neg	w10, w9
	str	w10, [sp, #88]                  // 4-byte Folded Spill
	sub	x10, x19, #1
	str	x10, [sp, #416]                 // 8-byte Folded Spill
	and	x10, x19, #0xfffffff8
	str	x10, [sp, #368]                 // 8-byte Folded Spill
	sub	x10, x10, #8
	str	x10, [sp, #360]                 // 8-byte Folded Spill
	lsr	x10, x10, #3
	add	x10, x10, #1
	and	x17, x19, #0x3
	and	x15, x10, #0x3ffffffffffffffe
	str	x15, [sp, #232]                 // 8-byte Folded Spill
	and	x15, x10, #0x3
	str	x15, [sp, #216]                 // 8-byte Folded Spill
	str	x10, [sp, #344]                 // 8-byte Folded Spill
	and	x10, x10, #0x3ffffffffffffffc
	stp	x10, x12, [sp, #152]            // 16-byte Folded Spill
	lsl	w10, w2, #2
	str	w10, [sp, #60]                  // 4-byte Folded Spill
	lsl	x24, x12, #2
	add	x10, x13, #32
	str	x10, [sp, #200]                 // 8-byte Folded Spill
	and	x10, x19, #0xfffffffc
	neg	x10, x10
	str	x10, [sp, #384]                 // 8-byte Folded Spill
	add	x10, x13, #8
	str	x10, [sp, #168]                 // 8-byte Folded Spill
	adrp	x10, .LCPI2_0
	ldr	q0, [x10, :lo12:.LCPI2_0]
	str	q0, [sp, #32]                   // 16-byte Folded Spill
	adrp	x10, .LCPI2_1
	ldr	q0, [x10, :lo12:.LCPI2_1]
	str	q0, [sp, #16]                   // 16-byte Folded Spill
	mov	w22, #4096
	fmov	d29, x22
	mov	w21, #8192
	fmov	d31, x21
	mvni	v8.4s, #127, msl #16
	movi	v9.4s, #63, lsl #24
	movi	v10.4s, #191, lsl #24
	movi	v11.4s, #67, lsl #24
	stp	q31, q29, [sp, #240]            // 32-byte Folded Spill
	str	x17, [sp, #336]                 // 8-byte Folded Spill
.LBB2_375:                              // =>This Loop Header: Depth=1
                                        //     Child Loop BB2_379 Depth 2
                                        //       Child Loop BB2_385 Depth 3
                                        //       Child Loop BB2_390 Depth 3
                                        //       Child Loop BB2_395 Depth 3
                                        //       Child Loop BB2_400 Depth 3
                                        //       Child Loop BB2_406 Depth 3
                                        //       Child Loop BB2_411 Depth 3
                                        //       Child Loop BB2_416 Depth 3
                                        //       Child Loop BB2_421 Depth 3
                                        //       Child Loop BB2_428 Depth 3
                                        //         Child Loop BB2_431 Depth 4
                                        //         Child Loop BB2_441 Depth 4
                                        //         Child Loop BB2_452 Depth 4
                                        //       Child Loop BB2_530 Depth 3
                                        //       Child Loop BB2_544 Depth 3
                                        //         Child Loop BB2_549 Depth 4
                                        //         Child Loop BB2_552 Depth 4
                                        //         Child Loop BB2_556 Depth 4
                                        //         Child Loop BB2_559 Depth 4
                                        //         Child Loop BB2_565 Depth 4
                                        //         Child Loop BB2_569 Depth 4
                                        //         Child Loop BB2_585 Depth 4
                                        //         Child Loop BB2_588 Depth 4
                                        //         Child Loop BB2_577 Depth 4
                                        //         Child Loop BB2_580 Depth 4
                                        //       Child Loop BB2_606 Depth 3
                                        //         Child Loop BB2_610 Depth 4
                                        //         Child Loop BB2_613 Depth 4
                                        //       Child Loop BB2_598 Depth 3
	sxtw	x9, w9
	str	x9, [sp, #208]                  // 8-byte Folded Spill
	lsl	w9, w11, #2
	sub	w28, w8, w9
	cmp	w28, #4
	mov	w10, #4
	csel	w23, w28, w10, lt
	cmp	w14, #1
	b.lt	.LBB2_617
// %bb.376:                             //   in Loop: Header=BB2_375 Depth=1
	str	x11, [sp, #80]                  // 8-byte Folded Spill
	mov	x0, xzr
	ldr	w10, [sp, #540]                 // 4-byte Folded Reload
	cmp	w10, #0
	cset	w10, ne
	sxtw	x11, w9
	str	x11, [sp, #448]                 // 8-byte Folded Spill
	cmp	w28, #3
	cset	w11, gt
	and	w10, w10, w11
	str	w10, [sp, #176]                 // 4-byte Folded Spill
	cmp	w28, #1
	cset	w10, lt
	orr	w11, w9, #0x1
	sxtw	x11, w11
	str	x11, [sp, #144]                 // 8-byte Folded Spill
	orr	w11, w9, #0x2
	sxtw	x11, w11
	orr	w9, w9, #0x3
	sxtw	x9, w9
	stp	x9, x11, [sp, #128]             // 16-byte Folded Spill
	ldr	w9, [sp, #56]                   // 4-byte Folded Reload
	orr	w9, w9, w10
	str	w9, [sp, #120]                  // 4-byte Folded Spill
	ldr	w9, [sp, #88]                   // 4-byte Folded Reload
	add	w8, w8, w9
	cmp	w8, #4
	mov	w9, #4
	csel	w8, w8, w9, lt
	cmp	w8, #1
	csinc	w9, w8, wzr, gt
	sub	x10, x9, #1
	add	w8, w9, #1
	str	x10, [sp, #376]                 // 8-byte Folded Spill
	dup	v0.2d, x10
	ldr	q1, [sp, #32]                   // 16-byte Folded Reload
	cmhs	v1.2d, v0.2d, v1.2d
	xtn	v1.2s, v1.2d
	mov	w10, v1.s[1]
	str	w10, [sp, #408]                 // 4-byte Folded Spill
	and	x8, x8, #0xe
	str	x8, [sp, #400]                  // 8-byte Folded Spill
	fmov	w8, s1
	str	w8, [sp, #392]                  // 4-byte Folded Spill
	ldr	q1, [sp, #16]                   // 16-byte Folded Reload
	cmhi	v0.2d, v0.2d, v1.2d
	xtn	v0.2s, v0.2d
	mov	w8, v0.s[1]
	str	w8, [sp, #296]                  // 4-byte Folded Spill
	fmov	w8, s0
	str	w8, [sp, #288]                  // 4-byte Folded Spill
	str	x9, [sp, #512]                  // 8-byte Folded Spill
	lsl	x8, x9, #12
	str	x8, [sp, #560]                  // 8-byte Folded Spill
	mov	w8, #1
	str	w8, [sp, #280]                  // 4-byte Folded Spill
	str	w28, [sp, #528]                 // 4-byte Folded Spill
	b	.LBB2_379
.LBB2_377:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	x8, [x20]
	ldrsw	x9, [x20, #72]
	ldr	x25, [sp, #504]                 // 8-byte Folded Reload
	ldr	x10, [sp, #144]                 // 8-byte Folded Reload
	madd	x10, x1, x10, x25
	mul	x11, x2, x9
	mul	x10, x10, x9
	add	x5, x8, x11, lsl #2
	add	x6, x8, x10, lsl #2
	ldr	x10, [sp, #136]                 // 8-byte Folded Reload
	madd	x10, x1, x10, x25
	mul	x10, x10, x9
	add	x7, x8, x10, lsl #2
	ldr	x10, [sp, #128]                 // 8-byte Folded Reload
	madd	x10, x1, x10, x25
	mul	x9, x10, x9
	add	x8, x8, x9, lsl #2
	add	x1, sp, #568
	str	w25, [sp, #8]
	str	x8, [sp]
	mov	x0, x20
	ldp	x3, x2, [sp, #104]              // 16-byte Folded Reload
	ldr	x4, [sp, #96]                   // 8-byte Folded Reload
	bl	mla_pv_row4
	mov	x0, x25
	movi	v11.4s, #67, lsl #24
	movi	v10.4s, #191, lsl #24
	movi	v9.4s, #63, lsl #24
	mvni	v8.4s, #127, msl #16
	ldp	q31, q29, [sp, #240]            // 32-byte Folded Reload
	ldr	q30, [sp, #304]                 // 16-byte Folded Reload
.LBB2_378:                              //   in Loop: Header=BB2_379 Depth=2
	add	x0, x0, #1
	ldrsw	x14, [x20, #48]
	ldr	w8, [sp, #280]                  // 4-byte Folded Reload
	add	w8, w8, #1
	str	w8, [sp, #280]                  // 4-byte Folded Spill
	cmp	x0, x14
	b.ge	.LBB2_616
.LBB2_379:                              //   Parent Loop BB2_375 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB2_385 Depth 3
                                        //       Child Loop BB2_390 Depth 3
                                        //       Child Loop BB2_395 Depth 3
                                        //       Child Loop BB2_400 Depth 3
                                        //       Child Loop BB2_406 Depth 3
                                        //       Child Loop BB2_411 Depth 3
                                        //       Child Loop BB2_416 Depth 3
                                        //       Child Loop BB2_421 Depth 3
                                        //       Child Loop BB2_428 Depth 3
                                        //         Child Loop BB2_431 Depth 4
                                        //         Child Loop BB2_441 Depth 4
                                        //         Child Loop BB2_452 Depth 4
                                        //       Child Loop BB2_530 Depth 3
                                        //       Child Loop BB2_544 Depth 3
                                        //         Child Loop BB2_549 Depth 4
                                        //         Child Loop BB2_552 Depth 4
                                        //         Child Loop BB2_556 Depth 4
                                        //         Child Loop BB2_559 Depth 4
                                        //         Child Loop BB2_565 Depth 4
                                        //         Child Loop BB2_569 Depth 4
                                        //         Child Loop BB2_585 Depth 4
                                        //         Child Loop BB2_588 Depth 4
                                        //         Child Loop BB2_577 Depth 4
                                        //         Child Loop BB2_580 Depth 4
                                        //       Child Loop BB2_606 Depth 3
                                        //         Child Loop BB2_610 Depth 4
                                        //         Child Loop BB2_613 Depth 4
                                        //       Child Loop BB2_598 Depth 3
	ldr	w8, [x20, #44]
	str	x8, [sp, #192]                  // 8-byte Folded Spill
	sxtw	x1, w8
	ldr	x8, [sp, #448]                  // 8-byte Folded Reload
	madd	x2, x1, x8, x0
	ldpsw	x10, x3, [x20, #64]
	mul	x9, x2, x10
	ldr	x8, [x20, #8]
	str	x10, [sp, #544]                 // 8-byte Folded Spill
	mul	x11, x10, x1
	cmp	w23, #1
	csel	x10, x11, xzr, gt
	add	x9, x8, x9, lsl #2
	lsl	x12, x11, #2
	cmp	w23, #3
	add	x11, x9, x10, lsl #2
	add	x13, x11, x12
	stp	x9, x9, [sp, #480]              // 16-byte Folded Spill
	add	x12, x13, x12
	csel	x12, x9, x12, eq
	cmp	w23, #2
	csel	x13, x13, x9, gt
	csel	x12, x12, x9, gt
	stp	x12, x13, [sp, #456]            // 16-byte Folded Spill
	str	x9, [sp, #496]                  // 8-byte Folded Spill
	str	x9, [sp, #472]                  // 8-byte Folded Spill
	cbz	w3, .LBB2_381
// %bb.380:                             //   in Loop: Header=BB2_379 Depth=2
	ldr	x12, [x20, #16]
	mul	x13, x2, x3
	add	x14, x12, x13, lsl #2
	mul	x12, x3, x1
	cmp	w23, #1
	csel	x13, x12, xzr, gt
	add	x13, x14, x13, lsl #2
	lsl	x12, x12, #2
	stp	x13, x14, [sp, #488]            // 16-byte Folded Spill
	add	x13, x13, x12
	cmp	w23, #2
	csel	x13, x13, x14, gt
	add	x12, x13, x12
	cmp	w23, #3
	csel	x12, x12, x14, gt
	stp	x12, x13, [sp, #472]            // 16-byte Folded Spill
.LBB2_381:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	w12, [x20, #100]
	mov	w13, w19
	str	w12, [sp, #184]                 // 4-byte Folded Spill
	cbz	w12, .LBB2_425
// %bb.382:                             //   in Loop: Header=BB2_379 Depth=2
	ldr	x12, [sp, #544]                 // 8-byte Folded Reload
	cbz	w12, .LBB2_403
// %bb.383:                             //   in Loop: Header=BB2_379 Depth=2
	ldr	w9, [x9]
	and	w9, w9, #0x7fffffff
	mov	w12, #1484783616
	cmp	w9, w12
	mov	w13, w19
	b.hi	.LBB2_425
// %bb.384:                             //   in Loop: Header=BB2_379 Depth=2
	mov	x13, xzr
	ldr	x9, [sp, #208]                  // 8-byte Folded Reload
	madd	x9, x9, x1, x0
	ldr	x15, [sp, #544]                 // 8-byte Folded Reload
	mul	x12, x9, x15
	add	x9, x8, x12, lsl #2
	add	x14, x9, #4
	sub	x9, x15, #1
.LBB2_385:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x13
	b.eq	.LBB2_388
// %bb.386:                             //   in Loop: Header=BB2_385 Depth=3
	ldr	w15, [x14, x13, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x13, x13, #1
	mov	w16, #1
	movk	w16, #22656, lsl #16
	cmp	w15, w16
	b.lo	.LBB2_385
// %bb.387:                             //   in Loop: Header=BB2_379 Depth=2
	ldr	x14, [sp, #544]                 // 8-byte Folded Reload
	cmp	x13, x14
	mov	w13, w19
	b.lo	.LBB2_425
.LBB2_388:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w13, #1484783616
	cmp	w11, w13
	mov	w13, w19
	b.hi	.LBB2_425
// %bb.389:                             //   in Loop: Header=BB2_379 Depth=2
	mov	x11, xzr
	add	x12, x10, x12
	add	x12, x8, x12, lsl #2
	add	x12, x12, #4
.LBB2_390:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_393
// %bb.391:                             //   in Loop: Header=BB2_390 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_390
// %bb.392:                             //   in Loop: Header=BB2_379 Depth=2
	ldr	x12, [sp, #544]                 // 8-byte Folded Reload
	cmp	x11, x12
	mov	w13, w19
	b.lo	.LBB2_425
.LBB2_393:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	x11, [sp, #464]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_425
// %bb.394:                             //   in Loop: Header=BB2_379 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #464]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_395:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_398
// %bb.396:                             //   in Loop: Header=BB2_395 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_395
// %bb.397:                             //   in Loop: Header=BB2_379 Depth=2
	ldr	x12, [sp, #544]                 // 8-byte Folded Reload
	cmp	x11, x12
	mov	w13, w19
	b.lo	.LBB2_425
.LBB2_398:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	x11, [sp, #456]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_425
// %bb.399:                             //   in Loop: Header=BB2_379 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #456]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_400:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_403
// %bb.401:                             //   in Loop: Header=BB2_400 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_400
// %bb.402:                             //   in Loop: Header=BB2_379 Depth=2
	ldr	x9, [sp, #544]                  // 8-byte Folded Reload
	cmp	x11, x9
	mov	w13, w19
	b.lo	.LBB2_425
.LBB2_403:                              //   in Loop: Header=BB2_379 Depth=2
	cbz	w3, .LBB2_424
// %bb.404:                             //   in Loop: Header=BB2_379 Depth=2
	ldr	x9, [sp, #496]                  // 8-byte Folded Reload
	ldr	w9, [x9]
	and	w9, w9, #0x7fffffff
	mov	w11, #1484783616
	cmp	w9, w11
	mov	w13, w19
	b.hi	.LBB2_425
// %bb.405:                             //   in Loop: Header=BB2_379 Depth=2
	mov	x11, xzr
	ldr	x9, [sp, #496]                  // 8-byte Folded Reload
	add	x12, x9, #4
	sub	x9, x3, #1
.LBB2_406:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_409
// %bb.407:                             //   in Loop: Header=BB2_406 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_406
// %bb.408:                             //   in Loop: Header=BB2_379 Depth=2
	cmp	x11, x3
	mov	w13, w19
	b.lo	.LBB2_425
.LBB2_409:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	x11, [sp, #488]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_425
// %bb.410:                             //   in Loop: Header=BB2_379 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #488]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_411:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_414
// %bb.412:                             //   in Loop: Header=BB2_411 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_411
// %bb.413:                             //   in Loop: Header=BB2_379 Depth=2
	cmp	x11, x3
	mov	w13, w19
	b.lo	.LBB2_425
.LBB2_414:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	x11, [sp, #480]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_425
// %bb.415:                             //   in Loop: Header=BB2_379 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #480]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_416:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_419
// %bb.417:                             //   in Loop: Header=BB2_416 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_416
// %bb.418:                             //   in Loop: Header=BB2_379 Depth=2
	cmp	x11, x3
	mov	w13, w19
	b.lo	.LBB2_425
.LBB2_419:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	x11, [sp, #472]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_425
// %bb.420:                             //   in Loop: Header=BB2_379 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #472]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_421:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_424
// %bb.422:                             //   in Loop: Header=BB2_421 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_421
// %bb.423:                             //   in Loop: Header=BB2_379 Depth=2
	cmp	x11, x3
	mov	w13, w19
	b.lo	.LBB2_425
.LBB2_424:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	w9, [x20, #52]
	add	w9, w0, w9
	add	w13, w9, #1
.LBB2_425:                              //   in Loop: Header=BB2_379 Depth=2
	str	x2, [sp, #328]                  // 8-byte Folded Spill
	str	x1, [sp, #352]                  // 8-byte Folded Spill
	str	x0, [sp, #504]                  // 8-byte Folded Spill
	str	x13, [sp, #224]                 // 8-byte Folded Spill
	cmp	w13, #1
	b.lt	.LBB2_527
// %bb.426:                             //   in Loop: Header=BB2_379 Depth=2
	mov	x0, xzr
	ldr	x9, [sp, #224]                  // 8-byte Folded Reload
	mov	w1, w9
	ldr	x13, [sp, #544]                 // 8-byte Folded Reload
	and	x11, x13, #0xffffffff
	and	x9, x3, #0xffffffff
	stp	x9, x11, [sp, #432]             // 16-byte Folded Spill
	ldp	x6, x9, [sp, #200]              // 16-byte Folded Reload
	ldr	x11, [sp, #504]                 // 8-byte Folded Reload
	ldr	x12, [sp, #352]                 // 8-byte Folded Reload
	madd	x9, x9, x12, x11
	mul	x9, x9, x13
	add	x8, x8, x9, lsl #2
	str	x8, [sp, #424]                  // 8-byte Folded Spill
	ldr	x8, [sp, #160]                  // 8-byte Folded Reload
	orr	x9, xzr, #0x8
	madd	x14, x8, x13, x9
	mov	w7, #8
	str	x3, [sp, #520]                  // 8-byte Folded Spill
	b	.LBB2_428
.LBB2_427:                              //   in Loop: Header=BB2_428 Depth=3
	add	x0, x0, #16
	add	x7, x7, #16
	ldr	x14, [sp, #552]                 // 8-byte Folded Reload
	add	x14, x14, #16
	add	x6, x6, #64
	cmp	x0, x1
	ldr	x3, [sp, #520]                  // 8-byte Folded Reload
	b.hs	.LBB2_527
.LBB2_428:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_431 Depth 4
                                        //         Child Loop BB2_441 Depth 4
                                        //         Child Loop BB2_452 Depth 4
	ldr	x8, [sp, #544]                  // 8-byte Folded Reload
	cmp	w8, #1
	b.lt	.LBB2_437
// %bb.429:                             //   in Loop: Header=BB2_428 Depth=3
	movi	v0.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	ldr	x12, [x20, #32]
	movi	v19.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	ldr	x8, [sp, #440]                  // 8-byte Folded Reload
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	ldp	x9, x11, [sp, #456]             // 16-byte Folded Reload
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	add	x12, x12, x7, lsl #2
	ldr	x13, [sp, #424]                 // 8-byte Folded Reload
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	ldr	w15, [sp, #528]                 // 4-byte Folded Reload
	b	.LBB2_431
.LBB2_430:                              //   in Loop: Header=BB2_431 Depth=4
	ldr	s28, [x13], #4
	fmla	v18.4s, v26.4s, v28.s[0]
	fmla	v19.4s, v25.4s, v28.s[0]
	fmla	v20.4s, v27.4s, v28.s[0]
	fmla	v0.4s, v24.4s, v28.s[0]
	add	x11, x11, #4
	add	x9, x9, #4
	subs	x8, x8, #1
	add	x12, x12, x24
	b.eq	.LBB2_438
.LBB2_431:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_428 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	q26, q25, [x12, #-32]
	cmp	w23, #2
	ldp	q27, q24, [x12]
	b.lt	.LBB2_434
// %bb.432:                             //   in Loop: Header=BB2_431 Depth=4
	ldr	s28, [x13, x10, lsl #2]
	fmla	v2.4s, v26.4s, v28.s[0]
	fmla	v3.4s, v25.4s, v28.s[0]
	fmla	v4.4s, v27.4s, v28.s[0]
	fmla	v5.4s, v24.4s, v28.s[0]
	cmp	w23, #2
	b.gt	.LBB2_435
.LBB2_433:                              //   in Loop: Header=BB2_431 Depth=4
	cmp	w23, #4
	b.lt	.LBB2_430
	b	.LBB2_436
.LBB2_434:                              //   in Loop: Header=BB2_431 Depth=4
	cmp	w23, #2
	b.le	.LBB2_433
.LBB2_435:                              //   in Loop: Header=BB2_431 Depth=4
	ldr	s28, [x11]
	fmla	v6.4s, v26.4s, v28.s[0]
	fmla	v7.4s, v25.4s, v28.s[0]
	fmla	v16.4s, v27.4s, v28.s[0]
	fmla	v17.4s, v24.4s, v28.s[0]
	cmp	w23, #4
	b.lt	.LBB2_430
.LBB2_436:                              //   in Loop: Header=BB2_431 Depth=4
	ldr	s28, [x9]
	fmla	v21.4s, v26.4s, v28.s[0]
	fmla	v22.4s, v25.4s, v28.s[0]
	fmla	v23.4s, v27.4s, v28.s[0]
	fmla	v1.4s, v24.4s, v28.s[0]
	b	.LBB2_430
.LBB2_437:                              //   in Loop: Header=BB2_428 Depth=3
	movi	v1.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	ldr	w15, [sp, #528]                 // 4-byte Folded Reload
.LBB2_438:                              //   in Loop: Header=BB2_428 Depth=3
	cmp	w3, #1
	str	x14, [sp, #552]                 // 8-byte Folded Spill
	b.lt	.LBB2_447
// %bb.439:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	x12, [x20, #32]
	ldr	x9, [sp, #432]                  // 8-byte Folded Reload
	ldp	x11, x13, [sp, #472]            // 16-byte Folded Reload
	add	x12, x12, x14, lsl #2
	ldp	x14, x8, [sp, #488]             // 16-byte Folded Reload
	b	.LBB2_441
.LBB2_440:                              //   in Loop: Header=BB2_441 Depth=4
	ldr	s28, [x8], #4
	fmla	v18.4s, v26.4s, v28.s[0]
	fmla	v19.4s, v25.4s, v28.s[0]
	fmla	v20.4s, v27.4s, v28.s[0]
	add	x14, x14, #4
	add	x13, x13, #4
	add	x11, x11, #4
	subs	x9, x9, #1
	fmla	v0.4s, v24.4s, v28.s[0]
	add	x12, x12, x24
	b.eq	.LBB2_447
.LBB2_441:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_428 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	q26, q25, [x12, #-32]
	cmp	w23, #2
	ldp	q27, q24, [x12]
	b.lt	.LBB2_444
// %bb.442:                             //   in Loop: Header=BB2_441 Depth=4
	ldr	s28, [x14]
	fmla	v2.4s, v26.4s, v28.s[0]
	fmla	v3.4s, v25.4s, v28.s[0]
	fmla	v4.4s, v27.4s, v28.s[0]
	fmla	v5.4s, v24.4s, v28.s[0]
	cmp	w23, #2
	b.gt	.LBB2_445
.LBB2_443:                              //   in Loop: Header=BB2_441 Depth=4
	cmp	w23, #4
	b.lt	.LBB2_440
	b	.LBB2_446
.LBB2_444:                              //   in Loop: Header=BB2_441 Depth=4
	cmp	w23, #2
	b.le	.LBB2_443
.LBB2_445:                              //   in Loop: Header=BB2_441 Depth=4
	ldr	s28, [x13]
	fmla	v6.4s, v26.4s, v28.s[0]
	fmla	v7.4s, v25.4s, v28.s[0]
	fmla	v16.4s, v27.4s, v28.s[0]
	fmla	v17.4s, v24.4s, v28.s[0]
	cmp	w23, #4
	b.lt	.LBB2_440
.LBB2_446:                              //   in Loop: Header=BB2_441 Depth=4
	ldr	s28, [x11]
	fmla	v21.4s, v26.4s, v28.s[0]
	fmla	v22.4s, v25.4s, v28.s[0]
	fmla	v23.4s, v27.4s, v28.s[0]
	fmla	v1.4s, v24.4s, v28.s[0]
	b	.LBB2_440
.LBB2_447:                              //   in Loop: Header=BB2_428 Depth=3
	cmp	w15, #1
	b.lt	.LBB2_427
// %bb.448:                             //   in Loop: Header=BB2_428 Depth=3
	mov	x25, xzr
	orr	x26, x0, #0x4
	orr	x28, x0, #0x8
	orr	x30, x0, #0xc
	orr	x17, x0, #0x1
	orr	x12, x0, #0x2
	orr	x11, x0, #0x3
	mov	w8, #5
	orr	x16, x0, x8
	orr	x15, x0, #0x6
	orr	x14, x0, #0x7
	mov	w8, #9
	orr	x13, x0, x8
	mov	w8, #10
	orr	x2, x0, x8
	mov	w8, #11
	orr	x3, x0, x8
	mov	w8, #13
	orr	x4, x0, x8
	orr	x9, x0, #0xe
	orr	x8, x0, #0xf
	b	.LBB2_452
.LBB2_449:                              //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s24, s25, v24.s[3]
.LBB2_450:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	str	s24, [x5, #28]
.LBB2_451:                              //   in Loop: Header=BB2_452 Depth=4
	add	x25, x25, #1, lsl #12           // =4096
	ldr	x5, [sp, #560]                  // 8-byte Folded Reload
	cmp	x5, x25
	b.eq	.LBB2_427
.LBB2_452:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_428 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	fmov	d24, xzr
	fmov	d25, x25
	cmeq	v24.2d, v25.2d, v24.2d
	dup	v24.2d, v24.d[0]
	cmeq	v26.2d, v25.2d, v29.2d
	cmeq	v25.2d, v25.2d, v31.2d
	dup	v25.2d, v25.d[0]
	bsl	v25.16b, v6.16b, v21.16b
	dup	v26.2d, v26.d[0]
	bit	v25.16b, v2.16b, v26.16b
	bsl	v24.16b, v18.16b, v25.16b
	cmp	x0, x27
	b.ge	.LBB2_457
// %bb.453:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[0]
	add	x5, x6, x25
	stur	s25, [x5, #-32]
	cmp	x17, x27
	b.lt	.LBB2_458
.LBB2_454:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x12, x27
	b.ge	.LBB2_464
.LBB2_455:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x12, x1
	b.hs	.LBB2_460
// %bb.456:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[2]
	b	.LBB2_461
.LBB2_457:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x17, x27
	b.ge	.LBB2_454
.LBB2_458:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x17, x1
	b.hs	.LBB2_462
// %bb.459:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[1]
	b	.LBB2_463
.LBB2_460:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_461:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	stur	s25, [x5, #-24]
	cmp	x11, x27
	b.ge	.LBB2_469
	b	.LBB2_465
.LBB2_462:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_463:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	stur	s25, [x5, #-28]
	cmp	x12, x27
	b.lt	.LBB2_455
.LBB2_464:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x11, x27
	b.ge	.LBB2_469
.LBB2_465:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x11, x1
	b.hs	.LBB2_467
// %bb.466:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s24, s25, v24.s[3]
	b	.LBB2_468
.LBB2_467:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s24, w5
.LBB2_468:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	stur	s24, [x5, #-20]
.LBB2_469:                              //   in Loop: Header=BB2_452 Depth=4
	fmov	d24, xzr
	fmov	d25, x21
	fmov	d26, x25
	cmeq	v25.2d, v26.2d, v25.2d
	dup	v25.2d, v25.d[0]
	bsl	v25.16b, v7.16b, v22.16b
	fmov	d27, x22
	cmeq	v27.2d, v26.2d, v27.2d
	dup	v27.2d, v27.d[0]
	bit	v25.16b, v3.16b, v27.16b
	cmeq	v24.2d, v26.2d, v24.2d
	dup	v24.2d, v24.d[0]
	bsl	v24.16b, v19.16b, v25.16b
	cmp	x26, x27
	b.ge	.LBB2_472
// %bb.470:                             //   in Loop: Header=BB2_452 Depth=4
	cmp	x26, x1
	b.hs	.LBB2_475
// %bb.471:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[0]
	b	.LBB2_476
.LBB2_472:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x16, x27
	b.ge	.LBB2_477
.LBB2_473:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x16, x1
	b.hs	.LBB2_480
// %bb.474:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[1]
	b	.LBB2_481
.LBB2_475:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_476:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	stur	s25, [x5, #-16]
	cmp	x16, x27
	b.lt	.LBB2_473
.LBB2_477:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x15, x27
	b.ge	.LBB2_482
.LBB2_478:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x15, x1
	b.hs	.LBB2_483
// %bb.479:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[2]
	b	.LBB2_484
.LBB2_480:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_481:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	stur	s25, [x5, #-12]
	cmp	x15, x27
	b.lt	.LBB2_478
.LBB2_482:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x14, x27
	b.lt	.LBB2_485
	b	.LBB2_489
.LBB2_483:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_484:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	stur	s25, [x5, #-8]
	cmp	x14, x27
	b.ge	.LBB2_489
.LBB2_485:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x14, x1
	b.hs	.LBB2_487
// %bb.486:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s24, s25, v24.s[3]
	b	.LBB2_488
.LBB2_487:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s24, w5
.LBB2_488:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	stur	s24, [x5, #-4]
.LBB2_489:                              //   in Loop: Header=BB2_452 Depth=4
	fmov	d24, xzr
	fmov	d25, x21
	fmov	d26, x25
	cmeq	v25.2d, v26.2d, v25.2d
	dup	v25.2d, v25.d[0]
	bsl	v25.16b, v16.16b, v23.16b
	fmov	d27, x22
	cmeq	v27.2d, v26.2d, v27.2d
	dup	v27.2d, v27.d[0]
	bit	v25.16b, v4.16b, v27.16b
	cmeq	v24.2d, v26.2d, v24.2d
	dup	v24.2d, v24.d[0]
	bsl	v24.16b, v20.16b, v25.16b
	cmp	x28, x27
	b.ge	.LBB2_492
// %bb.490:                             //   in Loop: Header=BB2_452 Depth=4
	cmp	x28, x1
	b.hs	.LBB2_495
// %bb.491:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[0]
	b	.LBB2_496
.LBB2_492:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x13, x27
	b.ge	.LBB2_497
.LBB2_493:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x13, x1
	b.hs	.LBB2_500
// %bb.494:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[1]
	b	.LBB2_501
.LBB2_495:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_496:                              //   in Loop: Header=BB2_452 Depth=4
	str	s25, [x6, x25]
	cmp	x13, x27
	b.lt	.LBB2_493
.LBB2_497:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x2, x27
	b.ge	.LBB2_502
.LBB2_498:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x2, x1
	b.hs	.LBB2_503
// %bb.499:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[2]
	b	.LBB2_504
.LBB2_500:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_501:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	str	s25, [x5, #4]
	cmp	x2, x27
	b.lt	.LBB2_498
.LBB2_502:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x3, x27
	b.lt	.LBB2_505
	b	.LBB2_509
.LBB2_503:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_504:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	str	s25, [x5, #8]
	cmp	x3, x27
	b.ge	.LBB2_509
.LBB2_505:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x3, x1
	b.hs	.LBB2_507
// %bb.506:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s24, s25, v24.s[3]
	b	.LBB2_508
.LBB2_507:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s24, w5
.LBB2_508:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	str	s24, [x5, #12]
.LBB2_509:                              //   in Loop: Header=BB2_452 Depth=4
	fmov	d24, xzr
	fmov	d25, x21
	fmov	d26, x25
	cmeq	v25.2d, v26.2d, v25.2d
	dup	v25.2d, v25.d[0]
	bsl	v25.16b, v17.16b, v1.16b
	fmov	d27, x22
	cmeq	v27.2d, v26.2d, v27.2d
	dup	v27.2d, v27.d[0]
	bit	v25.16b, v5.16b, v27.16b
	cmeq	v24.2d, v26.2d, v24.2d
	dup	v24.2d, v24.d[0]
	bsl	v24.16b, v0.16b, v25.16b
	cmp	x30, x27
	b.ge	.LBB2_512
// %bb.510:                             //   in Loop: Header=BB2_452 Depth=4
	cmp	x30, x1
	b.hs	.LBB2_515
// %bb.511:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[0]
	b	.LBB2_516
.LBB2_512:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x4, x27
	b.ge	.LBB2_517
.LBB2_513:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x4, x1
	b.hs	.LBB2_520
// %bb.514:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[1]
	b	.LBB2_521
.LBB2_515:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_516:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	str	s25, [x5, #16]
	cmp	x4, x27
	b.lt	.LBB2_513
.LBB2_517:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x9, x27
	b.ge	.LBB2_522
.LBB2_518:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x9, x1
	b.hs	.LBB2_523
// %bb.519:                             //   in Loop: Header=BB2_452 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[2]
	b	.LBB2_524
.LBB2_520:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_521:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	str	s25, [x5, #20]
	cmp	x9, x27
	b.lt	.LBB2_518
.LBB2_522:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x8, x27
	b.ge	.LBB2_451
	b	.LBB2_525
.LBB2_523:                              //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_524:                              //   in Loop: Header=BB2_452 Depth=4
	add	x5, x6, x25
	str	s25, [x5, #24]
	cmp	x8, x27
	b.ge	.LBB2_451
.LBB2_525:                              //   in Loop: Header=BB2_452 Depth=4
	cmp	x8, x1
	b.lo	.LBB2_449
// %bb.526:                             //   in Loop: Header=BB2_452 Depth=4
	mov	w5, #-8388608
	fmov	s24, w5
	b	.LBB2_450
.LBB2_527:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	x8, [sp, #224]                  // 8-byte Folded Reload
	sxtw	x8, w8
	add	x8, x8, #15
	and	x9, x8, #0xfffffffffffffff0
	cmp	w9, w19
	ldp	x2, x17, [sp, #328]             // 16-byte Folded Reload
	ldr	x13, [sp, #384]                 // 8-byte Folded Reload
	mov	w0, #43579
	movk	w0, #16312, lsl #16
	ldr	w11, [sp, #528]                 // 4-byte Folded Reload
	ldr	x1, [sp, #352]                  // 8-byte Folded Reload
	b.ge	.LBB2_540
// %bb.528:                             //   in Loop: Header=BB2_379 Depth=2
	sub	x8, x27, x9
	add	x10, sp, #568
	add	x9, x10, x9, lsl #2
	b	.LBB2_530
.LBB2_529:                              //   in Loop: Header=BB2_530 Depth=3
	subs	x8, x8, #1
	add	x9, x9, #4
	b.eq	.LBB2_540
.LBB2_530:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	w11, #1
	b.lt	.LBB2_529
// %bb.531:                             //   in Loop: Header=BB2_530 Depth=3
	ldr	w10, [sp, #392]                 // 4-byte Folded Reload
	tbz	w10, #0, .LBB2_533
// %bb.532:                             //   in Loop: Header=BB2_530 Depth=3
	mov	w10, #-8388608
	str	w10, [x9]
.LBB2_533:                              //   in Loop: Header=BB2_530 Depth=3
	ldr	w10, [sp, #408]                 // 4-byte Folded Reload
	tbz	w10, #0, .LBB2_535
// %bb.534:                             //   in Loop: Header=BB2_530 Depth=3
	mov	w10, #-8388608
	str	w10, [x9, #4096]
.LBB2_535:                              //   in Loop: Header=BB2_530 Depth=3
	ldr	x10, [sp, #400]                 // 8-byte Folded Reload
	cmp	x10, #2
	b.eq	.LBB2_529
// %bb.536:                             //   in Loop: Header=BB2_530 Depth=3
	ldr	w10, [sp, #288]                 // 4-byte Folded Reload
	tbz	w10, #0, .LBB2_538
// %bb.537:                             //   in Loop: Header=BB2_530 Depth=3
	mov	w10, #-8388608
	str	w10, [x9, #8192]
.LBB2_538:                              //   in Loop: Header=BB2_530 Depth=3
	ldr	w10, [sp, #296]                 // 4-byte Folded Reload
	tbz	w10, #0, .LBB2_529
// %bb.539:                             //   in Loop: Header=BB2_530 Depth=3
	mov	w10, #-8388608
	str	w10, [x9, #12288]
	b	.LBB2_529
.LBB2_540:                              //   in Loop: Header=BB2_379 Depth=2
	cmp	w11, #1
	b.lt	.LBB2_592
// %bb.541:                             //   in Loop: Header=BB2_379 Depth=2
	mov	x5, xzr
	lsl	x8, x2, #2
	str	x8, [sp, #544]                  // 8-byte Folded Spill
	ldp	x6, x8, [sp, #200]              // 16-byte Folded Reload
	ldr	x9, [sp, #504]                  // 8-byte Folded Reload
	madd	x8, x8, x1, x9
	lsl	x25, x1, #2
	lsl	x4, x8, #2
	add	x26, sp, #568
	ldr	x28, [sp, #168]                 // 8-byte Folded Reload
	b	.LBB2_544
.LBB2_542:                              //   in Loop: Header=BB2_544 Depth=3
	ldr	w8, [sp, #540]                  // 4-byte Folded Reload
	cbz	w8, .LBB2_581
.LBB2_543:                              //   in Loop: Header=BB2_544 Depth=3
	add	x5, x5, #1
	add	x28, x28, #1, lsl #12           // =4096
	add	x26, x26, #1, lsl #12           // =4096
	add	x6, x6, #1, lsl #12             // =4096
	add	x4, x4, x25
	ldr	x8, [sp, #512]                  // 8-byte Folded Reload
	cmp	x5, x8
	b.eq	.LBB2_592
.LBB2_544:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_549 Depth 4
                                        //         Child Loop BB2_552 Depth 4
                                        //         Child Loop BB2_556 Depth 4
                                        //         Child Loop BB2_559 Depth 4
                                        //         Child Loop BB2_565 Depth 4
                                        //         Child Loop BB2_569 Depth 4
                                        //         Child Loop BB2_585 Depth 4
                                        //         Child Loop BB2_588 Depth 4
                                        //         Child Loop BB2_577 Depth 4
                                        //         Child Loop BB2_580 Depth 4
	cmp	w19, #1
	b.lt	.LBB2_547
// %bb.545:                             //   in Loop: Header=BB2_544 Depth=3
	ldr	x8, [sp, #416]                  // 8-byte Folded Reload
	cmp	x8, #3
	b.hs	.LBB2_548
// %bb.546:                             //   in Loop: Header=BB2_544 Depth=3
	mov	x8, xzr
	mov	w9, #-8388608
	fmov	s1, w9
	cbnz	x17, .LBB2_551
	b	.LBB2_553
.LBB2_547:                              //   in Loop: Header=BB2_544 Depth=3
	mov	w8, #-8388608
	fmov	s1, w8
	b	.LBB2_553
.LBB2_548:                              //   in Loop: Header=BB2_544 Depth=3
	mov	x8, xzr
	mov	w9, #-8388608
	fmov	s1, w9
	mov	x9, x28
.LBB2_549:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_544 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	s0, s2, [x9, #-8]
	fcmp	s1, s0
	fcsel	s0, s0, s1, mi
	fcmp	s0, s2
	fcsel	s0, s2, s0, mi
	ldp	s1, s2, [x9], #16
	fcmp	s0, s1
	fcsel	s0, s1, s0, mi
	fcmp	s0, s2
	fcsel	s1, s2, s0, mi
	sub	x8, x8, #4
	cmp	x13, x8
	b.ne	.LBB2_549
// %bb.550:                             //   in Loop: Header=BB2_544 Depth=3
	neg	x8, x8
	cbz	x17, .LBB2_553
.LBB2_551:                              //   in Loop: Header=BB2_544 Depth=3
	add	x8, x26, x8, lsl #2
	mov	x9, x17
.LBB2_552:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_544 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	s0, [x8], #4
	fcmp	s1, s0
	fcsel	s1, s0, s1, mi
	subs	x9, x9, #1
	b.ne	.LBB2_552
.LBB2_553:                              //   in Loop: Header=BB2_544 Depth=3
	mov	w8, #2139095040
	dup	v2.4s, w8
	mov	w8, #3472
	movk	w8, #14625, lsl #16
	dup	v3.4s, w8
	mov	w8, #35379
	movk	w8, #15023, lsl #16
	dup	v4.4s, w8
	mov	w8, #38510
	movk	w8, #15389, lsl #16
	dup	v5.4s, w8
	mov	w8, #22428
	movk	w8, #15715, lsl #16
	dup	v6.4s, w8
	mov	w8, #65004
	movk	w8, #15989, lsl #16
	dup	v7.4s, w8
	mov	w8, #29208
	movk	w8, #16177, lsl #16
	dup	v16.4s, w8
	mov	w8, #-1021968384
	dup	v17.4s, w8
	cmp	w19, #4
	mov	w8, #2143289344
	dup	v18.4s, w8
	b.ge	.LBB2_555
// %bb.554:                             //   in Loop: Header=BB2_544 Depth=3
	mov	w8, wzr
	movi	d0, #0000000000000000
	b	.LBB2_557
.LBB2_555:                              //   in Loop: Header=BB2_544 Depth=3
	mov	x8, xzr
	dup	v19.4s, v1.s[0]
	movi	d0, #0000000000000000
	mov	x9, x26
.LBB2_556:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_544 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	q20, [x9]
	fsub	v20.4s, v20.4s, v19.4s
	dup	v21.4s, w0
	fmul	v20.4s, v20.4s, v21.4s
	fcmge	v21.4s, v20.4s, #0.0
	fcmlt	v22.4s, v20.4s, #0.0
	fcmeq	v23.4s, v20.4s, v2.4s
	fcmeq	v24.4s, v20.4s, v8.4s
	orr	v21.16b, v22.16b, v21.16b
	orr	v22.16b, v23.16b, v24.16b
	orn	v22.16b, v22.16b, v21.16b
	bic	v22.16b, v20.16b, v22.16b
	fcmlt	v23.4s, v22.4s, #0.0
	bsl	v23.16b, v10.16b, v9.16b
	fadd	v23.4s, v22.4s, v23.4s
	fcvtzs	v23.4s, v23.4s
	sshr	v24.4s, v23.4s, #1
	scvtf	v25.4s, v23.4s
	fsub	v22.4s, v22.4s, v25.4s
	mov	v25.16b, v4.16b
	fmla	v25.4s, v3.4s, v22.4s
	mov	v26.16b, v5.16b
	fmla	v26.4s, v22.4s, v25.4s
	mov	v25.16b, v6.16b
	fmla	v25.4s, v22.4s, v26.4s
	mov	v26.16b, v7.16b
	fmla	v26.4s, v22.4s, v25.4s
	mov	v25.16b, v16.16b
	fmla	v25.4s, v22.4s, v26.4s
	mov	v26.16b, v30.16b
	fmla	v26.4s, v22.4s, v25.4s
	shl	v22.4s, v24.4s, #23
	add	v22.4s, v22.4s, v30.4s
	fmul	v22.4s, v26.4s, v22.4s
	sub	v23.4s, v23.4s, v24.4s
	shl	v23.4s, v23.4s, #23
	add	v23.4s, v23.4s, v30.4s
	fmul	v22.4s, v22.4s, v23.4s
	fcmge	v23.4s, v20.4s, v11.4s
	bit	v22.16b, v2.16b, v23.16b
	fcmgt	v20.4s, v17.4s, v20.4s
	orn	v20.16b, v20.16b, v21.16b
	bic	v20.16b, v22.16b, v20.16b
	bic	v21.16b, v18.16b, v21.16b
	orr	v20.16b, v20.16b, v21.16b
	str	q20, [x9], #16
	add	x10, x8, #8
	add	x8, x8, #4
	mov	s21, v20.s[1]
	fadd	s0, s0, s20
	mov	s22, v20.s[2]
	fadd	s0, s21, s0
	mov	s20, v20.s[3]
	fadd	s0, s22, s0
	fadd	s0, s20, s0
	cmp	x10, x27
	b.le	.LBB2_556
.LBB2_557:                              //   in Loop: Header=BB2_544 Depth=3
	cmp	w8, w19
	b.ge	.LBB2_560
// %bb.558:                             //   in Loop: Header=BB2_544 Depth=3
	mov	w8, w8
.LBB2_559:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_544 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	lsl	x9, x8, #2
	ldr	s19, [x26, x9]
	fsub	s19, s19, s1
	fmov	s20, w0
	fmul	s19, s19, s20
	dup	v19.4s, v19.s[0]
	fcmge	v20.4s, v19.4s, #0.0
	fcmlt	v21.4s, v19.4s, #0.0
	fcmeq	v22.4s, v19.4s, v2.4s
	fcmeq	v23.4s, v19.4s, v8.4s
	orr	v20.16b, v21.16b, v20.16b
	orr	v21.16b, v22.16b, v23.16b
	orn	v21.16b, v21.16b, v20.16b
	bic	v21.16b, v19.16b, v21.16b
	fcmlt	v22.4s, v21.4s, #0.0
	bsl	v22.16b, v10.16b, v9.16b
	fadd	v22.4s, v21.4s, v22.4s
	fcvtzs	v22.4s, v22.4s
	scvtf	v23.4s, v22.4s
	fsub	v21.4s, v21.4s, v23.4s
	mov	v23.16b, v4.16b
	fmla	v23.4s, v3.4s, v21.4s
	mov	v24.16b, v5.16b
	fmla	v24.4s, v21.4s, v23.4s
	mov	v23.16b, v6.16b
	fmla	v23.4s, v21.4s, v24.4s
	mov	v24.16b, v7.16b
	fmla	v24.4s, v21.4s, v23.4s
	mov	v23.16b, v16.16b
	fmla	v23.4s, v21.4s, v24.4s
	sshr	v24.4s, v22.4s, #1
	mov	v25.16b, v30.16b
	fmla	v25.4s, v21.4s, v23.4s
	shl	v21.4s, v24.4s, #23
	fcmge	v23.4s, v19.4s, v11.4s
	add	v21.4s, v21.4s, v30.4s
	sub	v22.4s, v22.4s, v24.4s
	fmul	v21.4s, v25.4s, v21.4s
	shl	v22.4s, v22.4s, #23
	fcmgt	v19.4s, v17.4s, v19.4s
	add	v22.4s, v22.4s, v30.4s
	fmul	v21.4s, v21.4s, v22.4s
	bit	v21.16b, v2.16b, v23.16b
	orn	v19.16b, v19.16b, v20.16b
	bic	v20.16b, v18.16b, v20.16b
	bic	v19.16b, v21.16b, v19.16b
	orr	v19.16b, v19.16b, v20.16b
	fadd	s0, s0, s19
	add	x8, x8, #1
	cmp	x19, x8
	str	s19, [x26, x9]
	b.ne	.LBB2_559
.LBB2_560:                              //   in Loop: Header=BB2_544 Depth=3
	cmp	w19, #1
	b.lt	.LBB2_542
// %bb.561:                             //   in Loop: Header=BB2_544 Depth=3
	cmp	w19, #8
	b.hs	.LBB2_563
// %bb.562:                             //   in Loop: Header=BB2_544 Depth=3
	mov	x8, xzr
	b	.LBB2_569
.LBB2_563:                              //   in Loop: Header=BB2_544 Depth=3
	dup	v1.4s, v0.s[0]
	ldr	x8, [sp, #360]                  // 8-byte Folded Reload
	cbz	x8, .LBB2_566
// %bb.564:                             //   in Loop: Header=BB2_544 Depth=3
	mov	x8, xzr
	ldr	x9, [sp, #232]                  // 8-byte Folded Reload
	mov	x10, x6
.LBB2_565:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_544 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	q2, q3, [x10, #-32]
	fdiv	v2.4s, v2.4s, v1.4s
	fdiv	v3.4s, v3.4s, v1.4s
	stp	q2, q3, [x10, #-32]
	ldp	q2, q3, [x10]
	fdiv	v2.4s, v2.4s, v1.4s
	fdiv	v3.4s, v3.4s, v1.4s
	stp	q2, q3, [x10], #64
	add	x8, x8, #16
	subs	x9, x9, #2
	b.ne	.LBB2_565
.LBB2_566:                              //   in Loop: Header=BB2_544 Depth=3
	ldr	x9, [sp, #344]                  // 8-byte Folded Reload
	tbz	w9, #0, .LBB2_568
// %bb.567:                             //   in Loop: Header=BB2_544 Depth=3
	add	x9, sp, #568
	add	x9, x9, x5, lsl #12
	add	x8, x9, x8, lsl #2
	ldp	q2, q3, [x8]
	fdiv	v2.4s, v2.4s, v1.4s
	fdiv	v1.4s, v3.4s, v1.4s
	stp	q2, q1, [x8]
.LBB2_568:                              //   in Loop: Header=BB2_544 Depth=3
	ldr	x8, [sp, #368]                  // 8-byte Folded Reload
	cmp	x8, x19
	b.eq	.LBB2_570
.LBB2_569:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_544 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	lsl	x9, x8, #2
	ldr	s1, [x26, x9]
	fdiv	s1, s1, s0
	str	s1, [x26, x9]
	add	x8, x8, #1
	cmp	x19, x8
	b.ne	.LBB2_569
.LBB2_570:                              //   in Loop: Header=BB2_544 Depth=3
	ldr	w8, [sp, #540]                  // 4-byte Folded Reload
	cbnz	w8, .LBB2_543
// %bb.571:                             //   in Loop: Header=BB2_544 Depth=3
	ldr	x8, [x20]
	ldr	x9, [sp, #448]                  // 8-byte Folded Reload
	add	x9, x5, x9
	ldr	x10, [sp, #504]                 // 8-byte Folded Reload
	madd	x10, x9, x1, x10
	ldr	w9, [x20, #76]
	sxtw	x11, w9
	mul	x10, x10, x11
	cmp	w19, #8
	b.lo	.LBB2_574
// %bb.572:                             //   in Loop: Header=BB2_544 Depth=3
	add	x12, sp, #568
	add	x12, x12, x5, lsl #12
	add	x13, x12, x19, lsl #2
	add	x14, x8, x10, lsl #2
	cmp	x14, x13
	b.hs	.LBB2_582
// %bb.573:                             //   in Loop: Header=BB2_544 Depth=3
	ldr	x13, [sp, #544]                 // 8-byte Folded Reload
	madd	x13, x25, x5, x13
	add	x14, x8, x19, lsl #2
	madd	x13, x13, x11, x14
	cmp	x13, x12
	b.ls	.LBB2_582
.LBB2_574:                              //   in Loop: Header=BB2_544 Depth=3
	mov	x12, xzr
.LBB2_575:                              //   in Loop: Header=BB2_544 Depth=3
	mov	x13, x12
	cbz	x17, .LBB2_578
// %bb.576:                             //   in Loop: Header=BB2_544 Depth=3
	madd	x14, x4, x11, x8
	mov	x15, x17
	mov	x13, x12
.LBB2_577:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_544 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	lsl	x16, x13, #2
	ldr	s0, [x26, x16]
	str	s0, [x14, x16]
	add	x13, x13, #1
	subs	x15, x15, #1
	b.ne	.LBB2_577
.LBB2_578:                              //   in Loop: Header=BB2_544 Depth=3
	mvn	x12, x12
	add	x12, x12, x19
	cmp	x12, #3
	b.lo	.LBB2_590
// %bb.579:                             //   in Loop: Header=BB2_544 Depth=3
	sub	x12, x19, x13
	madd	x11, x4, x11, x8
	lsl	x13, x13, #2
.LBB2_580:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_544 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	add	x14, x26, x13
	ldr	s0, [x14]
	add	x15, x11, x13
	str	s0, [x15]
	ldr	s0, [x14, #4]
	str	s0, [x15, #4]
	ldr	s0, [x14, #8]
	str	s0, [x15, #8]
	ldr	s0, [x14, #12]
	str	s0, [x15, #12]
	subs	x12, x12, #4
	add	x13, x13, #16
	b.ne	.LBB2_580
	b	.LBB2_590
.LBB2_581:                              //   in Loop: Header=BB2_544 Depth=3
	mov	w11, wzr
	ldr	x8, [x20]
	ldr	x9, [sp, #448]                  // 8-byte Folded Reload
	add	x9, x5, x9
	ldr	x10, [sp, #504]                 // 8-byte Folded Reload
	madd	x9, x9, x1, x10
	ldrsw	x12, [x20, #76]
	mul	x10, x9, x12
	mov	w9, w12
	cmp	w11, w9
	b.ge	.LBB2_543
	b	.LBB2_591
.LBB2_582:                              //   in Loop: Header=BB2_544 Depth=3
	ldr	x12, [sp, #360]                 // 8-byte Folded Reload
	cmp	x12, #24
	madd	x12, x4, x11, x8
	b.hs	.LBB2_584
// %bb.583:                             //   in Loop: Header=BB2_544 Depth=3
	mov	x13, xzr
	b	.LBB2_586
.LBB2_584:                              //   in Loop: Header=BB2_544 Depth=3
	mov	x14, xzr
	mov	x13, xzr
	add	x15, x12, #64
	ldr	x16, [sp, #152]                 // 8-byte Folded Reload
.LBB2_585:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_544 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	add	x17, x26, x14
	ldp	q0, q1, [x17]
	add	x0, x15, x14
	stp	q0, q1, [x0, #-64]
	ldp	q0, q1, [x17, #32]
	stp	q0, q1, [x0, #-32]
	ldp	q0, q1, [x17, #64]
	stp	q0, q1, [x0]
	ldp	q0, q1, [x17, #96]
	stp	q0, q1, [x0, #32]
	add	x13, x13, #32
	subs	x16, x16, #4
	add	x14, x14, #128
	b.ne	.LBB2_585
.LBB2_586:                              //   in Loop: Header=BB2_544 Depth=3
	ldr	x14, [sp, #216]                 // 8-byte Folded Reload
	cbz	x14, .LBB2_589
// %bb.587:                             //   in Loop: Header=BB2_544 Depth=3
	lsl	x13, x13, #2
	ldr	x14, [sp, #216]                 // 8-byte Folded Reload
.LBB2_588:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_544 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	add	x15, x26, x13
	ldp	q0, q1, [x15]
	add	x15, x12, x13
	stp	q0, q1, [x15]
	subs	x14, x14, #1
	add	x13, x13, #32
	b.ne	.LBB2_588
.LBB2_589:                              //   in Loop: Header=BB2_544 Depth=3
	ldr	x12, [sp, #368]                 // 8-byte Folded Reload
	cmp	x12, x19
	ldr	x17, [sp, #336]                 // 8-byte Folded Reload
	mov	w0, #43579
	movk	w0, #16312, lsl #16
	b.ne	.LBB2_575
.LBB2_590:                              //   in Loop: Header=BB2_544 Depth=3
	mov	w11, w19
	ldr	x13, [sp, #384]                 // 8-byte Folded Reload
	cmp	w11, w9
	b.ge	.LBB2_543
.LBB2_591:                              //   in Loop: Header=BB2_544 Depth=3
	add	x10, x10, w11, uxtw
	add	x0, x8, x10, lsl #2
	mvn	w8, w11
	add	w8, w9, w8
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	str	x4, [sp, #552]                  // 8-byte Folded Spill
	mov	x22, x5
	mov	x21, x6
	bl	memset
	mov	x6, x21
	mov	w21, #8192
	mov	x5, x22
	mov	w22, #4096
	ldr	x4, [sp, #552]                  // 8-byte Folded Reload
	ldp	x2, x17, [sp, #328]             // 16-byte Folded Reload
	ldr	x1, [sp, #352]                  // 8-byte Folded Reload
	mov	w0, #43579
	movk	w0, #16312, lsl #16
	movi	v11.4s, #67, lsl #24
	movi	v10.4s, #191, lsl #24
	movi	v9.4s, #63, lsl #24
	mvni	v8.4s, #127, msl #16
	ldp	q31, q29, [sp, #240]            // 32-byte Folded Reload
	ldr	x13, [sp, #384]                 // 8-byte Folded Reload
	ldr	q30, [sp, #304]                 // 16-byte Folded Reload
	b	.LBB2_543
.LBB2_592:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	w8, [sp, #176]                  // 4-byte Folded Reload
	tbnz	w8, #0, .LBB2_377
// %bb.593:                             //   in Loop: Header=BB2_379 Depth=2
	ldr	x0, [sp, #504]                  // 8-byte Folded Reload
	ldr	w8, [sp, #120]                  // 4-byte Folded Reload
	tbnz	w8, #0, .LBB2_378
// %bb.594:                             //   in Loop: Header=BB2_379 Depth=2
	mov	x8, xzr
	ldr	w14, [x20, #72]
	add	w9, w0, #1
	add	x10, sp, #568
	ldr	x11, [sp, #168]                 // 8-byte Folded Reload
	ldr	x15, [sp, #192]                 // 8-byte Folded Reload
                                        // kill: def $w15 killed $w15 killed $x15 def $x15
	ldr	w13, [sp, #184]                 // 4-byte Folded Reload
	mov	w12, w19
	cbnz	w13, .LBB2_596
	b	.LBB2_602
.LBB2_595:                              //   in Loop: Header=BB2_379 Depth=2
	add	x8, x8, #1
	ldr	w15, [x20, #44]
	add	x10, x10, #1, lsl #12           // =4096
	add	x11, x11, #1, lsl #12           // =4096
	ldr	w13, [x20, #100]
	mov	w12, w19
	cbz	w13, .LBB2_602
.LBB2_596:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	w16, [x20, #52]
	add	w13, w9, w16
	cmp	w13, w19
	mov	w12, w19
	b.ge	.LBB2_602
// %bb.597:                             //   in Loop: Header=BB2_379 Depth=2
	ldr	w12, [sp, #280]                 // 4-byte Folded Reload
	add	w12, w16, w12
	sxtw	x12, w12
.LBB2_598:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldr	s0, [x10, x12, lsl #2]
	fcmp	s0, #0.0
	b.ne	.LBB2_601
// %bb.599:                             //   in Loop: Header=BB2_598 Depth=3
	add	x12, x12, #1
	cmp	x12, x27
	b.lt	.LBB2_598
// %bb.600:                             //   in Loop: Header=BB2_379 Depth=2
	mov	w12, w13
	b	.LBB2_602
.LBB2_601:                              //   in Loop: Header=BB2_379 Depth=2
	mov	w12, w19
	cmp	w14, #1
	b.ge	.LBB2_603
	b	.LBB2_615
.LBB2_602:                              //   in Loop: Header=BB2_379 Depth=2
	cmp	w14, #1
	b.lt	.LBB2_615
.LBB2_603:                              //   in Loop: Header=BB2_379 Depth=2
	mov	x13, xzr
	ldr	x16, [x20]
	ldr	x17, [sp, #448]                 // 8-byte Folded Reload
	add	x17, x8, x17
	sxtw	x15, w15
	madd	x15, x17, x15, x0
	sxtw	x14, w14
	mov	w17, w12
	mul	x14, x15, x14
	add	x14, x16, x14, lsl #2
	sub	x15, x17, #1
	and	x16, x17, #0x3
	and	x17, x17, #0xfffffffc
	neg	x17, x17
	b	.LBB2_606
.LBB2_604:                              //   in Loop: Header=BB2_606 Depth=3
	movi	v0.2d, #0000000000000000
.LBB2_605:                              //   in Loop: Header=BB2_606 Depth=3
	lsl	x0, x13, #2
	add	x13, x13, #4
	str	q0, [x14, x0]
	ldrsw	x0, [x20, #72]
	cmp	x13, x0
	b.ge	.LBB2_614
.LBB2_606:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_610 Depth 4
                                        //         Child Loop BB2_613 Depth 4
	cmp	w12, #1
	b.lt	.LBB2_604
// %bb.607:                             //   in Loop: Header=BB2_606 Depth=3
	ldr	x1, [x20, #24]
	ldrsw	x2, [x20, #60]
	cmp	x15, #3
	lsl	x0, x2, #2
	b.hs	.LBB2_609
// %bb.608:                             //   in Loop: Header=BB2_606 Depth=3
	mov	x4, xzr
	movi	v0.2d, #0000000000000000
	cbnz	x16, .LBB2_612
	b	.LBB2_605
.LBB2_609:                              //   in Loop: Header=BB2_606 Depth=3
	mov	x3, xzr
	lsl	x4, x2, #3
	add	x5, x1, x13, lsl #2
	lsl	x6, x2, #4
	add	x7, x2, x2, lsl #1
	lsl	x7, x7, #2
	movi	v0.2d, #0000000000000000
	mov	x25, x11
.LBB2_610:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_606 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	q1, [x5]
	ldp	s2, s3, [x25, #-8]
	fmla	v0.4s, v1.4s, v2.s[0]
	ldr	q1, [x5, x0]
	fmla	v0.4s, v1.4s, v3.s[0]
	ldr	q1, [x5, x4]
	add	x26, x25, #16
	ld1r	{ v2.4s }, [x25], #4
	fmla	v0.4s, v1.4s, v2.4s
	ldr	q1, [x5, x7]
	ldr	s2, [x25]
	fmla	v0.4s, v1.4s, v2.s[0]
	add	x5, x5, x6
	sub	x3, x3, #4
	cmp	x17, x3
	mov	x25, x26
	b.ne	.LBB2_610
// %bb.611:                             //   in Loop: Header=BB2_606 Depth=3
	neg	x4, x3
	cbz	x16, .LBB2_605
.LBB2_612:                              //   in Loop: Header=BB2_606 Depth=3
	lsl	x3, x4, #2
	madd	x2, x4, x2, x13
	add	x1, x1, x2, lsl #2
	mov	x2, x16
.LBB2_613:                              //   Parent Loop BB2_375 Depth=1
                                        //     Parent Loop BB2_379 Depth=2
                                        //       Parent Loop BB2_606 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	q1, [x1]
	ldr	s2, [x10, x3]
	fmla	v0.4s, v1.4s, v2.s[0]
	add	x3, x3, #4
	add	x1, x1, x0
	subs	x2, x2, #1
	b.ne	.LBB2_613
	b	.LBB2_605
.LBB2_614:                              //   in Loop: Header=BB2_379 Depth=2
	mov	w14, w0
	ldr	x0, [sp, #504]                  // 8-byte Folded Reload
.LBB2_615:                              //   in Loop: Header=BB2_379 Depth=2
	ldr	x12, [sp, #376]                 // 8-byte Folded Reload
	cmp	x8, x12
	b.ne	.LBB2_595
	b	.LBB2_378
.LBB2_616:                              //   in Loop: Header=BB2_375 Depth=1
	ldr	x11, [sp, #80]                  // 8-byte Folded Reload
.LBB2_617:                              //   in Loop: Header=BB2_375 Depth=1
	ldr	x8, [sp, #72]                   // 8-byte Folded Reload
	add	x11, x11, x8
	ldr	x8, [sp, #64]                   // 8-byte Folded Reload
	cmp	x11, x8
	b.ge	.LBB2_619
// %bb.618:                             //   in Loop: Header=BB2_375 Depth=1
	ldr	w8, [x20, #40]
	ldr	w9, [sp, #88]                   // 4-byte Folded Reload
	ldr	w10, [sp, #60]                  // 4-byte Folded Reload
	sub	w9, w9, w10
	str	w9, [sp, #88]                   // 4-byte Folded Spill
	ldr	x9, [sp, #208]                  // 8-byte Folded Reload
	add	w9, w9, w10
	b	.LBB2_375
.LBB2_619:
	add	sp, sp, #4, lsl #12             // =16384
	add	sp, sp, #576
	ldp	x20, x19, [sp, #112]            // 16-byte Folded Reload
	ldp	x22, x21, [sp, #96]             // 16-byte Folded Reload
	ldp	x24, x23, [sp, #80]             // 16-byte Folded Reload
	ldp	x26, x25, [sp, #64]             // 16-byte Folded Reload
	ldp	x28, x27, [sp, #48]             // 16-byte Folded Reload
	ldp	x29, x30, [sp, #32]             // 16-byte Folded Reload
	ldp	d9, d8, [sp, #16]               // 16-byte Folded Reload
	ldp	d11, d10, [sp], #128            // 16-byte Folded Reload
	ret
.Lfunc_end2:
	.size	mla_qk_softmax_part, .Lfunc_end2-mla_qk_softmax_part
	.cfi_endproc
                                        // -- End function
	.p2align	4                               // -- Begin function mla_qk_softmax_worker
	.type	mla_qk_softmax_worker,@function
mla_qk_softmax_worker:                  // @mla_qk_softmax_worker
	.cfi_startproc
// %bb.0:
	cmp	w2, #3
	b.hi	.LBB3_2
// %bb.1:
	stp	x29, x30, [sp, #-32]!           // 16-byte Folded Spill
	stp	x20, x19, [sp, #16]             // 16-byte Folded Spill
	mov	x29, sp
	.cfi_def_cfa w29, 32
	.cfi_offset w19, -8
	.cfi_offset w20, -16
	.cfi_offset w30, -24
	.cfi_offset w29, -32
	mov	w19, w2
	ldr	x20, [x0]
	ldr	w3, [x20, #104]
	mov	x0, x20
	mov	w1, w2
	mov	w2, #4
	bl	mla_qk_softmax_part
	add	x8, x20, w19, uxtw #2
	mov	w9, #1
	str	w9, [x8, #84]
	ldp	x20, x19, [sp, #16]             // 16-byte Folded Reload
	ldp	x29, x30, [sp], #32             // 16-byte Folded Reload
.LBB3_2:
	ret
.Lfunc_end3:
	.size	mla_qk_softmax_worker, .Lfunc_end3-mla_qk_softmax_worker
	.cfi_endproc
                                        // -- End function
	.p2align	4                               // -- Begin function mla_pv_row2x2
	.type	mla_pv_row2x2,@function
mla_pv_row2x2:                          // @mla_pv_row2x2
	.cfi_startproc
// %bb.0:
	sub	sp, sp, #176
	stp	x29, x30, [sp, #80]             // 16-byte Folded Spill
	stp	x28, x27, [sp, #96]             // 16-byte Folded Spill
	stp	x26, x25, [sp, #112]            // 16-byte Folded Spill
	stp	x24, x23, [sp, #128]            // 16-byte Folded Spill
	stp	x22, x21, [sp, #144]            // 16-byte Folded Spill
	stp	x20, x19, [sp, #160]            // 16-byte Folded Spill
	.cfi_def_cfa_offset 176
	.cfi_offset w19, -8
	.cfi_offset w20, -16
	.cfi_offset w21, -24
	.cfi_offset w22, -32
	.cfi_offset w23, -40
	.cfi_offset w24, -48
	.cfi_offset w25, -56
	.cfi_offset w26, -64
	.cfi_offset w27, -72
	.cfi_offset w28, -80
	.cfi_offset w30, -88
	.cfi_offset w29, -96
	ldpsw	x8, x11, [x0, #48]
	add	x8, x8, x11
	ldr	w12, [x0, #100]
	mov	w9, w8
	mov	w10, w8
	cbz	w12, .LBB4_14
// %bb.1:
	ldr	w9, [sp, #184]
	add	w10, w11, w9
	add	w11, w10, #1
	cmp	w11, w8
	mov	w9, w8
	b.ge	.LBB4_8
// %bb.2:
	sxtw	x9, w11
.LBB4_3:                                // =>This Inner Loop Header: Depth=1
	ldr	s0, [x1, x9, lsl #2]
	fcmp	s0, #0.0
	b.ne	.LBB4_7
// %bb.4:                               //   in Loop: Header=BB4_3 Depth=1
	ldr	s0, [x2, x9, lsl #2]
	fcmp	s0, #0.0
	b.ne	.LBB4_7
// %bb.5:                               //   in Loop: Header=BB4_3 Depth=1
	add	x9, x9, #1
	cmp	x9, x8
	b.lt	.LBB4_3
// %bb.6:
	mov	w9, w11
	b	.LBB4_8
.LBB4_7:
	mov	w9, w8
.LBB4_8:
	add	w10, w10, #2
	cmp	w10, w8
	b.ge	.LBB4_13
// %bb.9:
	sxtw	x11, w10
	mov	w12, w8
	sxtw	x12, w12
.LBB4_10:                               // =>This Inner Loop Header: Depth=1
	ldr	s0, [x3, x11, lsl #2]
	fcmp	s0, #0.0
	b.ne	.LBB4_13
// %bb.11:                              //   in Loop: Header=BB4_10 Depth=1
	ldr	s0, [x4, x11, lsl #2]
	fcmp	s0, #0.0
	b.ne	.LBB4_13
// %bb.12:                              //   in Loop: Header=BB4_10 Depth=1
	add	x11, x11, #1
	cmp	x11, x12
	b.lt	.LBB4_10
	b	.LBB4_14
.LBB4_13:
	mov	w10, w8
.LBB4_14:
	cmp	w9, w10
	csel	w11, w9, w10, lt
	ldr	w12, [x0, #72]
	cmp	w12, #1
	b.lt	.LBB4_77
// %bb.15:
	mov	x12, xzr
	cmp	w11, #0
	ldr	x13, [sp, #176]
	sxtw	x14, w9
	csel	w15, w11, wzr, gt
	mov	w16, w8
	sxtw	x16, w16
	mov	w17, w10
	sxtw	x17, w17
	mov	w20, w9
	sub	x19, x20, x15
	str	x19, [sp, #40]                  // 8-byte Folded Spill
	mvn	x19, x15
	str	x19, [sp, #32]                  // 8-byte Folded Spill
	cmp	w9, #0
	csel	w19, w9, wzr, gt
	sub	w21, w10, w19
	add	w19, w19, #1
	stp	w19, w21, [sp, #24]             // 8-byte Folded Spill
	add	x19, x15, #1
	stp	x19, x20, [sp]                  // 16-byte Folded Spill
	neg	x19, x20
	str	x19, [sp, #16]                  // 8-byte Folded Spill
	and	x19, x11, #0xfffffffe
	neg	x26, x19
	add	x19, x1, #4
	str	x19, [sp, #72]                  // 8-byte Folded Spill
	add	x19, x2, #4
	str	x19, [sp, #64]                  // 8-byte Folded Spill
	add	x19, x4, #4
	str	x19, [sp, #56]                  // 8-byte Folded Spill
	add	x19, x3, #4
	str	x19, [sp, #48]                  // 8-byte Folded Spill
	mov	w24, #-2147483648
	mov	w29, #2139095040
	b	.LBB4_17
.LBB4_16:                               //   in Loop: Header=BB4_17 Depth=1
	lsl	x19, x12, #2
	add	x12, x12, #4
	str	q0, [x5, x19]
	str	q3, [x6, x19]
	str	q2, [x7, x19]
	str	q1, [x13, x19]
	ldrsw	x19, [x0, #72]
	cmp	x12, x19
	b.ge	.LBB4_77
.LBB4_17:                               // =>This Loop Header: Depth=1
                                        //     Child Loop BB4_22 Depth 2
                                        //     Child Loop BB4_31 Depth 2
                                        //     Child Loop BB4_38 Depth 2
                                        //     Child Loop BB4_57 Depth 2
                                        //     Child Loop BB4_76 Depth 2
	cmp	w11, #1
	b.lt	.LBB4_20
// %bb.18:                              //   in Loop: Header=BB4_17 Depth=1
	ldr	x19, [x0, #24]
	ldrsw	x21, [x0, #60]
	add	x19, x19, x12, lsl #2
	cmp	w11, #1
	b.ne	.LBB4_21
// %bb.19:                              //   in Loop: Header=BB4_17 Depth=1
	mov	x22, xzr
	movi	v0.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	mov	w20, w11
	tbnz	w11, #0, .LBB4_24
	b	.LBB4_25
.LBB4_20:                               //   in Loop: Header=BB4_17 Depth=1
	mov	w20, wzr
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	b	.LBB4_25
.LBB4_21:                               //   in Loop: Header=BB4_17 Depth=1
	mov	x22, xzr
	lsl	x23, x21, #2
	lsl	x25, x21, #3
	movi	v0.2d, #0000000000000000
	ldp	x30, x29, [sp, #48]             // 16-byte Folded Reload
	ldp	x28, x27, [sp, #64]             // 16-byte Folded Reload
	movi	v3.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	mov	x20, x19
	movi	v1.2d, #0000000000000000
.LBB4_22:                               //   Parent Loop BB4_17 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	q4, [x20]
	ldur	s5, [x27, #-4]
	fmla	v0.4s, v4.4s, v5.s[0]
	ldur	s5, [x28, #-4]
	fmla	v3.4s, v4.4s, v5.s[0]
	ldur	s5, [x30, #-4]
	fmla	v2.4s, v4.4s, v5.s[0]
	ldur	s5, [x29, #-4]
	fmla	v1.4s, v4.4s, v5.s[0]
	ldr	q4, [x20, x23]
	ldr	s5, [x27], #8
	fmla	v0.4s, v4.4s, v5.s[0]
	ldr	s5, [x28], #8
	fmla	v3.4s, v4.4s, v5.s[0]
	ldr	s5, [x30], #8
	fmla	v2.4s, v4.4s, v5.s[0]
	ldr	s5, [x29], #8
	add	x20, x20, x25
	sub	x22, x22, #2
	fmla	v1.4s, v4.4s, v5.s[0]
	cmp	x26, x22
	b.ne	.LBB4_22
// %bb.23:                              //   in Loop: Header=BB4_17 Depth=1
	neg	x22, x22
	mov	w29, #2139095040
	mov	w20, w11
	tbz	w11, #0, .LBB4_25
.LBB4_24:                               //   in Loop: Header=BB4_17 Depth=1
	mul	x20, x22, x21
	lsl	x20, x20, #2
	ldr	q4, [x19, x20]
	lsl	x19, x22, #2
	ldr	s5, [x1, x19]
	fmla	v0.4s, v4.4s, v5.s[0]
	ldr	s5, [x2, x19]
	fmla	v3.4s, v4.4s, v5.s[0]
	ldr	s5, [x3, x19]
	fmla	v2.4s, v4.4s, v5.s[0]
	ldr	s5, [x4, x19]
	fmla	v1.4s, v4.4s, v5.s[0]
	mov	w20, w11
.LBB4_25:                               //   in Loop: Header=BB4_17 Depth=1
	cmp	w20, w9
	b.ge	.LBB4_33
// %bb.26:                              //   in Loop: Header=BB4_17 Depth=1
	ldr	x21, [x0, #24]
	ldrsw	x23, [x0, #60]
	ldr	x19, [sp, #40]                  // 8-byte Folded Reload
	tbnz	w19, #0, .LBB4_28
// %bb.27:                              //   in Loop: Header=BB4_17 Depth=1
	mov	x19, x15
	b	.LBB4_29
.LBB4_28:                               //   in Loop: Header=BB4_17 Depth=1
	add	x19, x21, x12, lsl #2
	mul	x20, x15, x23
	lsl	x20, x20, #2
	ldr	q4, [x19, x20]
	lsl	x19, x15, #2
	ldr	s5, [x1, x19]
	fmla	v0.4s, v4.4s, v5.s[0]
	ldr	s5, [x2, x19]
	fmla	v3.4s, v4.4s, v5.s[0]
	ldr	x19, [sp]                       // 8-byte Folded Reload
.LBB4_29:                               //   in Loop: Header=BB4_17 Depth=1
	ldr	x20, [sp, #32]                  // 8-byte Folded Reload
	ldr	x22, [sp, #16]                  // 8-byte Folded Reload
	cmp	x20, x22
	mov	w20, w9
	b.eq	.LBB4_33
// %bb.30:                              //   in Loop: Header=BB4_17 Depth=1
	madd	x22, x23, x19, x23
	lsl	x27, x19, #2
	ldr	x20, [sp, #8]                   // 8-byte Folded Reload
	sub	x19, x20, x19
	add	x20, x21, x12, lsl #2
	lsl	x21, x23, #3
	lsl	x22, x22, #2
	mul	x23, x27, x23
	ldp	x25, x28, [sp, #64]             // 16-byte Folded Reload
	add	x25, x25, x27
	add	x27, x28, x27
.LBB4_31:                               //   Parent Loop BB4_17 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	q4, [x20, x23]
	ldur	s5, [x27, #-4]
	fmla	v0.4s, v4.4s, v5.s[0]
	ldur	s5, [x25, #-4]
	ldr	q6, [x20, x22]
	fmla	v3.4s, v4.4s, v5.s[0]
	ldr	s4, [x27], #8
	fmla	v0.4s, v6.4s, v4.s[0]
	ldr	s4, [x25], #8
	subs	x19, x19, #2
	add	x20, x20, x21
	fmla	v3.4s, v6.4s, v4.s[0]
	b.ne	.LBB4_31
// %bb.32:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w20, w9
.LBB4_33:                               //   in Loop: Header=BB4_17 Depth=1
	cmp	w20, w10
	b.ge	.LBB4_39
// %bb.34:                              //   in Loop: Header=BB4_17 Depth=1
	ldr	x19, [x0, #24]
	mov	w20, w20
	ldrsw	x25, [x0, #60]
	ldr	w21, [sp, #28]                  // 4-byte Folded Reload
	tbz	w21, #0, .LBB4_36
// %bb.35:                              //   in Loop: Header=BB4_17 Depth=1
	add	x21, x19, x12, lsl #2
	mul	x22, x20, x25
	lsl	x22, x22, #2
	ldr	q4, [x21, x22]
	lsl	x21, x20, #2
	ldr	s5, [x3, x21]
	fmla	v2.4s, v4.4s, v5.s[0]
	ldr	s5, [x4, x21]
	fmla	v1.4s, v4.4s, v5.s[0]
	add	x20, x20, #1
.LBB4_36:                               //   in Loop: Header=BB4_17 Depth=1
	ldr	w21, [sp, #24]                  // 4-byte Folded Reload
	cmp	w10, w21
	b.eq	.LBB4_39
// %bb.37:                              //   in Loop: Header=BB4_17 Depth=1
	madd	x22, x25, x20, x25
	lsl	x27, x20, #2
	add	x19, x19, x12, lsl #2
	lsl	x21, x25, #3
	lsl	x22, x22, #2
	ldp	x23, x28, [sp, #48]             // 16-byte Folded Reload
	add	x23, x23, x27
	mul	x25, x27, x25
	add	x27, x28, x27
.LBB4_38:                               //   Parent Loop BB4_17 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	q4, [x19, x25]
	ldur	s5, [x23, #-4]
	fmla	v2.4s, v4.4s, v5.s[0]
	ldur	s5, [x27, #-4]
	fmla	v1.4s, v4.4s, v5.s[0]
	ldr	q4, [x19, x22]
	ldr	s5, [x23], #8
	fmla	v2.4s, v4.4s, v5.s[0]
	ldr	s5, [x27], #8
	add	w20, w20, #2
	fmla	v1.4s, v4.4s, v5.s[0]
	add	x19, x19, x21
	cmp	w10, w20
	b.gt	.LBB4_38
.LBB4_39:                               //   in Loop: Header=BB4_17 Depth=1
	cmp	w9, w8
	b.ge	.LBB4_58
// %bb.40:                              //   in Loop: Header=BB4_17 Depth=1
	fmov	w19, s0
	cmp	w19, w24
	b.eq	.LBB4_56
// %bb.41:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_56
// %bb.42:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w19, v0.s[1]
	cmp	w19, w24
	b.eq	.LBB4_56
// %bb.43:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_56
// %bb.44:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w19, v0.s[2]
	cmp	w19, w24
	b.eq	.LBB4_56
// %bb.45:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_56
// %bb.46:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w19, v0.s[3]
	cmp	w19, w24
	b.eq	.LBB4_56
// %bb.47:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_56
// %bb.48:                              //   in Loop: Header=BB4_17 Depth=1
	fmov	w19, s3
	cmp	w19, w24
	b.eq	.LBB4_56
// %bb.49:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_56
// %bb.50:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w19, v3.s[1]
	cmp	w19, w24
	b.eq	.LBB4_56
// %bb.51:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_56
// %bb.52:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w19, v3.s[2]
	cmp	w19, w24
	b.eq	.LBB4_56
// %bb.53:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_56
// %bb.54:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w19, v3.s[3]
	cmp	w19, w24
	b.eq	.LBB4_56
// %bb.55:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.ne	.LBB4_58
.LBB4_56:                               //   in Loop: Header=BB4_17 Depth=1
	ldr	x19, [x0, #24]
	ldrsw	x20, [x0, #60]
	madd	x21, x14, x20, x12
	add	x19, x19, x21, lsl #2
	lsl	x20, x20, #2
	mov	x21, x14
.LBB4_57:                               //   Parent Loop BB4_17 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	q4, [x19]
	lsl	x22, x21, #2
	ldr	s5, [x1, x22]
	fmla	v0.4s, v4.4s, v5.s[0]
	ldr	s5, [x2, x22]
	fmla	v3.4s, v4.4s, v5.s[0]
	add	x21, x21, #1
	add	x19, x19, x20
	cmp	x21, x16
	b.lt	.LBB4_57
.LBB4_58:                               //   in Loop: Header=BB4_17 Depth=1
	cmp	w10, w8
	b.ge	.LBB4_16
// %bb.59:                              //   in Loop: Header=BB4_17 Depth=1
	fmov	w19, s2
	cmp	w19, w24
	b.eq	.LBB4_75
// %bb.60:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_75
// %bb.61:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w19, v2.s[1]
	cmp	w19, w24
	b.eq	.LBB4_75
// %bb.62:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_75
// %bb.63:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w19, v2.s[2]
	cmp	w19, w24
	b.eq	.LBB4_75
// %bb.64:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_75
// %bb.65:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w19, v2.s[3]
	cmp	w19, w24
	b.eq	.LBB4_75
// %bb.66:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_75
// %bb.67:                              //   in Loop: Header=BB4_17 Depth=1
	fmov	w19, s1
	cmp	w19, w24
	b.eq	.LBB4_75
// %bb.68:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_75
// %bb.69:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w19, v1.s[1]
	cmp	w19, w24
	b.eq	.LBB4_75
// %bb.70:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_75
// %bb.71:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w19, v1.s[2]
	cmp	w19, w24
	b.eq	.LBB4_75
// %bb.72:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.eq	.LBB4_75
// %bb.73:                              //   in Loop: Header=BB4_17 Depth=1
	mov	w19, v1.s[3]
	cmp	w19, w24
	b.eq	.LBB4_75
// %bb.74:                              //   in Loop: Header=BB4_17 Depth=1
	and	w19, w19, #0x7f800000
	cmp	w19, w29
	b.ne	.LBB4_16
.LBB4_75:                               //   in Loop: Header=BB4_17 Depth=1
	ldr	x19, [x0, #24]
	ldrsw	x20, [x0, #60]
	madd	x21, x17, x20, x12
	add	x19, x19, x21, lsl #2
	lsl	x20, x20, #2
	mov	x21, x17
.LBB4_76:                               //   Parent Loop BB4_17 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	q4, [x19]
	lsl	x22, x21, #2
	ldr	s5, [x3, x22]
	fmla	v2.4s, v4.4s, v5.s[0]
	ldr	s5, [x4, x22]
	fmla	v1.4s, v4.4s, v5.s[0]
	add	x21, x21, #1
	add	x19, x19, x20
	cmp	x21, x16
	b.lt	.LBB4_76
	b	.LBB4_16
.LBB4_77:
	ldp	x20, x19, [sp, #160]            // 16-byte Folded Reload
	ldp	x22, x21, [sp, #144]            // 16-byte Folded Reload
	ldp	x24, x23, [sp, #128]            // 16-byte Folded Reload
	ldp	x26, x25, [sp, #112]            // 16-byte Folded Reload
	ldp	x28, x27, [sp, #96]             // 16-byte Folded Reload
	ldp	x29, x30, [sp, #80]             // 16-byte Folded Reload
	add	sp, sp, #176
	ret
.Lfunc_end4:
	.size	mla_pv_row2x2, .Lfunc_end4-mla_pv_row2x2
	.cfi_endproc
                                        // -- End function
	.p2align	4                               // -- Begin function mla_pv_row4
	.type	mla_pv_row4,@function
mla_pv_row4:                            // @mla_pv_row4
	.cfi_startproc
// %bb.0:
	sub	sp, sp, #160
	stp	x29, x30, [sp, #64]             // 16-byte Folded Spill
	stp	x28, x27, [sp, #80]             // 16-byte Folded Spill
	stp	x26, x25, [sp, #96]             // 16-byte Folded Spill
	stp	x24, x23, [sp, #112]            // 16-byte Folded Spill
	stp	x22, x21, [sp, #128]            // 16-byte Folded Spill
	stp	x20, x19, [sp, #144]            // 16-byte Folded Spill
	.cfi_def_cfa_offset 160
	.cfi_offset w19, -8
	.cfi_offset w20, -16
	.cfi_offset w21, -24
	.cfi_offset w22, -32
	.cfi_offset w23, -40
	.cfi_offset w24, -48
	.cfi_offset w25, -56
	.cfi_offset w26, -64
	.cfi_offset w27, -72
	.cfi_offset w28, -80
	.cfi_offset w30, -88
	.cfi_offset w29, -96
	ldp	w8, w9, [x0, #48]
	add	w8, w8, w9
	ldr	w10, [x0, #100]
	cbz	w10, .LBB5_8
// %bb.1:
	ldr	w10, [sp, #168]
	add	w9, w10, w9
	add	w9, w9, #1
	cmp	w9, w8
	b.ge	.LBB5_8
// %bb.2:
	sxtw	x10, w9
	sxtw	x11, w8
.LBB5_3:                                // =>This Inner Loop Header: Depth=1
	ldr	s0, [x1, x10, lsl #2]
	fcmp	s0, #0.0
	b.ne	.LBB5_8
// %bb.4:                               //   in Loop: Header=BB5_3 Depth=1
	ldr	s0, [x2, x10, lsl #2]
	fcmp	s0, #0.0
	b.ne	.LBB5_8
// %bb.5:                               //   in Loop: Header=BB5_3 Depth=1
	ldr	s0, [x3, x10, lsl #2]
	fcmp	s0, #0.0
	b.ne	.LBB5_8
// %bb.6:                               //   in Loop: Header=BB5_3 Depth=1
	ldr	s0, [x4, x10, lsl #2]
	fcmp	s0, #0.0
	b.ne	.LBB5_8
// %bb.7:                               //   in Loop: Header=BB5_3 Depth=1
	add	x10, x10, #1
	cmp	x10, x11
	b.lt	.LBB5_3
	b	.LBB5_9
.LBB5_8:
	mov	w9, w8
.LBB5_9:
	ldr	w10, [x0, #72]
	cmp	w10, #1
	b.lt	.LBB5_59
// %bb.10:
	mov	x10, xzr
	mov	w13, w9
	ldr	x11, [sp, #160]
	mov	w12, w9
	sxtw	x13, w13
	mov	w14, w8
	sxtw	x14, w14
	sub	x15, x14, x13
	str	x15, [sp, #32]                  // 8-byte Folded Spill
	mvn	x15, x13
	str	x15, [sp, #24]                  // 8-byte Folded Spill
	add	x15, x13, #1
	stp	x15, x14, [sp]                  // 16-byte Folded Spill
	neg	x14, x14
	str	x14, [sp, #16]                  // 8-byte Folded Spill
	and	x14, x12, #0xfffffffe
	neg	x20, x14
	add	x14, x1, #4
	str	x14, [sp, #56]                  // 8-byte Folded Spill
	add	x14, x2, #4
	str	x14, [sp, #48]                  // 8-byte Folded Spill
	add	x14, x4, #4
	str	x14, [sp, #40]                  // 8-byte Folded Spill
	add	x14, x3, #4
	b	.LBB5_12
.LBB5_11:                               //   in Loop: Header=BB5_12 Depth=1
	lsl	x15, x10, #2
	add	x10, x10, #4
	str	q0, [x5, x15]
	str	q3, [x6, x15]
	str	q2, [x7, x15]
	str	q1, [x11, x15]
	ldrsw	x15, [x0, #72]
	cmp	x10, x15
	b.ge	.LBB5_59
.LBB5_12:                               // =>This Loop Header: Depth=1
                                        //     Child Loop BB5_17 Depth 2
                                        //     Child Loop BB5_58 Depth 2
	cmp	w9, #1
	b.lt	.LBB5_15
// %bb.13:                              //   in Loop: Header=BB5_12 Depth=1
	ldr	x15, [x0, #24]
	ldrsw	x28, [x0, #60]
	add	x27, x15, x10, lsl #2
	cmp	w9, #1
	b.ne	.LBB5_16
// %bb.14:                              //   in Loop: Header=BB5_12 Depth=1
	mov	x15, xzr
	movi	v0.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	tbnz	w12, #0, .LBB5_19
	b	.LBB5_20
.LBB5_15:                               //   in Loop: Header=BB5_12 Depth=1
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	b	.LBB5_20
.LBB5_16:                               //   in Loop: Header=BB5_12 Depth=1
	mov	x29, xzr
	lsl	x30, x28, #2
	lsl	x15, x28, #3
	movi	v0.2d, #0000000000000000
	mov	x17, x14
	ldp	x21, x22, [sp, #40]             // 16-byte Folded Reload
	movi	v3.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	ldr	x24, [sp, #56]                  // 8-byte Folded Reload
	mov	x26, x27
	movi	v1.2d, #0000000000000000
.LBB5_17:                               //   Parent Loop BB5_12 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	q4, [x26]
	ldur	s5, [x24, #-4]
	fmla	v0.4s, v4.4s, v5.s[0]
	ldur	s5, [x22, #-4]
	fmla	v3.4s, v4.4s, v5.s[0]
	ldur	s5, [x17, #-4]
	fmla	v2.4s, v4.4s, v5.s[0]
	ldur	s5, [x21, #-4]
	fmla	v1.4s, v4.4s, v5.s[0]
	ldr	q4, [x26, x30]
	ldr	s5, [x24], #8
	fmla	v0.4s, v4.4s, v5.s[0]
	ldr	s5, [x22], #8
	fmla	v3.4s, v4.4s, v5.s[0]
	ldr	s5, [x17], #8
	fmla	v2.4s, v4.4s, v5.s[0]
	ldr	s5, [x21], #8
	add	x26, x26, x15
	sub	x29, x29, #2
	fmla	v1.4s, v4.4s, v5.s[0]
	cmp	x20, x29
	b.ne	.LBB5_17
// %bb.18:                              //   in Loop: Header=BB5_12 Depth=1
	neg	x15, x29
	tbz	w12, #0, .LBB5_20
.LBB5_19:                               //   in Loop: Header=BB5_12 Depth=1
	mul	x17, x15, x28
	lsl	x17, x17, #2
	ldr	q4, [x27, x17]
	lsl	x15, x15, #2
	ldr	s5, [x1, x15]
	fmla	v0.4s, v4.4s, v5.s[0]
	ldr	s5, [x2, x15]
	fmla	v3.4s, v4.4s, v5.s[0]
	ldr	s5, [x3, x15]
	fmla	v2.4s, v4.4s, v5.s[0]
	ldr	s5, [x4, x15]
	fmla	v1.4s, v4.4s, v5.s[0]
.LBB5_20:                               //   in Loop: Header=BB5_12 Depth=1
	cmp	w9, w8
	b.ge	.LBB5_11
// %bb.21:                              //   in Loop: Header=BB5_12 Depth=1
	fmov	w15, s0
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.22:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.23:                              //   in Loop: Header=BB5_12 Depth=1
	mov	w15, v0.s[1]
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.24:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.25:                              //   in Loop: Header=BB5_12 Depth=1
	mov	w15, v0.s[2]
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.26:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.27:                              //   in Loop: Header=BB5_12 Depth=1
	mov	w15, v0.s[3]
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.28:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.29:                              //   in Loop: Header=BB5_12 Depth=1
	fmov	w15, s3
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.30:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.31:                              //   in Loop: Header=BB5_12 Depth=1
	mov	w15, v3.s[1]
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.32:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.33:                              //   in Loop: Header=BB5_12 Depth=1
	mov	w15, v3.s[2]
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.34:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.35:                              //   in Loop: Header=BB5_12 Depth=1
	mov	w15, v3.s[3]
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.36:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.37:                              //   in Loop: Header=BB5_12 Depth=1
	fmov	w15, s2
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.38:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.39:                              //   in Loop: Header=BB5_12 Depth=1
	mov	w15, v2.s[1]
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.40:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.41:                              //   in Loop: Header=BB5_12 Depth=1
	mov	w15, v2.s[2]
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.42:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.43:                              //   in Loop: Header=BB5_12 Depth=1
	mov	w15, v2.s[3]
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.44:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.45:                              //   in Loop: Header=BB5_12 Depth=1
	fmov	w15, s1
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.46:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.47:                              //   in Loop: Header=BB5_12 Depth=1
	mov	w15, v1.s[1]
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.48:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.49:                              //   in Loop: Header=BB5_12 Depth=1
	mov	w15, v1.s[2]
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.50:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.51:                              //   in Loop: Header=BB5_12 Depth=1
	mov	w15, v1.s[3]
	mov	w16, #-2147483648
	cmp	w15, w16
	b.eq	.LBB5_53
// %bb.52:                              //   in Loop: Header=BB5_12 Depth=1
	and	w15, w15, #0x7f800000
	mov	w16, #2139095040
	cmp	w15, w16
	b.ne	.LBB5_11
.LBB5_53:                               //   in Loop: Header=BB5_12 Depth=1
	ldr	x15, [x0, #24]
	ldrsw	x17, [x0, #60]
	ldr	x16, [sp, #32]                  // 8-byte Folded Reload
	tbnz	w16, #0, .LBB5_55
// %bb.54:                              //   in Loop: Header=BB5_12 Depth=1
	mov	x21, x13
	b	.LBB5_56
.LBB5_55:                               //   in Loop: Header=BB5_12 Depth=1
	add	x21, x15, x10, lsl #2
	mul	x22, x13, x17
	lsl	x22, x22, #2
	ldr	q4, [x21, x22]
	lsl	x21, x13, #2
	ldr	s5, [x1, x21]
	fmla	v0.4s, v4.4s, v5.s[0]
	ldr	s5, [x2, x21]
	fmla	v3.4s, v4.4s, v5.s[0]
	ldr	s5, [x3, x21]
	fmla	v2.4s, v4.4s, v5.s[0]
	ldr	s5, [x4, x21]
	fmla	v1.4s, v4.4s, v5.s[0]
	ldr	x21, [sp]                       // 8-byte Folded Reload
.LBB5_56:                               //   in Loop: Header=BB5_12 Depth=1
	ldp	x19, x16, [sp, #16]             // 16-byte Folded Reload
	cmp	x16, x19
	b.eq	.LBB5_11
// %bb.57:                              //   in Loop: Header=BB5_12 Depth=1
	lsl	x27, x21, #2
	madd	x22, x17, x21, x17
	ldr	x16, [sp, #8]                   // 8-byte Folded Reload
	sub	x28, x16, x21
	lsl	x29, x17, #3
	mul	x17, x27, x17
	mov	x24, x14
	lsl	x26, x22, #2
	add	x15, x15, x10, lsl #2
	ldp	x30, x22, [sp, #40]             // 16-byte Folded Reload
	ldr	x21, [sp, #56]                  // 8-byte Folded Reload
.LBB5_58:                               //   Parent Loop BB5_12 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	q4, [x15, x17]
	add	x19, x21, x27
	ldur	s5, [x19, #-4]
	fmla	v0.4s, v4.4s, v5.s[0]
	add	x16, x22, x27
	ldur	s5, [x16, #-4]
	fmla	v3.4s, v4.4s, v5.s[0]
	add	x25, x24, x27
	ldur	s5, [x25, #-4]
	fmla	v2.4s, v4.4s, v5.s[0]
	add	x23, x30, x27
	ldur	s5, [x23, #-4]
	ldr	q6, [x15, x26]
	fmla	v1.4s, v4.4s, v5.s[0]
	ldr	s4, [x19]
	fmla	v0.4s, v6.4s, v4.s[0]
	ldr	s4, [x16]
	fmla	v3.4s, v6.4s, v4.s[0]
	ldr	s4, [x25]
	fmla	v2.4s, v6.4s, v4.s[0]
	ldr	s4, [x23]
	subs	x28, x28, #2
	add	x15, x15, x29
	add	x21, x21, #8
	add	x22, x22, #8
	fmla	v1.4s, v6.4s, v4.s[0]
	add	x24, x24, #8
	add	x30, x30, #8
	b.ne	.LBB5_58
	b	.LBB5_11
.LBB5_59:
	ldp	x20, x19, [sp, #144]            // 16-byte Folded Reload
	ldp	x22, x21, [sp, #128]            // 16-byte Folded Reload
	ldp	x24, x23, [sp, #112]            // 16-byte Folded Reload
	ldp	x26, x25, [sp, #96]             // 16-byte Folded Reload
	ldp	x28, x27, [sp, #80]             // 16-byte Folded Reload
	ldp	x29, x30, [sp, #64]             // 16-byte Folded Reload
	add	sp, sp, #160
	ret
.Lfunc_end5:
	.size	mla_pv_row4, .Lfunc_end5-mla_pv_row4
	.cfi_endproc
                                        // -- End function
	.type	.L.str,@object                  // @.str
	.section	.rodata.str1.1,"aMS",@progbits,1
.L.str:
	.asciz	"check"
	.size	.L.str, 6

	.type	.L.str.1,@object                // @.str.1
.L.str.1:
	.asciz	"rows=%d start=%d fused-attn(%d): fnv=%08x\n"
	.size	.L.str.1, 43

	.type	.L.str.2,@object                // @.str.2
.L.str.2:
	.asciz	"   %8.3f ms/call  -> %7.1f ms over 62 prefill calls\n"
	.size	.L.str.2, 53

	.type	.L.str.3,@object                // @.str.3
.L.str.3:
	.asciz	"attn_out_x.bin"
	.size	.L.str.3, 15

	.type	.L.str.4,@object                // @.str.4
.L.str.4:
	.asciz	"wb"
	.size	.L.str.4, 3

	.type	.L.str.5,@object                // @.str.5
.L.str.5:
	.asciz	"   serial-vs-pool identical=%d\n"
	.size	.L.str.5, 32

	.type	mtx,@object                     // @mtx
	.local	mtx
	.comm	mtx,48,8
	.type	stop,@object                    // @stop
	.local	stop
	.comm	stop,1,4
	.type	cv,@object                      // @cv
	.local	cv
	.comm	cv,48,8
	.type	gen,@object                     // @gen
	.local	gen
	.comm	gen,4,4
	.type	cur_args,@object                // @cur_args
	.local	cur_args
	.comm	cur_args,8,8
	.type	ack,@object                     // @ack
	.local	ack
	.comm	ack,4,4
	.section	".note.GNU-stack","",@progbits
	.addrsig
	.addrsig_sym worker
	.addrsig_sym mtx
	.addrsig_sym cv
