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
	mov	w3, #4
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
	stp	d15, d14, [sp, #-160]!          // 16-byte Folded Spill
	stp	d13, d12, [sp, #16]             // 16-byte Folded Spill
	stp	d11, d10, [sp, #32]             // 16-byte Folded Spill
	stp	d9, d8, [sp, #48]               // 16-byte Folded Spill
	stp	x29, x30, [sp, #64]             // 16-byte Folded Spill
	stp	x28, x27, [sp, #80]             // 16-byte Folded Spill
	stp	x26, x25, [sp, #96]             // 16-byte Folded Spill
	stp	x24, x23, [sp, #112]            // 16-byte Folded Spill
	stp	x22, x21, [sp, #128]            // 16-byte Folded Spill
	stp	x20, x19, [sp, #144]            // 16-byte Folded Spill
	add	x29, sp, #64
	sub	sp, sp, #8, lsl #12             // =32768
	sub	sp, sp, #1488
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
	.cfi_offset b12, -136
	.cfi_offset b13, -144
	.cfi_offset b14, -152
	.cfi_offset b15, -160
	str	w3, [sp, #876]                  // 4-byte Folded Spill
	str	x2, [sp, #376]                  // 8-byte Folded Spill
	mov	w22, w1
	mov	x20, x0
	ldr	w8, [x0, #40]
	tst	w8, #0x3
	fmov	v30.4s, #1.00000000
	str	q30, [sp, #656]                 // 16-byte Folded Spill
	b.ne	.LBB2_369
// %bb.1:
	ldr	w9, [x20, #48]
	tbnz	w9, #0, .LBB2_369
// %bb.2:
	add	w10, w8, #3
	cmp	w8, #0
	csel	w8, w10, w8, lt
	asr	w8, w8, #2
	cmp	w9, #0
	cinc	w10, w9, lt
	asr	w10, w10, #1
	str	w10, [sp, #384]                 // 4-byte Folded Spill
	mul	w8, w10, w8
	str	w8, [sp, #372]                  // 4-byte Folded Spill
	cmp	w8, w22
	b.le	.LBB2_990
// %bb.3:
	add	x16, sp, #1480
	mov	w17, #1
	mov	w8, #8208
	mov	w10, #12304
	ldp	w11, w12, [x20, #52]
                                        // kill: def $w12 killed $w12 def $x12
	sxtw	x12, w12
	mov	w13, #4112
	mov	w14, #8224
	ldrsw	x15, [x20, #44]
	add	x8, x16, x8
	str	x8, [sp, #240]                  // 8-byte Folded Spill
	add	x8, x16, x10
	str	x8, [sp, #232]                  // 8-byte Folded Spill
	add	x8, x16, x13
	str	x8, [sp, #224]                  // 8-byte Folded Spill
	add	x8, x16, x14
	str	x8, [sp, #216]                  // 8-byte Folded Spill
	ldpsw	x8, x10, [x20, #64]
	add	w27, w11, w9
	add	x9, x12, #15
	mul	x12, x8, x15
	and	x9, x9, #0xfffffffffffffff0
	mov	w11, w27
	mul	x8, x10, x15
	and	x10, x27, #0xfffffff8
	orr	x13, x9, #0x4
	sxtw	x25, w11
	sub	x9, x10, #8
	stp	x9, x10, [sp, #496]             // 16-byte Folded Spill
	lsr	x9, x9, #3
	add	x10, x9, #1
	bfi	x17, x12, #1, #63
	str	x17, [sp, #136]                 // 8-byte Folded Spill
	mov	w9, #12320
	add	x9, x16, x9
	str	x9, [sp, #200]                  // 8-byte Folded Spill
	mov	w9, #4128
	add	x9, x16, x9
	str	x9, [sp, #192]                  // 8-byte Folded Spill
	mov	w9, #8240
	add	x9, x16, x9
	str	x9, [sp, #184]                  // 8-byte Folded Spill
	mov	w9, #12336
	add	x9, x16, x9
	str	x9, [sp, #176]                  // 8-byte Folded Spill
	mov	w9, #4144
	add	x9, x16, x9
	str	x9, [sp, #168]                  // 8-byte Folded Spill
	mov	w9, #4208
	add	x9, x16, x9
	str	x9, [sp, #72]                   // 8-byte Folded Spill
	mov	w9, #8304
	add	x9, x16, x9
	str	x9, [sp, #64]                   // 8-byte Folded Spill
	mov	w9, #12400
	add	x9, x16, x9
	str	x9, [sp, #56]                   // 8-byte Folded Spill
	mov	w9, #16496
	add	x9, x16, x9
	str	x9, [sp, #48]                   // 8-byte Folded Spill
	mov	w9, #16400
	add	x9, x16, x9
	str	x9, [sp, #112]                  // 8-byte Folded Spill
	mov	w9, #20592
	add	x9, x16, x9
	str	x9, [sp, #40]                   // 8-byte Folded Spill
	mov	w9, #20496
	add	x9, x16, x9
	str	x9, [sp, #104]                  // 8-byte Folded Spill
	mov	w9, #24688
	add	x9, x16, x9
	str	x9, [sp, #32]                   // 8-byte Folded Spill
	mov	w9, #24592
	add	x9, x16, x9
	str	x9, [sp, #96]                   // 8-byte Folded Spill
	mov	w9, #28784
	add	x9, x16, x9
	str	x9, [sp, #24]                   // 8-byte Folded Spill
	mov	w9, #28688
	add	x9, x16, x9
	str	x9, [sp, #88]                   // 8-byte Folded Spill
	and	x9, x27, #0xfffffffc
	neg	x24, x9
	lsl	x9, x8, #2
	mvni	v27.4s, #127, msl #16
	movi	v28.4s, #63, lsl #24
	movi	v29.4s, #191, lsl #24
	movi	v31.4s, #67, lsl #24
	add	x11, x16, #2, lsl #12           // =8192
	add	x8, x16, #1, lsl #12            // =4096
	stp	x8, x11, [sp, #288]             // 16-byte Folded Spill
	add	x11, x16, #3, lsl #12           // =12288
	add	x8, x16, #4, lsl #12            // =16384
	stp	x8, x11, [sp, #272]             // 16-byte Folded Spill
	add	x11, x16, #6, lsl #12           // =24576
	add	x8, x16, #5, lsl #12            // =20480
	stp	x8, x11, [sp, #256]             // 16-byte Folded Spill
	add	x8, x16, #7, lsl #12            // =28672
	str	x8, [sp, #248]                  // 8-byte Folded Spill
	sub	x8, x27, #1
	stp	x8, x9, [sp, #328]              // 16-byte Folded Spill
	and	x8, x27, #0x3
	str	x8, [sp, #528]                  // 8-byte Folded Spill
	and	x8, x10, #0x3ffffffffffffffe
	str	x8, [sp, #320]                  // 8-byte Folded Spill
	and	x8, x10, #0x3
	str	x8, [sp, #520]                  // 8-byte Folded Spill
	str	x10, [sp, #352]                 // 8-byte Folded Spill
	and	x8, x10, #0x3ffffffffffffffc
	stp	x12, x8, [sp, #408]             // 16-byte Folded Spill
	lsl	w8, w22, #1
	str	w8, [sp, #472]                  // 4-byte Folded Spill
	ldr	x8, [sp, #376]                  // 8-byte Folded Reload
	lsl	w8, w8, #1
	str	w8, [sp, #316]                  // 4-byte Folded Spill
	ldr	w8, [sp, #384]                  // 4-byte Folded Reload
	lsl	w8, w8, #1
	str	w8, [sp, #456]                  // 4-byte Folded Spill
	add	x9, x12, #1
	lsl	x8, x12, #1
	str	x8, [sp, #160]                  // 8-byte Folded Spill
	add	x8, x8, x12
	str	x8, [sp, #152]                  // 8-byte Folded Spill
	add	x8, x8, #1
	stp	x9, x8, [sp, #120]              // 16-byte Folded Spill
	str	x13, [sp, #208]                 // 8-byte Folded Spill
	lsl	x15, x13, #2
	add	x8, x16, #64
	str	x8, [sp, #144]                  // 8-byte Folded Spill
	add	x8, x16, #16
	str	x8, [sp, #80]                   // 8-byte Folded Spill
	add	x8, x16, #12
	str	x8, [sp, #304]                  // 8-byte Folded Spill
	mov	w21, #43579
	movk	w21, #16312, lsl #16
	mov	w19, #1484783616
	mov	w23, #1
	movk	w23, #22656, lsl #16
	str	x15, [sp, #672]                 // 8-byte Folded Spill
	b	.LBB2_7
.LBB2_4:                                //   in Loop: Header=BB2_7 Depth=1
	ldr	x16, [x20]
	ldr	w8, [sp, #876]                  // 4-byte Folded Reload
	cbz	w8, .LBB2_10
// %bb.5:                               //   in Loop: Header=BB2_7 Depth=1
	ldrsw	x8, [x20, #72]
	ldr	x10, [sp, #616]                 // 8-byte Folded Reload
	mul	x9, x10, x8
	add	x5, x16, x9, lsl #2
	ldp	x23, x22, [sp, #392]            // 16-byte Folded Reload
	orr	w9, w23, #0x1
	sxtw	x9, w9
	ldr	x11, [sp, #624]                 // 8-byte Folded Reload
	mul	x9, x11, x9
	ldr	x19, [sp, #440]                 // 8-byte Folded Reload
	add	x9, x9, x19
	mul	x9, x9, x8
	add	x6, x16, x9, lsl #2
	orr	x10, x10, #0x1
	mul	x10, x10, x8
	add	x7, x16, x10, lsl #2
	add	x8, x8, x9
	add	x8, x16, x8, lsl #2
	add	x1, sp, #1480
	str	w22, [sp, #8]
	str	x8, [sp]
	mov	x0, x20
	ldp	x3, x2, [sp, #288]              // 16-byte Folded Reload
	ldr	x4, [sp, #280]                  // 8-byte Folded Reload
	bl	mla_pv_row2x2
	ldrsw	x8, [x20, #44]
	orr	w9, w23, #0x2
	orr	w10, w23, #0x3
	sxtw	x9, w9
	sxtw	x10, w10
	ldr	x11, [x20]
	ldrsw	x12, [x20, #72]
	mul	x9, x8, x9
	add	x9, x9, x19
	mul	x13, x9, x12
	add	x5, x11, x13, lsl #2
	mul	x8, x8, x10
	add	x8, x8, x19
	mul	x8, x8, x12
	add	x6, x11, x8, lsl #2
	orr	x9, x9, #0x1
	mul	x9, x9, x12
	add	x7, x11, x9, lsl #2
	add	x8, x12, x8
	add	x8, x11, x8, lsl #2
	str	w22, [sp, #8]
	str	x8, [sp]
	mov	x0, x20
	ldp	x2, x1, [sp, #264]              // 16-byte Folded Reload
	ldp	x4, x3, [sp, #248]              // 16-byte Folded Reload
	bl	mla_pv_row2x2
	movi	v31.4s, #67, lsl #24
	movi	v29.4s, #191, lsl #24
	movi	v28.4s, #63, lsl #24
	mvni	v27.4s, #127, msl #16
	ldr	q30, [sp, #656]                 // 16-byte Folded Reload
.LBB2_6:                                //   in Loop: Header=BB2_7 Depth=1
	ldr	x8, [sp, #376]                  // 8-byte Folded Reload
	ldr	x22, [sp, #448]                 // 8-byte Folded Reload
	add	w22, w22, w8
	ldr	w8, [sp, #472]                  // 4-byte Folded Reload
	ldr	w9, [sp, #316]                  // 4-byte Folded Reload
	add	w8, w8, w9
	str	w8, [sp, #472]                  // 4-byte Folded Spill
	ldr	w8, [sp, #372]                  // 4-byte Folded Reload
	cmp	w22, w8
	mov	w19, #1484783616
	mov	w23, #1
	movk	w23, #22656, lsl #16
	b.ge	.LBB2_990
.LBB2_7:                                // =>This Loop Header: Depth=1
                                        //     Child Loop BB2_63 Depth 2
                                        //     Child Loop BB2_68 Depth 2
                                        //     Child Loop BB2_74 Depth 2
                                        //     Child Loop BB2_79 Depth 2
                                        //     Child Loop BB2_87 Depth 2
                                        //     Child Loop BB2_92 Depth 2
                                        //     Child Loop BB2_98 Depth 2
                                        //     Child Loop BB2_103 Depth 2
                                        //     Child Loop BB2_112 Depth 2
                                        //     Child Loop BB2_117 Depth 2
                                        //     Child Loop BB2_123 Depth 2
                                        //     Child Loop BB2_128 Depth 2
                                        //     Child Loop BB2_137 Depth 2
                                        //     Child Loop BB2_142 Depth 2
                                        //     Child Loop BB2_148 Depth 2
                                        //     Child Loop BB2_365 Depth 2
                                        //     Child Loop BB2_156 Depth 2
                                        //       Child Loop BB2_158 Depth 3
                                        //       Child Loop BB2_162 Depth 3
                                        //       Child Loop BB2_168 Depth 3
                                        //       Child Loop BB2_184 Depth 3
                                        //       Child Loop BB2_200 Depth 3
                                        //       Child Loop BB2_216 Depth 3
                                        //     Child Loop BB2_233 Depth 2
                                        //     Child Loop BB2_236 Depth 2
                                        //     Child Loop BB2_240 Depth 2
                                        //     Child Loop BB2_246 Depth 2
                                        //     Child Loop BB2_249 Depth 2
                                        //     Child Loop BB2_253 Depth 2
                                        //     Child Loop BB2_259 Depth 2
                                        //     Child Loop BB2_262 Depth 2
                                        //     Child Loop BB2_266 Depth 2
                                        //     Child Loop BB2_272 Depth 2
                                        //     Child Loop BB2_275 Depth 2
                                        //     Child Loop BB2_279 Depth 2
                                        //     Child Loop BB2_285 Depth 2
                                        //     Child Loop BB2_288 Depth 2
                                        //     Child Loop BB2_292 Depth 2
                                        //     Child Loop BB2_298 Depth 2
                                        //     Child Loop BB2_301 Depth 2
                                        //     Child Loop BB2_305 Depth 2
                                        //     Child Loop BB2_311 Depth 2
                                        //     Child Loop BB2_314 Depth 2
                                        //     Child Loop BB2_318 Depth 2
                                        //     Child Loop BB2_324 Depth 2
                                        //     Child Loop BB2_327 Depth 2
                                        //     Child Loop BB2_331 Depth 2
                                        //     Child Loop BB2_334 Depth 2
                                        //       Child Loop BB2_336 Depth 3
                                        //         Child Loop BB2_341 Depth 4
                                        //         Child Loop BB2_344 Depth 4
                                        //         Child Loop BB2_348 Depth 4
                                        //         Child Loop BB2_351 Depth 4
                                        //         Child Loop BB2_357 Depth 4
                                        //         Child Loop BB2_362 Depth 4
                                        //     Child Loop BB2_12 Depth 2
                                        //       Child Loop BB2_47 Depth 3
                                        //       Child Loop BB2_50 Depth 3
                                        //       Child Loop BB2_19 Depth 3
                                        //       Child Loop BB2_22 Depth 3
                                        //       Child Loop BB2_53 Depth 3
                                        //       Child Loop BB2_56 Depth 3
                                        //       Child Loop BB2_34 Depth 3
                                        //       Child Loop BB2_37 Depth 3
	adrp	x10, mla_u8_calls
	ldr	w8, [x10, :lo12:mla_u8_calls]
	add	w9, w8, #1
	str	w9, [x10, :lo12:mla_u8_calls]
	cbz	w8, .LBB2_363
.LBB2_8:                                //   in Loop: Header=BB2_7 Depth=1
	ldr	w8, [sp, #384]                  // 4-byte Folded Reload
	sdiv	w5, w22, w8
	msub	w8, w5, w8, w22
	lsl	w4, w8, #1
	lsl	w8, w5, #2
	ldr	x11, [x20, #8]
	str	x8, [sp, #392]                  // 8-byte Folded Spill
	sxtw	x8, w8
	ldrsw	x9, [x20, #44]
	str	x9, [sp, #624]                  // 8-byte Folded Spill
	mul	x6, x9, x8
	sxtw	x8, w4
	str	x8, [sp, #440]                  // 8-byte Folded Spill
	add	x10, x6, x8
	ldpsw	x8, x9, [x20, #64]
	str	x8, [sp, #752]                  // 8-byte Folded Spill
	mul	x8, x10, x8
	add	x0, x11, x8, lsl #2
	str	x10, [sp, #616]                 // 8-byte Folded Spill
	cbz	w9, .LBB2_58
// %bb.9:                               //   in Loop: Header=BB2_7 Depth=1
	ldr	x8, [x20, #16]
	mul	x10, x10, x9
	add	x26, x8, x10, lsl #2
	mov	x8, x9
	b	.LBB2_59
.LBB2_10:                               //   in Loop: Header=BB2_7 Depth=1
	mov	x22, xzr
	ldr	w8, [sp, #456]                  // 4-byte Folded Reload
	ldr	w9, [sp, #432]                  // 4-byte Folded Reload
	mul	w8, w8, w9
	ldrsw	x17, [x20, #76]
	ldr	w9, [sp, #472]                  // 4-byte Folded Reload
	sub	w8, w9, w8
	ldr	x9, [sp, #424]                  // 8-byte Folded Reload
	add	x8, x9, w8, sxtw
	orr	x9, x9, #0x1
	add	x10, x16, #64
	ldr	x11, [sp, #440]                 // 8-byte Folded Reload
	add	x9, x9, x11
	sub	w11, w17, #1
	str	w11, [sp, #832]                 // 4-byte Folded Spill
	mul	x11, x9, x17
	ldr	x9, [sp, #624]                  // 8-byte Folded Reload
	mul	x9, x9, x17
	ldr	x14, [sp, #616]                 // 8-byte Folded Reload
	mul	x12, x14, x17
	str	x11, [sp, #776]                 // 8-byte Folded Spill
	add	x11, x11, x27
	str	x11, [sp, #760]                 // 8-byte Folded Spill
	str	x12, [sp, #768]                 // 8-byte Folded Spill
	add	x11, x12, x27
	str	x11, [sp, #752]                 // 8-byte Folded Spill
	str	x9, [sp, #912]                  // 8-byte Folded Spill
	lsl	x9, x9, #2
	str	x9, [sp, #896]                  // 8-byte Folded Spill
	mul	x8, x8, x17
	lsl	x9, x8, #2
	add	x8, x17, x8
	add	x0, x10, x9
	add	x19, x16, x9
	lsl	x8, x8, #2
	add	x23, x10, x8
	add	x26, x16, x8
	add	x28, sp, #1480
	ldr	x10, [sp, #144]                 // 8-byte Folded Reload
	str	x16, [sp, #880]                 // 8-byte Folded Spill
	str	x17, [sp, #848]                 // 8-byte Folded Spill
	b	.LBB2_12
.LBB2_11:                               //   in Loop: Header=BB2_12 Depth=2
	add	x22, x22, #1
	ldr	x10, [sp, #944]                 // 8-byte Folded Reload
	add	x10, x10, #2, lsl #12           // =8192
	ldr	x8, [sp, #896]                  // 8-byte Folded Reload
	add	x0, x0, x8
	add	x19, x19, x8
	add	x28, x28, #2, lsl #12           // =8192
	add	x23, x23, x8
	add	x26, x26, x8
	cmp	x22, #4
	b.eq	.LBB2_6
.LBB2_12:                               //   Parent Loop BB2_7 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB2_47 Depth 3
                                        //       Child Loop BB2_50 Depth 3
                                        //       Child Loop BB2_19 Depth 3
                                        //       Child Loop BB2_22 Depth 3
                                        //       Child Loop BB2_53 Depth 3
                                        //       Child Loop BB2_56 Depth 3
                                        //       Child Loop BB2_34 Depth 3
                                        //       Child Loop BB2_37 Depth 3
	ldr	x8, [sp, #912]                  // 8-byte Folded Reload
	mul	x2, x8, x22
	lsl	x3, x27, #2
	cmp	w27, #1
	add	x8, sp, #1480
	add	x5, x8, x22, lsl #13
	str	x10, [sp, #944]                 // 8-byte Folded Spill
	b.lt	.LBB2_24
// %bb.13:                              //   in Loop: Header=BB2_12 Depth=2
	cmp	w27, #8
	b.lo	.LBB2_16
// %bb.14:                              //   in Loop: Header=BB2_12 Depth=2
	ldr	x8, [sp, #768]                  // 8-byte Folded Reload
	add	x8, x8, x2
	add	x8, x16, x8, lsl #2
	add	x9, x5, x3
	cmp	x8, x9
	b.hs	.LBB2_42
// %bb.15:                              //   in Loop: Header=BB2_12 Depth=2
	ldr	x8, [sp, #752]                  // 8-byte Folded Reload
	add	x8, x8, x2
	add	x8, x16, x8, lsl #2
	cmp	x5, x8
	b.hs	.LBB2_42
.LBB2_16:                               //   in Loop: Header=BB2_12 Depth=2
	mov	x8, xzr
.LBB2_17:                               //   in Loop: Header=BB2_12 Depth=2
	mov	x9, x8
	cbz	x4, .LBB2_20
// %bb.18:                              //   in Loop: Header=BB2_12 Depth=2
	mov	x10, x4
	mov	x9, x8
.LBB2_19:                               //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_12 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x11, x9, #2
	ldr	s0, [x28, x11]
	str	s0, [x19, x11]
	add	x9, x9, #1
	subs	x10, x10, #1
	b.ne	.LBB2_19
.LBB2_20:                               //   in Loop: Header=BB2_12 Depth=2
	mvn	x8, x8
	add	x8, x8, x27
	cmp	x8, #3
	mov	w10, w27
	b.lo	.LBB2_25
// %bb.21:                              //   in Loop: Header=BB2_12 Depth=2
	sub	x8, x27, x9
	lsl	x9, x9, #2
	mov	x10, x19
	mov	x11, x28
.LBB2_22:                               //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_12 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	add	x12, x11, x9
	ldr	s0, [x12]
	add	x13, x10, x9
	str	s0, [x13]
	ldr	s0, [x12, #4]
	str	s0, [x13, #4]
	ldr	s0, [x12, #8]
	str	s0, [x13, #8]
	ldr	s0, [x12, #12]
	subs	x8, x8, #4
	str	s0, [x13, #12]
	add	x11, x11, #16
	add	x10, x10, #16
	b.ne	.LBB2_22
// %bb.23:                              //   in Loop: Header=BB2_12 Depth=2
	mov	w10, w27
	b	.LBB2_25
.LBB2_24:                               //   in Loop: Header=BB2_12 Depth=2
	mov	w10, wzr
.LBB2_25:                               //   in Loop: Header=BB2_12 Depth=2
	ldr	x8, [sp, #624]                  // 8-byte Folded Reload
	mul	x8, x22, x8
	add	x8, x8, x14
	mul	x13, x8, x17
	cmp	w10, w17
	str	x0, [sp, #928]                  // 8-byte Folded Spill
	b.ge	.LBB2_27
// %bb.26:                              //   in Loop: Header=BB2_12 Depth=2
	add	x8, x16, x13, lsl #2
	add	x0, x8, w10, uxtw #2
	ldr	w8, [sp, #832]                  // 4-byte Folded Reload
	sub	w8, w8, w10
	lsl	x8, x8, #2
	str	x22, [sp, #816]                 // 8-byte Folded Spill
	str	x2, [sp, #800]                  // 8-byte Folded Spill
	add	x2, x8, #4
	str	x23, [sp, #792]                 // 8-byte Folded Spill
	mov	w1, wzr
	mov	x22, x3
	mov	x23, x5
	str	x13, [sp, #784]                 // 8-byte Folded Spill
	bl	memset
	ldr	x13, [sp, #784]                 // 8-byte Folded Reload
	mov	x5, x23
	mov	x3, x22
	ldr	x2, [sp, #800]                  // 8-byte Folded Reload
	ldr	x22, [sp, #816]                 // 8-byte Folded Reload
	ldr	x23, [sp, #792]                 // 8-byte Folded Reload
	ldr	x0, [sp, #928]                  // 8-byte Folded Reload
	ldr	x17, [sp, #848]                 // 8-byte Folded Reload
	ldr	x16, [sp, #880]                 // 8-byte Folded Reload
	ldr	x14, [sp, #616]                 // 8-byte Folded Reload
	ldr	x4, [sp, #528]                  // 8-byte Folded Reload
	movi	v31.4s, #67, lsl #24
	movi	v29.4s, #191, lsl #24
	movi	v28.4s, #63, lsl #24
	mvni	v27.4s, #127, msl #16
	ldr	q30, [sp, #656]                 // 16-byte Folded Reload
.LBB2_27:                               //   in Loop: Header=BB2_12 Depth=2
	cmp	w27, #1
	b.lt	.LBB2_39
// %bb.28:                              //   in Loop: Header=BB2_12 Depth=2
	cmp	w27, #8
	b.lo	.LBB2_31
// %bb.29:                              //   in Loop: Header=BB2_12 Depth=2
	ldr	x8, [sp, #776]                  // 8-byte Folded Reload
	add	x8, x8, x2
	add	x9, x16, x8, lsl #2
	add	x8, x5, #1, lsl #12             // =4096
	add	x10, x8, x3
	cmp	x9, x10
	b.hs	.LBB2_44
// %bb.30:                              //   in Loop: Header=BB2_12 Depth=2
	ldr	x9, [sp, #760]                  // 8-byte Folded Reload
	add	x9, x9, x2
	add	x9, x16, x9, lsl #2
	cmp	x8, x9
	b.hs	.LBB2_44
.LBB2_31:                               //   in Loop: Header=BB2_12 Depth=2
	mov	x8, xzr
.LBB2_32:                               //   in Loop: Header=BB2_12 Depth=2
	mov	x9, x8
	cbz	x4, .LBB2_35
// %bb.33:                              //   in Loop: Header=BB2_12 Depth=2
	mov	x10, x4
	mov	x9, x8
.LBB2_34:                               //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_12 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x11, x9, #2
	add	x12, x28, x11
	ldr	s0, [x12, #4096]
	str	s0, [x26, x11]
	add	x9, x9, #1
	subs	x10, x10, #1
	b.ne	.LBB2_34
.LBB2_35:                               //   in Loop: Header=BB2_12 Depth=2
	mvn	x8, x8
	add	x8, x8, x27
	cmp	x8, #3
	mov	w10, w27
	b.lo	.LBB2_40
// %bb.36:                              //   in Loop: Header=BB2_12 Depth=2
	sub	x8, x27, x9
	lsl	x9, x9, #2
.LBB2_37:                               //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_12 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	add	x10, x28, x9
	ldr	s0, [x10, #4096]
	add	x11, x26, x9
	str	s0, [x11]
	ldr	s0, [x10, #4100]
	str	s0, [x11, #4]
	ldr	s0, [x10, #4104]
	str	s0, [x11, #8]
	ldr	s0, [x10, #4108]
	str	s0, [x11, #12]
	subs	x8, x8, #4
	add	x9, x9, #16
	b.ne	.LBB2_37
// %bb.38:                              //   in Loop: Header=BB2_12 Depth=2
	mov	w10, w27
	b	.LBB2_40
.LBB2_39:                               //   in Loop: Header=BB2_12 Depth=2
	mov	w10, wzr
.LBB2_40:                               //   in Loop: Header=BB2_12 Depth=2
	cmp	w10, w17
	b.ge	.LBB2_11
// %bb.41:                              //   in Loop: Header=BB2_12 Depth=2
	add	x8, x13, x17
	add	x8, x16, x8, lsl #2
	add	x0, x8, w10, uxtw #2
	ldr	w8, [sp, #832]                  // 4-byte Folded Reload
	sub	w8, w8, w10
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	bl	memset
	ldr	x0, [sp, #928]                  // 8-byte Folded Reload
	ldr	x17, [sp, #848]                 // 8-byte Folded Reload
	ldr	x16, [sp, #880]                 // 8-byte Folded Reload
	ldr	x14, [sp, #616]                 // 8-byte Folded Reload
	ldr	x4, [sp, #528]                  // 8-byte Folded Reload
	movi	v31.4s, #67, lsl #24
	movi	v29.4s, #191, lsl #24
	movi	v28.4s, #63, lsl #24
	mvni	v27.4s, #127, msl #16
	ldr	q30, [sp, #656]                 // 16-byte Folded Reload
	b	.LBB2_11
.LBB2_42:                               //   in Loop: Header=BB2_12 Depth=2
	ldr	x8, [sp, #496]                  // 8-byte Folded Reload
	cmp	x8, #24
	b.hs	.LBB2_46
// %bb.43:                              //   in Loop: Header=BB2_12 Depth=2
	mov	x8, xzr
	b	.LBB2_48
.LBB2_44:                               //   in Loop: Header=BB2_12 Depth=2
	ldr	x8, [sp, #496]                  // 8-byte Folded Reload
	cmp	x8, #24
	b.hs	.LBB2_52
// %bb.45:                              //   in Loop: Header=BB2_12 Depth=2
	mov	x8, xzr
	b	.LBB2_54
.LBB2_46:                               //   in Loop: Header=BB2_12 Depth=2
	mov	x8, xzr
	mov	x9, x0
	ldr	x11, [sp, #416]                 // 8-byte Folded Reload
.LBB2_47:                               //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_12 Depth=2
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
	b.ne	.LBB2_47
.LBB2_48:                               //   in Loop: Header=BB2_12 Depth=2
	ldr	x9, [sp, #520]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_51
// %bb.49:                              //   in Loop: Header=BB2_12 Depth=2
	lsl	x9, x8, #2
	add	x8, x19, x9
	add	x9, x28, x9
	ldr	x10, [sp, #520]                 // 8-byte Folded Reload
.LBB2_50:                               //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_12 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x9], #32
	stp	q0, q1, [x8], #32
	subs	x10, x10, #1
	b.ne	.LBB2_50
.LBB2_51:                               //   in Loop: Header=BB2_12 Depth=2
	ldr	x8, [sp, #504]                  // 8-byte Folded Reload
	cmp	x8, x27
	mov	w10, w27
	b.eq	.LBB2_25
	b	.LBB2_17
.LBB2_52:                               //   in Loop: Header=BB2_12 Depth=2
	mov	x9, xzr
	mov	x8, xzr
	ldr	x10, [sp, #416]                 // 8-byte Folded Reload
.LBB2_53:                               //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_12 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	add	x11, x28, x9
	ldr	q0, [x11, #4096]
	ldr	q1, [x11, #4112]
	add	x12, x23, x9
	stp	q0, q1, [x12, #-64]
	ldr	q0, [x11, #4128]
	ldr	q1, [x11, #4144]
	stp	q0, q1, [x12, #-32]
	ldr	q0, [x11, #4160]
	ldr	q1, [x11, #4176]
	stp	q0, q1, [x12]
	ldr	q0, [x11, #4192]
	ldr	q1, [x11, #4208]
	stp	q0, q1, [x12, #32]
	add	x8, x8, #32
	subs	x10, x10, #4
	add	x9, x9, #128
	b.ne	.LBB2_53
.LBB2_54:                               //   in Loop: Header=BB2_12 Depth=2
	ldr	x9, [sp, #520]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_57
// %bb.55:                              //   in Loop: Header=BB2_12 Depth=2
	lsl	x8, x8, #2
	ldr	x9, [sp, #520]                  // 8-byte Folded Reload
.LBB2_56:                               //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_12 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	add	x10, x28, x8
	ldr	q0, [x10, #4096]
	ldr	q1, [x10, #4112]
	add	x10, x26, x8
	stp	q0, q1, [x10]
	subs	x9, x9, #1
	add	x8, x8, #32
	b.ne	.LBB2_56
.LBB2_57:                               //   in Loop: Header=BB2_12 Depth=2
	ldr	x8, [sp, #504]                  // 8-byte Folded Reload
	cmp	x8, x27
	mov	w10, w27
	b.eq	.LBB2_40
	b	.LBB2_32
.LBB2_58:                               //   in Loop: Header=BB2_7 Depth=1
	mov	x8, xzr
	mov	x26, x0
.LBB2_59:                               //   in Loop: Header=BB2_7 Depth=1
	ldr	x10, [sp, #408]                 // 8-byte Folded Reload
	lsl	x10, x10, #2
	ldr	x12, [sp, #752]                 // 8-byte Folded Reload
	lsl	x1, x12, #2
	and	x28, x9, #0xffffffff
	add	x17, x0, x10
	add	x14, x0, x1
	add	x16, x17, x10
	add	x13, x17, x1
	add	x15, x16, x10
	add	x12, x16, x1
	add	x10, x15, x1
	ldr	x2, [sp, #336]                  // 8-byte Folded Reload
	add	x1, x26, x2
	cmp	w9, #0
	csel	x3, x17, x1, eq
	add	x1, x3, x2
	csel	x7, x16, x1, eq
	add	x1, x7, x2
	csel	x30, x15, x1, eq
	lsl	x1, x8, #2
	add	x2, x26, x1
	csel	x2, x14, x2, eq
	str	x2, [sp, #640]                  // 8-byte Folded Spill
	str	x3, [sp, #608]                  // 8-byte Folded Spill
	add	x2, x3, x1
	csel	x2, x13, x2, eq
	str	x2, [sp, #592]                  // 8-byte Folded Spill
	str	x7, [sp, #648]                  // 8-byte Folded Spill
	add	x2, x7, x1
	csel	x2, x12, x2, eq
	str	x2, [sp, #632]                  // 8-byte Folded Spill
	add	x1, x30, x1
	csel	x1, x10, x1, eq
	str	x1, [sp, #576]                  // 8-byte Folded Spill
	ldr	w1, [x20, #100]
	mov	w2, w27
	str	x2, [sp, #512]                  // 8-byte Folded Spill
	mov	w3, w27
	mov	w7, w27
	cbz	w1, .LBB2_153
// %bb.60:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x1, [sp, #752]                  // 8-byte Folded Reload
	cbz	w1, .LBB2_71
// %bb.61:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	w0, [x0]
	and	w0, w0, #0x7fffffff
	cmp	w0, w19
	mov	w3, w27
	b.hi	.LBB2_84
// %bb.62:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x1, xzr
	ldr	w0, [sp, #472]                  // 4-byte Folded Reload
	ldr	w2, [sp, #456]                  // 4-byte Folded Reload
	msub	w0, w2, w5, w0
	add	x0, x6, w0, sxtw
	ldr	x3, [sp, #752]                  // 8-byte Folded Reload
	mul	x0, x0, x3
	add	x0, x11, x0, lsl #2
	add	x2, x0, #4
	sub	x0, x3, #1
.LBB2_63:                               //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x0, x1
	b.eq	.LBB2_66
// %bb.64:                              //   in Loop: Header=BB2_63 Depth=2
	ldr	w3, [x2, x1, lsl #2]
	and	w3, w3, #0x7fffffff
	add	x1, x1, #1
	cmp	w3, w23
	b.lo	.LBB2_63
// %bb.65:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x2, [sp, #752]                  // 8-byte Folded Reload
	cmp	x1, x2
	mov	w3, w27
	b.lo	.LBB2_83
.LBB2_66:                               //   in Loop: Header=BB2_7 Depth=1
	ldr	w17, [x17]
	and	w17, w17, #0x7fffffff
	cmp	w17, w19
	mov	w3, w27
	b.hi	.LBB2_83
// %bb.67:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x17, xzr
	ldr	x1, [sp, #120]                  // 8-byte Folded Reload
	add	x1, x11, x1, lsl #2
	ldr	w2, [sp, #456]                  // 4-byte Folded Reload
	mul	w2, w2, w5
	ldr	w3, [sp, #472]                  // 4-byte Folded Reload
	sub	w2, w3, w2
	add	x2, x6, w2, sxtw
	ldr	x3, [sp, #752]                  // 8-byte Folded Reload
	mul	x2, x2, x3
	add	x1, x1, x2, lsl #2
.LBB2_68:                               //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x0, x17
	b.eq	.LBB2_71
// %bb.69:                              //   in Loop: Header=BB2_68 Depth=2
	ldr	w2, [x1, x17, lsl #2]
	and	w2, w2, #0x7fffffff
	add	x17, x17, #1
	cmp	w2, w23
	b.lo	.LBB2_68
// %bb.70:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x0, [sp, #752]                  // 8-byte Folded Reload
	cmp	x17, x0
	mov	w3, w27
	b.lo	.LBB2_83
.LBB2_71:                               //   in Loop: Header=BB2_7 Depth=1
	cbz	w28, .LBB2_82
// %bb.72:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	w17, [x26]
	and	w17, w17, #0x7fffffff
	cmp	w17, w19
	mov	w3, w27
	b.hi	.LBB2_83
// %bb.73:                              //   in Loop: Header=BB2_7 Depth=1
	mov	w17, #1
.LBB2_74:                               //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x8, x17
	b.eq	.LBB2_77
// %bb.75:                              //   in Loop: Header=BB2_74 Depth=2
	ldr	w0, [x26, x17, lsl #2]
	and	w0, w0, #0x7fffffff
	add	x17, x17, #1
	cmp	w0, w23
	b.lo	.LBB2_74
// %bb.76:                              //   in Loop: Header=BB2_7 Depth=1
	sub	x17, x17, #1
	cmp	x17, x8
	mov	w3, w27
	b.lo	.LBB2_83
.LBB2_77:                               //   in Loop: Header=BB2_7 Depth=1
	ldr	x17, [sp, #608]                 // 8-byte Folded Reload
	ldr	w17, [x17]
	and	w17, w17, #0x7fffffff
	cmp	w17, w19
	mov	w3, w27
	b.hi	.LBB2_83
// %bb.78:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x17, xzr
	ldr	x0, [sp, #608]                  // 8-byte Folded Reload
	add	x0, x0, #4
	sub	x1, x8, #1
.LBB2_79:                               //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x1, x17
	b.eq	.LBB2_82
// %bb.80:                              //   in Loop: Header=BB2_79 Depth=2
	ldr	w2, [x0, x17, lsl #2]
	and	w2, w2, #0x7fffffff
	add	x17, x17, #1
	cmp	w2, w23
	b.lo	.LBB2_79
// %bb.81:                              //   in Loop: Header=BB2_7 Depth=1
	cmp	x17, x8
	mov	w3, w27
	b.lo	.LBB2_83
.LBB2_82:                               //   in Loop: Header=BB2_7 Depth=1
	ldr	w17, [x20, #52]
	orr	w0, w4, #0x1
	add	w3, w0, w17
.LBB2_83:                               //   in Loop: Header=BB2_7 Depth=1
	ldr	x17, [sp, #752]                 // 8-byte Folded Reload
	cbz	w17, .LBB2_95
.LBB2_84:                               //   in Loop: Header=BB2_7 Depth=1
	ldr	w16, [x16]
	and	w16, w16, #0x7fffffff
	cmp	w16, w19
	b.ls	.LBB2_86
// %bb.85:                              //   in Loop: Header=BB2_7 Depth=1
	mov	w2, w27
	b	.LBB2_109
.LBB2_86:                               //   in Loop: Header=BB2_7 Depth=1
	mov	x0, xzr
	ldr	x16, [sp, #136]                 // 8-byte Folded Reload
	add	x16, x11, x16, lsl #2
	ldr	w17, [sp, #456]                 // 4-byte Folded Reload
	mul	w17, w17, w5
	ldr	w1, [sp, #472]                  // 4-byte Folded Reload
	sub	w17, w1, w17
	add	x17, x6, w17, sxtw
	ldr	x2, [sp, #752]                  // 8-byte Folded Reload
	mul	x17, x17, x2
	add	x1, x16, x17, lsl #2
	sub	x16, x2, #1
.LBB2_87:                               //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x16, x0
	b.eq	.LBB2_90
// %bb.88:                              //   in Loop: Header=BB2_87 Depth=2
	ldr	w2, [x1, x0, lsl #2]
	and	w2, w2, #0x7fffffff
	add	x0, x0, #1
	cmp	w2, w23
	b.lo	.LBB2_87
// %bb.89:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x1, [sp, #752]                  // 8-byte Folded Reload
	cmp	x0, x1
	b.lo	.LBB2_106
.LBB2_90:                               //   in Loop: Header=BB2_7 Depth=1
	ldr	w15, [x15]
	and	w15, w15, #0x7fffffff
	cmp	w15, w19
	b.hi	.LBB2_106
// %bb.91:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x15, xzr
	ldr	x0, [sp, #128]                  // 8-byte Folded Reload
	add	x0, x11, x0, lsl #2
	add	x17, x0, x17, lsl #2
.LBB2_92:                               //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x16, x15
	b.eq	.LBB2_95
// %bb.93:                              //   in Loop: Header=BB2_92 Depth=2
	ldr	w0, [x17, x15, lsl #2]
	and	w0, w0, #0x7fffffff
	add	x15, x15, #1
	cmp	w0, w23
	b.lo	.LBB2_92
// %bb.94:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x16, [sp, #752]                 // 8-byte Folded Reload
	cmp	x15, x16
	mov	w2, w27
	b.lo	.LBB2_107
.LBB2_95:                               //   in Loop: Header=BB2_7 Depth=1
	cbz	w9, .LBB2_108
// %bb.96:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x15, [sp, #648]                 // 8-byte Folded Reload
	ldr	w15, [x15]
	and	w15, w15, #0x7fffffff
	cmp	w15, w19
	b.hi	.LBB2_106
// %bb.97:                              //   in Loop: Header=BB2_7 Depth=1
	mov	w15, #1
.LBB2_98:                               //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x8, x15
	b.eq	.LBB2_101
// %bb.99:                              //   in Loop: Header=BB2_98 Depth=2
	ldr	x16, [sp, #648]                 // 8-byte Folded Reload
	ldr	w16, [x16, x15, lsl #2]
	and	w16, w16, #0x7fffffff
	add	x15, x15, #1
	cmp	w16, w23
	b.lo	.LBB2_98
// %bb.100:                             //   in Loop: Header=BB2_7 Depth=1
	sub	x15, x15, #1
	cmp	x15, x8
	b.lo	.LBB2_106
.LBB2_101:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	w15, [x30]
	and	w15, w15, #0x7fffffff
	cmp	w15, w19
	b.hi	.LBB2_106
// %bb.102:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x15, xzr
	add	x16, x30, #4
	sub	x17, x8, #1
.LBB2_103:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x17, x15
	b.eq	.LBB2_108
// %bb.104:                             //   in Loop: Header=BB2_103 Depth=2
	ldr	w0, [x16, x15, lsl #2]
	and	w0, w0, #0x7fffffff
	add	x15, x15, #1
	cmp	w0, w23
	b.lo	.LBB2_103
// %bb.105:                             //   in Loop: Header=BB2_7 Depth=1
	cmp	x15, x8
	b.hs	.LBB2_108
.LBB2_106:                              //   in Loop: Header=BB2_7 Depth=1
	mov	w2, w27
.LBB2_107:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x15, [sp, #752]                 // 8-byte Folded Reload
	cbnz	w15, .LBB2_109
	b	.LBB2_120
.LBB2_108:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	w15, [x20, #52]
	orr	w16, w4, #0x1
	add	w2, w16, w15
	ldr	x15, [sp, #752]                 // 8-byte Folded Reload
	cbz	w15, .LBB2_120
.LBB2_109:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	w14, [x14]
	and	w14, w14, #0x7fffffff
	cmp	w14, w19
	b.ls	.LBB2_111
// %bb.110:                             //   in Loop: Header=BB2_7 Depth=1
	mov	w13, w27
	str	x13, [sp, #512]                 // 8-byte Folded Spill
	b	.LBB2_135
.LBB2_111:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x16, xzr
	ldr	w14, [sp, #456]                 // 4-byte Folded Reload
	mul	w14, w14, w5
	ldr	w15, [sp, #472]                 // 4-byte Folded Reload
	sub	w14, w15, w14
	add	x14, x6, w14, sxtw
	lsl	x15, x14, #2
	add	x14, x15, #4
	ldr	x0, [sp, #752]                  // 8-byte Folded Reload
	madd	x14, x14, x0, x11
	add	x17, x14, #4
	sub	x14, x0, #1
.LBB2_112:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x14, x16
	b.eq	.LBB2_115
// %bb.113:                             //   in Loop: Header=BB2_112 Depth=2
	ldr	w0, [x17, x16, lsl #2]
	and	w0, w0, #0x7fffffff
	add	x16, x16, #1
	cmp	w0, w23
	b.lo	.LBB2_112
// %bb.114:                             //   in Loop: Header=BB2_7 Depth=1
	ldr	x17, [sp, #752]                 // 8-byte Folded Reload
	cmp	x16, x17
	b.lo	.LBB2_131
.LBB2_115:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	w13, [x13]
	and	w13, w13, #0x7fffffff
	cmp	w13, w19
	b.hi	.LBB2_131
// %bb.116:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x13, xzr
	ldr	x16, [sp, #120]                 // 8-byte Folded Reload
	add	x16, x11, x16, lsl #2
	add	x15, x15, #4
	ldr	x17, [sp, #752]                 // 8-byte Folded Reload
	madd	x15, x15, x17, x16
.LBB2_117:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x14, x13
	b.eq	.LBB2_120
// %bb.118:                             //   in Loop: Header=BB2_117 Depth=2
	ldr	w16, [x15, x13, lsl #2]
	and	w16, w16, #0x7fffffff
	add	x13, x13, #1
	cmp	w16, w23
	b.lo	.LBB2_117
// %bb.119:                             //   in Loop: Header=BB2_7 Depth=1
	ldr	x14, [sp, #752]                 // 8-byte Folded Reload
	cmp	x13, x14
	mov	w13, w27
	str	x13, [sp, #512]                 // 8-byte Folded Spill
	b.lo	.LBB2_134
.LBB2_120:                              //   in Loop: Header=BB2_7 Depth=1
	cbz	w28, .LBB2_132
// %bb.121:                             //   in Loop: Header=BB2_7 Depth=1
	ldr	x13, [sp, #640]                 // 8-byte Folded Reload
	ldr	w13, [x13]
	and	w13, w13, #0x7fffffff
	cmp	w13, w19
	b.hi	.LBB2_131
// %bb.122:                             //   in Loop: Header=BB2_7 Depth=1
	mov	w13, #1
	ldr	x15, [sp, #592]                 // 8-byte Folded Reload
.LBB2_123:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x8, x13
	b.eq	.LBB2_126
// %bb.124:                             //   in Loop: Header=BB2_123 Depth=2
	ldr	x14, [sp, #640]                 // 8-byte Folded Reload
	ldr	w14, [x14, x13, lsl #2]
	and	w14, w14, #0x7fffffff
	add	x13, x13, #1
	cmp	w14, w23
	b.lo	.LBB2_123
// %bb.125:                             //   in Loop: Header=BB2_7 Depth=1
	sub	x13, x13, #1
	cmp	x13, x8
	b.lo	.LBB2_131
.LBB2_126:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	w13, [x15]
	and	w13, w13, #0x7fffffff
	cmp	w13, w19
	b.hi	.LBB2_131
// %bb.127:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x13, xzr
	add	x14, x15, #4
	sub	x15, x8, #1
.LBB2_128:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x15, x13
	b.eq	.LBB2_132
// %bb.129:                             //   in Loop: Header=BB2_128 Depth=2
	ldr	w16, [x14, x13, lsl #2]
	and	w16, w16, #0x7fffffff
	add	x13, x13, #1
	cmp	w16, w23
	b.lo	.LBB2_128
// %bb.130:                             //   in Loop: Header=BB2_7 Depth=1
	cmp	x13, x8
	b.hs	.LBB2_132
.LBB2_131:                              //   in Loop: Header=BB2_7 Depth=1
	mov	w13, w27
	b	.LBB2_133
.LBB2_132:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	w13, [x20, #52]
	add	w13, w4, w13
	add	w13, w13, #2
.LBB2_133:                              //   in Loop: Header=BB2_7 Depth=1
	str	x13, [sp, #512]                 // 8-byte Folded Spill
.LBB2_134:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x13, [sp, #752]                 // 8-byte Folded Reload
	cbz	w13, .LBB2_145
.LBB2_135:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	w12, [x12]
	and	w12, w12, #0x7fffffff
	cmp	w12, w19
	b.hi	.LBB2_152
// %bb.136:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x14, xzr
	ldr	x12, [sp, #136]                 // 8-byte Folded Reload
	add	x12, x11, x12, lsl #2
	ldr	w13, [sp, #456]                 // 4-byte Folded Reload
	mul	w13, w13, w5
	ldr	w15, [sp, #472]                 // 4-byte Folded Reload
	sub	w13, w15, w13
	add	x13, x6, w13, sxtw
	lsl	x13, x13, #2
	add	x15, x13, #4
	ldr	x16, [sp, #752]                 // 8-byte Folded Reload
	madd	x15, x15, x16, x12
	sub	x12, x16, #1
.LBB2_137:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x12, x14
	b.eq	.LBB2_140
// %bb.138:                             //   in Loop: Header=BB2_137 Depth=2
	ldr	w16, [x15, x14, lsl #2]
	and	w16, w16, #0x7fffffff
	add	x14, x14, #1
	cmp	w16, w23
	b.lo	.LBB2_137
// %bb.139:                             //   in Loop: Header=BB2_7 Depth=1
	ldr	x15, [sp, #752]                 // 8-byte Folded Reload
	cmp	x14, x15
	b.lo	.LBB2_152
.LBB2_140:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	w10, [x10]
	and	w10, w10, #0x7fffffff
	cmp	w10, w19
	b.hi	.LBB2_152
// %bb.141:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x10, xzr
	ldr	x14, [sp, #128]                 // 8-byte Folded Reload
	add	x14, x11, x14, lsl #2
	add	x13, x13, #4
	ldr	x15, [sp, #752]                 // 8-byte Folded Reload
	madd	x13, x13, x15, x14
.LBB2_142:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x12, x10
	b.eq	.LBB2_145
// %bb.143:                             //   in Loop: Header=BB2_142 Depth=2
	ldr	w14, [x13, x10, lsl #2]
	and	w14, w14, #0x7fffffff
	add	x10, x10, #1
	cmp	w14, w23
	b.lo	.LBB2_142
// %bb.144:                             //   in Loop: Header=BB2_7 Depth=1
	ldr	x12, [sp, #752]                 // 8-byte Folded Reload
	cmp	x10, x12
	mov	w7, w27
	b.lo	.LBB2_153
.LBB2_145:                              //   in Loop: Header=BB2_7 Depth=1
	cbz	w9, .LBB2_368
// %bb.146:                             //   in Loop: Header=BB2_7 Depth=1
	ldr	x9, [sp, #632]                  // 8-byte Folded Reload
	ldr	w9, [x9]
	and	w9, w9, #0x7fffffff
	cmp	w9, w19
	b.hi	.LBB2_152
// %bb.147:                             //   in Loop: Header=BB2_7 Depth=1
	mov	w9, #1
	ldr	x12, [sp, #576]                 // 8-byte Folded Reload
.LBB2_148:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x8, x9
	b.eq	.LBB2_151
// %bb.149:                             //   in Loop: Header=BB2_148 Depth=2
	ldr	x10, [sp, #632]                 // 8-byte Folded Reload
	ldr	w10, [x10, x9, lsl #2]
	and	w10, w10, #0x7fffffff
	add	x9, x9, #1
	cmp	w10, w23
	b.lo	.LBB2_148
// %bb.150:                             //   in Loop: Header=BB2_7 Depth=1
	sub	x9, x9, #1
	cmp	x9, x8
	b.lo	.LBB2_152
.LBB2_151:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	w9, [x12]
	and	w9, w9, #0x7fffffff
	cmp	w9, w19
	b.ls	.LBB2_364
.LBB2_152:                              //   in Loop: Header=BB2_7 Depth=1
	mov	w7, w27
.LBB2_153:                              //   in Loop: Header=BB2_7 Depth=1
	str	x30, [sp, #552]                 // 8-byte Folded Spill
	str	x28, [sp, #744]                 // 8-byte Folded Spill
	str	x26, [sp, #568]                 // 8-byte Folded Spill
	str	x6, [sp, #424]                  // 8-byte Folded Spill
	str	w5, [sp, #432]                  // 4-byte Folded Spill
	str	x4, [sp, #400]                  // 8-byte Folded Spill
	str	x22, [sp, #448]                 // 8-byte Folded Spill
	ldr	x8, [sp, #512]                  // 8-byte Folded Reload
	cmp	w3, w8
	str	x3, [sp, #464]                  // 8-byte Folded Spill
	csel	w8, w3, w8, gt
	cmp	w2, w8
	stp	x7, x2, [sp, #480]              // 16-byte Folded Spill
	csel	w8, w2, w8, gt
	cmp	w7, w8
	csel	w8, w7, w8, gt
	str	x8, [sp, #736]                  // 8-byte Folded Spill
	cmp	w8, #1
	b.lt	.LBB2_228
// %bb.154:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x7, xzr
	ldp	x8, x14, [sp, #480]             // 16-byte Folded Reload
                                        // kill: def $w8 killed $w8 killed $x8 def $x8
	ldr	w9, [sp, #456]                  // 4-byte Folded Reload
	ldr	w10, [sp, #432]                 // 4-byte Folded Reload
	mul	w9, w9, w10
	ldr	x13, [sp, #512]                 // 8-byte Folded Reload
                                        // kill: def $w13 killed $w13 killed $x13 def $x13
                                        // kill: def $w14 killed $w14 killed $x14 def $x14
	ldr	x15, [sp, #464]                 // 8-byte Folded Reload
                                        // kill: def $w15 killed $w15 killed $x15 def $x15
	ldr	x6, [sp, #752]                  // 8-byte Folded Reload
	and	x16, x6, #0xffffffff
	ldr	x10, [sp, #152]                 // 8-byte Folded Reload
	add	x17, x11, x10, lsl #2
	ldr	x10, [sp, #160]                 // 8-byte Folded Reload
	add	x1, x11, x10, lsl #2
	add	x30, sp, #1480
	ldr	w10, [sp, #472]                 // 4-byte Folded Reload
	sub	w9, w10, w9
	ldr	x10, [sp, #408]                 // 8-byte Folded Reload
	add	x3, x11, x10, lsl #2
	ldr	x10, [sp, #168]                 // 8-byte Folded Reload
	str	x10, [sp, #792]                 // 8-byte Folded Spill
	ldr	x10, [sp, #176]                 // 8-byte Folded Reload
	str	x10, [sp, #784]                 // 8-byte Folded Spill
	ldr	x10, [sp, #424]                 // 8-byte Folded Reload
	add	x9, x10, w9, sxtw
	ldr	x10, [sp, #184]                 // 8-byte Folded Reload
	str	x10, [sp, #776]                 // 8-byte Folded Spill
	ldr	x10, [sp, #192]                 // 8-byte Folded Reload
	str	x10, [sp, #760]                 // 8-byte Folded Spill
	ldr	x0, [sp, #208]                  // 8-byte Folded Reload
	orr	x10, xzr, #0x8
	madd	x10, x0, x6, x10
	str	x10, [sp, #768]                 // 8-byte Folded Spill
	sxtw	x5, w8
	sxtw	x2, w13
	lsl	x8, x9, #2
	sxtw	x4, w14
	mul	x9, x9, x6
	add	x8, x8, #4
	sxtw	x0, w15
	lsl	x13, x16, #2
	mul	x8, x8, x6
	lsl	x9, x9, #2
	add	x14, x17, x9
	add	x15, x1, x9
	add	x16, x3, x9
	add	x9, x11, x9
	str	x9, [sp, #544]                  // 8-byte Folded Spill
	add	x17, x17, x8
	add	x9, x1, x8
	str	x9, [sp, #536]                  // 8-byte Folded Spill
	add	x6, x3, x8
	add	x12, x11, x8
	ldr	x19, [sp, #200]                 // 8-byte Folded Reload
	ldp	x23, x22, [sp, #216]            // 16-byte Folded Reload
	ldp	x28, x26, [sp, #232]            // 16-byte Folded Reload
	mov	w1, #8
	str	x13, [sp, #728]                 // 8-byte Folded Spill
	str	x14, [sp, #720]                 // 8-byte Folded Spill
	str	x15, [sp, #712]                 // 8-byte Folded Spill
	str	x16, [sp, #704]                 // 8-byte Folded Spill
	str	x17, [sp, #696]                 // 8-byte Folded Spill
	str	x6, [sp, #688]                  // 8-byte Folded Spill
	str	x12, [sp, #680]                 // 8-byte Folded Spill
	b	.LBB2_156
.LBB2_155:                              //   in Loop: Header=BB2_156 Depth=2
	add	x7, x7, #16
	add	x1, x1, #16
	ldr	x8, [sp, #768]                  // 8-byte Folded Reload
	add	x8, x8, #16
	str	x8, [sp, #768]                  // 8-byte Folded Spill
	add	x30, x30, #64
	add	x26, x26, #64
	add	x28, x28, #64
	add	x22, x22, #64
	add	x23, x23, #64
	add	x19, x19, #64
	add	x12, x12, #64
	str	x12, [sp, #760]                 // 8-byte Folded Spill
	ldr	x8, [sp, #776]                  // 8-byte Folded Reload
	add	x8, x8, #64
	str	x8, [sp, #776]                  // 8-byte Folded Spill
	ldr	x8, [sp, #784]                  // 8-byte Folded Reload
	add	x8, x8, #64
	str	x8, [sp, #784]                  // 8-byte Folded Spill
	ldr	x8, [sp, #792]                  // 8-byte Folded Reload
	add	x8, x8, #64
	str	x8, [sp, #792]                  // 8-byte Folded Spill
	ldr	x8, [sp, #736]                  // 8-byte Folded Reload
	cmp	x7, x8
	ldr	x13, [sp, #728]                 // 8-byte Folded Reload
	ldr	x14, [sp, #720]                 // 8-byte Folded Reload
	ldr	x15, [sp, #712]                 // 8-byte Folded Reload
	ldr	x16, [sp, #704]                 // 8-byte Folded Reload
	ldr	x17, [sp, #696]                 // 8-byte Folded Reload
	ldr	x6, [sp, #688]                  // 8-byte Folded Reload
	ldr	x12, [sp, #680]                 // 8-byte Folded Reload
	b.hs	.LBB2_228
.LBB2_156:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB2_158 Depth 3
                                        //       Child Loop BB2_162 Depth 3
                                        //       Child Loop BB2_168 Depth 3
                                        //       Child Loop BB2_184 Depth 3
                                        //       Child Loop BB2_200 Depth 3
                                        //       Child Loop BB2_216 Depth 3
	ldr	x8, [sp, #752]                  // 8-byte Folded Reload
	cmp	w8, #1
	b.lt	.LBB2_159
// %bb.157:                             //   in Loop: Header=BB2_156 Depth=2
	mov	x8, xzr
	movi	v15.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	ldr	x9, [x20, #32]
	movi	v16.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	add	x9, x9, x1, lsl #2
	movi	v30.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #896]                  // 16-byte Folded Spill
	movi	v27.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #800]                  // 16-byte Folded Spill
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	stp	q0, q2, [sp, #928]              // 32-byte Folded Spill
	ldr	x10, [sp, #672]                 // 8-byte Folded Reload
	ldr	x11, [sp, #544]                 // 8-byte Folded Reload
	ldr	x3, [sp, #536]                  // 8-byte Folded Reload
.LBB2_158:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_156 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	str	q3, [sp, #880]                  // 16-byte Folded Spill
	str	q1, [sp, #912]                  // 16-byte Folded Spill
	ldp	q1, q0, [x9, #-32]
	ldr	s4, [x11, x8]
	fmla	v15.4s, v1.4s, v4.s[0]
	fmla	v9.4s, v0.4s, v4.s[0]
	ldp	q3, q2, [x9]
	fmla	v29.4s, v3.4s, v4.s[0]
	fmla	v21.4s, v2.4s, v4.s[0]
	ldr	s4, [x16, x8]
	fmla	v16.4s, v1.4s, v4.s[0]
	fmla	v13.4s, v0.4s, v4.s[0]
	fmla	v25.4s, v3.4s, v4.s[0]
	fmla	v23.4s, v2.4s, v4.s[0]
	ldr	s4, [x15, x8]
	fmla	v28.4s, v1.4s, v4.s[0]
	fmla	v31.4s, v0.4s, v4.s[0]
	fmla	v30.4s, v3.4s, v4.s[0]
	fmla	v22.4s, v2.4s, v4.s[0]
	ldr	s4, [x14, x8]
	fmla	v19.4s, v1.4s, v4.s[0]
	fmla	v11.4s, v0.4s, v4.s[0]
	fmla	v26.4s, v3.4s, v4.s[0]
	fmla	v18.4s, v2.4s, v4.s[0]
	ldr	s4, [x12, x8]
	fmla	v6.4s, v1.4s, v4.s[0]
	fmla	v10.4s, v0.4s, v4.s[0]
	fmla	v24.4s, v3.4s, v4.s[0]
	fmla	v5.4s, v2.4s, v4.s[0]
	ldr	s4, [x6, x8]
	fmla	v7.4s, v1.4s, v4.s[0]
	fmla	v12.4s, v0.4s, v4.s[0]
	fmla	v8.4s, v3.4s, v4.s[0]
	fmla	v20.4s, v2.4s, v4.s[0]
	ldr	s4, [x3, x8]
	ldr	q17, [sp, #896]                 // 16-byte Folded Reload
	fmla	v17.4s, v1.4s, v4.s[0]
	str	q17, [sp, #896]                 // 16-byte Folded Spill
	fmla	v27.4s, v0.4s, v4.s[0]
	ldr	q17, [sp, #800]                 // 16-byte Folded Reload
	fmla	v17.4s, v3.4s, v4.s[0]
	str	q17, [sp, #800]                 // 16-byte Folded Spill
	mov	v17.16b, v7.16b
	mov	v7.16b, v19.16b
	mov	v19.16b, v6.16b
	mov	v6.16b, v14.16b
	mov	v14.16b, v28.16b
	mov	v28.16b, v27.16b
	mov	v27.16b, v16.16b
	mov	v16.16b, v12.16b
	mov	v12.16b, v11.16b
	mov	v11.16b, v15.16b
	mov	v15.16b, v10.16b
	mov	v10.16b, v9.16b
	mov	v9.16b, v13.16b
	mov	v13.16b, v8.16b
	mov	v8.16b, v31.16b
	mov	v31.16b, v30.16b
	mov	v30.16b, v26.16b
	mov	v26.16b, v29.16b
	mov	v29.16b, v25.16b
	mov	v25.16b, v24.16b
	mov	v24.16b, v23.16b
	mov	v23.16b, v22.16b
	mov	v22.16b, v21.16b
	mov	v21.16b, v20.16b
	mov	v20.16b, v18.16b
	mov	v18.16b, v5.16b
	ldr	q5, [sp, #944]                  // 16-byte Folded Reload
	fmla	v5.4s, v2.4s, v4.s[0]
	str	q5, [sp, #944]                  // 16-byte Folded Spill
	mov	v5.16b, v18.16b
	mov	v18.16b, v20.16b
	mov	v20.16b, v21.16b
	mov	v21.16b, v22.16b
	mov	v22.16b, v23.16b
	mov	v23.16b, v24.16b
	mov	v24.16b, v25.16b
	mov	v25.16b, v29.16b
	mov	v29.16b, v26.16b
	mov	v26.16b, v30.16b
	mov	v30.16b, v31.16b
	mov	v31.16b, v8.16b
	mov	v8.16b, v13.16b
	mov	v13.16b, v9.16b
	mov	v9.16b, v10.16b
	mov	v10.16b, v15.16b
	mov	v15.16b, v11.16b
	mov	v11.16b, v12.16b
	mov	v12.16b, v16.16b
	mov	v16.16b, v27.16b
	mov	v27.16b, v28.16b
	mov	v28.16b, v14.16b
	mov	v14.16b, v6.16b
	mov	v6.16b, v19.16b
	mov	v19.16b, v7.16b
	mov	v7.16b, v17.16b
	ldr	s4, [x17, x8]
	ldr	q17, [sp, #912]                 // 16-byte Folded Reload
	fmla	v17.4s, v1.4s, v4.s[0]
	str	q17, [sp, #912]                 // 16-byte Folded Spill
	fmla	v14.4s, v0.4s, v4.s[0]
	ldr	q0, [sp, #880]                  // 16-byte Folded Reload
	fmla	v0.4s, v3.4s, v4.s[0]
	str	q0, [sp, #880]                  // 16-byte Folded Spill
	ldr	q3, [sp, #880]                  // 16-byte Folded Reload
	ldp	q1, q0, [sp, #912]              // 32-byte Folded Reload
	fmla	v0.4s, v2.4s, v4.s[0]
	str	q0, [sp, #928]                  // 16-byte Folded Spill
	add	x8, x8, #4
	add	x9, x9, x10
	cmp	x13, x8
	b.ne	.LBB2_158
	b	.LBB2_160
.LBB2_159:                              //   in Loop: Header=BB2_156 Depth=2
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	stp	q2, q0, [sp, #928]              // 32-byte Folded Spill
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #800]                  // 16-byte Folded Spill
	movi	v27.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #896]                  // 16-byte Folded Spill
	movi	v20.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
	movi	v9.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	ldr	x10, [sp, #672]                 // 8-byte Folded Reload
.LBB2_160:                              //   in Loop: Header=BB2_156 Depth=2
	str	q1, [sp, #912]                  // 16-byte Folded Spill
	ldr	q17, [sp, #800]                 // 16-byte Folded Reload
	mov	v1.16b, v7.16b
	mov	v0.16b, v19.16b
	ldr	x8, [sp, #744]                  // 8-byte Folded Reload
	cmp	w8, #1
	str	q16, [sp, #880]                 // 16-byte Folded Spill
	stp	q15, q27, [sp, #832]            // 32-byte Folded Spill
	str	q12, [sp, #816]                 // 16-byte Folded Spill
	b.lt	.LBB2_163
// %bb.161:                             //   in Loop: Header=BB2_156 Depth=2
	ldr	x3, [sp, #568]                  // 8-byte Folded Reload
	ldr	x16, [sp, #608]                 // 8-byte Folded Reload
	ldr	x11, [x20, #32]
	mov	x9, x10
	ldr	x17, [sp, #648]                 // 8-byte Folded Reload
	ldr	x14, [sp, #552]                 // 8-byte Folded Reload
	ldr	x10, [sp, #768]                 // 8-byte Folded Reload
	add	x13, x11, x10, lsl #2
	mov	x10, x9
	ldr	x6, [sp, #640]                  // 8-byte Folded Reload
	ldr	x15, [sp, #592]                 // 8-byte Folded Reload
	ldr	x11, [sp, #632]                 // 8-byte Folded Reload
	ldr	x9, [sp, #576]                  // 8-byte Folded Reload
	ldr	x12, [sp, #760]                 // 8-byte Folded Reload
	mov	v27.16b, v17.16b
	mov	v7.16b, v14.16b
	mov	v14.16b, v28.16b
	mov	v28.16b, v3.16b
	mov	v15.16b, v7.16b
	mov	v7.16b, v10.16b
	mov	v10.16b, v11.16b
	mov	v4.16b, v9.16b
	mov	v9.16b, v7.16b
	mov	v17.16b, v8.16b
	mov	v8.16b, v4.16b
	mov	v4.16b, v31.16b
	mov	v31.16b, v13.16b
	mov	v16.16b, v30.16b
	mov	v30.16b, v4.16b
	mov	v7.16b, v29.16b
	mov	v29.16b, v17.16b
	mov	v4.16b, v26.16b
	mov	v17.16b, v16.16b
	mov	v16.16b, v25.16b
	mov	v25.16b, v17.16b
	mov	v17.16b, v26.16b
	mov	v4.16b, v24.16b
	mov	v24.16b, v26.16b
	mov	v17.16b, v7.16b
	mov	v7.16b, v23.16b
	mov	v23.16b, v17.16b
	mov	v19.16b, v22.16b
	mov	v22.16b, v16.16b
	mov	v16.16b, v4.16b
	mov	v4.16b, v21.16b
	mov	v21.16b, v16.16b
	mov	v16.16b, v20.16b
	mov	v20.16b, v7.16b
	mov	v11.16b, v4.16b
	mov	v17.16b, v18.16b
	mov	v26.16b, v5.16b
	mov	v12.16b, v6.16b
	mov	v7.16b, v0.16b
	mov	v6.16b, v1.16b
	ldr	q13, [sp, #912]                 // 16-byte Folded Reload
.LBB2_162:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_156 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q3, q2, [x13, #-32]
	ldp	q1, q0, [x13]
	ld1r	{ v4.4s }, [x3], #4
	ldr	q5, [sp, #832]                  // 16-byte Folded Reload
	fmla	v5.4s, v3.4s, v4.4s
	str	q5, [sp, #832]                  // 16-byte Folded Spill
	fmla	v8.4s, v2.4s, v4.4s
	fmla	v23.4s, v1.4s, v4.4s
	fmla	v11.4s, v0.4s, v4.4s
	ld1r	{ v4.4s }, [x16], #4
	ldr	q5, [sp, #880]                  // 16-byte Folded Reload
	fmla	v5.4s, v3.4s, v4.4s
	str	q5, [sp, #880]                  // 16-byte Folded Spill
	fmla	v31.4s, v2.4s, v4.4s
	fmla	v22.4s, v1.4s, v4.4s
	ld1r	{ v5.4s }, [x17], #4
	fmla	v20.4s, v0.4s, v4.4s
	fmla	v14.4s, v3.4s, v5.4s
	fmla	v30.4s, v2.4s, v5.4s
	ld1r	{ v4.4s }, [x14], #4
	fmla	v25.4s, v1.4s, v5.4s
	fmla	v19.4s, v0.4s, v5.4s
	fmla	v7.4s, v3.4s, v4.4s
	fmla	v10.4s, v2.4s, v4.4s
	fmla	v24.4s, v1.4s, v4.4s
	fmla	v17.4s, v0.4s, v4.4s
	ld1r	{ v4.4s }, [x6], #4
	fmla	v12.4s, v3.4s, v4.4s
	str	q12, [sp, #912]                 // 16-byte Folded Spill
	fmla	v9.4s, v2.4s, v4.4s
	fmla	v21.4s, v1.4s, v4.4s
	ld1r	{ v5.4s }, [x15], #4
	fmla	v26.4s, v0.4s, v4.4s
	fmla	v6.4s, v3.4s, v5.4s
	ldr	q4, [sp, #816]                  // 16-byte Folded Reload
	fmla	v4.4s, v2.4s, v5.4s
	str	q4, [sp, #816]                  // 16-byte Folded Spill
	ld1r	{ v4.4s }, [x11], #4
	fmla	v29.4s, v1.4s, v5.4s
	fmla	v16.4s, v0.4s, v5.4s
	mov	v12.16b, v17.16b
	mov	v18.16b, v11.16b
	mov	v11.16b, v13.16b
	mov	v13.16b, v6.16b
	ldp	q5, q6, [sp, #928]              // 32-byte Folded Reload
	mov	v17.16b, v7.16b
	mov	v7.16b, v28.16b
	mov	v28.16b, v27.16b
	mov	v27.16b, v14.16b
	mov	v14.16b, v16.16b
	ldr	q16, [sp, #896]                 // 16-byte Folded Reload
	fmla	v16.4s, v3.4s, v4.4s
	str	q16, [sp, #896]                 // 16-byte Folded Spill
	mov	v16.16b, v19.16b
	mov	v19.16b, v20.16b
	mov	v20.16b, v21.16b
	mov	v21.16b, v22.16b
	mov	v22.16b, v23.16b
	mov	v23.16b, v24.16b
	mov	v24.16b, v25.16b
	mov	v25.16b, v29.16b
	mov	v29.16b, v30.16b
	mov	v30.16b, v31.16b
	mov	v31.16b, v8.16b
	mov	v8.16b, v9.16b
	mov	v9.16b, v10.16b
	ldr	q10, [sp, #848]                 // 16-byte Folded Reload
	fmla	v10.4s, v2.4s, v4.4s
	str	q10, [sp, #848]                 // 16-byte Folded Spill
	mov	v10.16b, v9.16b
	mov	v9.16b, v8.16b
	mov	v8.16b, v31.16b
	mov	v31.16b, v30.16b
	mov	v30.16b, v29.16b
	mov	v29.16b, v25.16b
	mov	v25.16b, v24.16b
	mov	v24.16b, v23.16b
	mov	v23.16b, v22.16b
	mov	v22.16b, v21.16b
	mov	v21.16b, v20.16b
	mov	v20.16b, v19.16b
	mov	v19.16b, v16.16b
	mov	v16.16b, v14.16b
	mov	v14.16b, v27.16b
	mov	v27.16b, v28.16b
	mov	v28.16b, v7.16b
	mov	v7.16b, v17.16b
	fmla	v27.4s, v1.4s, v4.4s
	fmla	v6.4s, v0.4s, v4.4s
	str	q6, [sp, #944]                  // 16-byte Folded Spill
	mov	v6.16b, v13.16b
	mov	v13.16b, v11.16b
	mov	v11.16b, v18.16b
	mov	v17.16b, v12.16b
	ldr	q12, [sp, #912]                 // 16-byte Folded Reload
	ld1r	{ v4.4s }, [x9], #4
	fmla	v13.4s, v3.4s, v4.4s
	fmla	v15.4s, v2.4s, v4.4s
	fmla	v28.4s, v1.4s, v4.4s
	fmla	v5.4s, v0.4s, v4.4s
	str	q5, [sp, #928]                  // 16-byte Folded Spill
	subs	x8, x8, #1
	add	x13, x13, x10
	b.ne	.LBB2_162
	b	.LBB2_164
.LBB2_163:                              //   in Loop: Header=BB2_156 Depth=2
	ldr	x12, [sp, #760]                 // 8-byte Folded Reload
	mov	v27.16b, v17.16b
	mov	v7.16b, v14.16b
	mov	v14.16b, v28.16b
	mov	v28.16b, v3.16b
	mov	v15.16b, v7.16b
	mov	v7.16b, v10.16b
	mov	v10.16b, v11.16b
	mov	v4.16b, v9.16b
	mov	v9.16b, v7.16b
	mov	v17.16b, v8.16b
	mov	v8.16b, v4.16b
	mov	v4.16b, v31.16b
	mov	v31.16b, v13.16b
	mov	v16.16b, v30.16b
	mov	v30.16b, v4.16b
	mov	v7.16b, v29.16b
	mov	v29.16b, v17.16b
	mov	v4.16b, v26.16b
	mov	v17.16b, v16.16b
	mov	v16.16b, v25.16b
	mov	v25.16b, v17.16b
	mov	v17.16b, v26.16b
	mov	v4.16b, v24.16b
	mov	v24.16b, v26.16b
	mov	v17.16b, v7.16b
	mov	v7.16b, v23.16b
	mov	v23.16b, v17.16b
	mov	v19.16b, v22.16b
	mov	v22.16b, v16.16b
	mov	v16.16b, v4.16b
	mov	v4.16b, v21.16b
	mov	v21.16b, v16.16b
	mov	v16.16b, v20.16b
	mov	v20.16b, v7.16b
	mov	v11.16b, v4.16b
	mov	v17.16b, v18.16b
	mov	v26.16b, v5.16b
	mov	v12.16b, v6.16b
	mov	v7.16b, v0.16b
	mov	v6.16b, v1.16b
	ldr	q13, [sp, #912]                 // 16-byte Folded Reload
.LBB2_164:                              //   in Loop: Header=BB2_156 Depth=2
	str	q17, [sp, #800]                 // 16-byte Folded Spill
	str	q16, [sp, #912]                 // 16-byte Folded Spill
	mov	v5.16b, v7.16b
	mov	v4.16b, v14.16b
	mov	v7.16b, v28.16b
	mov	v3.16b, v27.16b
	mov	x8, xzr
	mov	x9, x30
	add	x10, sp, #1456
	add	x15, sp, #1440
	add	x16, sp, #1424
	add	x17, sp, #1408
	mov	w3, #16384
	mov	v17.16b, v26.16b
	mov	v16.16b, v19.16b
	mov	v18.16b, v20.16b
	mov	v19.16b, v21.16b
	mov	v20.16b, v22.16b
	mov	v21.16b, v23.16b
	mov	v22.16b, v24.16b
	mov	v23.16b, v25.16b
	mov	v24.16b, v29.16b
	mov	v25.16b, v30.16b
	mov	v26.16b, v31.16b
	mov	v27.16b, v8.16b
	mov	v28.16b, v9.16b
	mov	v29.16b, v10.16b
	ldp	q30, q14, [sp, #816]            // 32-byte Folded Reload
	ldr	q31, [sp, #848]                 // 16-byte Folded Reload
	mov	v8.16b, v15.16b
	mov	v15.16b, v12.16b
	ldp	q9, q12, [sp, #880]             // 32-byte Folded Reload
	b	.LBB2_168
.LBB2_165:                              //   in Loop: Header=BB2_168 Depth=3
	str	q12, [sp, #1344]
	lsl	w11, w8, #2
	and	x11, x11, #0xc
	add	x13, sp, #1360
	orr	x13, x13, x11
	add	x14, sp, #1344
	orr	x11, x14, x11
	ldr	s0, [x11]
	ldr	s1, [x20, #80]
	str	q13, [sp, #1360]
	fmul	s0, s0, s1
	ldr	s2, [x13]
	fmul	s1, s2, s1
.LBB2_166:                              //   in Loop: Header=BB2_168 Depth=3
	mov	w11, #20480
	str	s0, [x9, x11]
	mov	w11, #28672
	str	s1, [x9, x11]
.LBB2_167:                              //   in Loop: Header=BB2_168 Depth=3
	add	x8, x8, #1
	add	x9, x9, #4
	cmp	x8, #4
	b.eq	.LBB2_180
.LBB2_168:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_156 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	add	x11, x7, x8
	cmp	x11, x25
	b.ge	.LBB2_167
// %bb.169:                             //   in Loop: Header=BB2_168 Depth=3
	cmp	x11, x0
	b.ge	.LBB2_171
// %bb.170:                             //   in Loop: Header=BB2_168 Depth=3
	str	q14, [sp, #1440]
	lsl	w13, w8, #2
	and	x13, x13, #0xc
	orr	x14, x10, x13
	orr	x13, x15, x13
	ldr	s0, [x13]
	ldr	s1, [x20, #80]
	str	q9, [sp, #1456]
	fmul	s0, s0, s1
	ldr	s2, [x14]
	fmul	s1, s2, s1
	b	.LBB2_172
.LBB2_171:                              //   in Loop: Header=BB2_168 Depth=3
	mov	w13, #-8388608
	fmov	s0, w13
	fmov	s1, s0
.LBB2_172:                              //   in Loop: Header=BB2_168 Depth=3
	str	s0, [x9]
	cmp	x11, x4
	str	s1, [x9, #8192]
	b.ge	.LBB2_174
// %bb.173:                             //   in Loop: Header=BB2_168 Depth=3
	str	q4, [sp, #1408]
	lsl	w13, w8, #2
	and	x13, x13, #0xc
	orr	x14, x16, x13
	orr	x13, x17, x13
	ldr	s0, [x13]
	ldr	s1, [x20, #80]
	str	q5, [sp, #1424]
	fmul	s0, s0, s1
	ldr	s2, [x14]
	fmul	s1, s2, s1
	b	.LBB2_175
.LBB2_174:                              //   in Loop: Header=BB2_168 Depth=3
	mov	w13, #-8388608
	fmov	s0, w13
	fmov	s1, s0
.LBB2_175:                              //   in Loop: Header=BB2_168 Depth=3
	str	s0, [x9, x3]
	cmp	x11, x2
	mov	w13, #24576
	str	s1, [x9, x13]
	b.ge	.LBB2_177
// %bb.176:                             //   in Loop: Header=BB2_168 Depth=3
	str	q15, [sp, #1376]
	lsl	w13, w8, #2
	and	x13, x13, #0xc
	add	x14, sp, #1392
	orr	x14, x14, x13
	add	x6, sp, #1376
	orr	x13, x6, x13
	ldr	s0, [x13]
	ldr	s1, [x20, #80]
	str	q6, [sp, #1392]
	fmul	s0, s0, s1
	ldr	s2, [x14]
	fmul	s1, s2, s1
	b	.LBB2_178
.LBB2_177:                              //   in Loop: Header=BB2_168 Depth=3
	mov	w13, #-8388608
	fmov	s0, w13
	fmov	s1, s0
.LBB2_178:                              //   in Loop: Header=BB2_168 Depth=3
	str	s0, [x9, #4096]
	cmp	x11, x5
	str	s1, [x9, #12288]
	b.lt	.LBB2_165
// %bb.179:                             //   in Loop: Header=BB2_168 Depth=3
	mov	w11, #-8388608
	fmov	s0, w11
	fmov	s1, s0
	b	.LBB2_166
.LBB2_180:                              //   in Loop: Header=BB2_156 Depth=2
	mov	x8, xzr
	mov	w9, #16400
	add	x10, sp, #1328
	add	x16, sp, #1312
	add	x17, sp, #1296
	add	x3, sp, #1280
	ldr	q4, [sp, #800]                  // 16-byte Folded Reload
	b	.LBB2_184
.LBB2_181:                              //   in Loop: Header=BB2_184 Depth=3
	str	q31, [sp, #1216]
	lsl	w11, w8, #2
	and	x11, x11, #0xc
	add	x13, sp, #1232
	orr	x13, x13, x11
	add	x14, sp, #1216
	orr	x11, x14, x11
	ldr	s0, [x11]
	ldr	s1, [x20, #80]
	str	q8, [sp, #1232]
	fmul	s0, s0, s1
	ldr	s2, [x13]
	fmul	s1, s2, s1
.LBB2_182:                              //   in Loop: Header=BB2_184 Depth=3
	add	x11, x30, x9
	str	s0, [x11, #4096]
	str	s1, [x11, #12288]
.LBB2_183:                              //   in Loop: Header=BB2_184 Depth=3
	add	x8, x8, #1
	add	x9, x9, #4
	cmp	x8, #4
	b.eq	.LBB2_196
.LBB2_184:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_156 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	add	x11, x7, x8
	add	x11, x11, #4
	cmp	x11, x25
	b.ge	.LBB2_183
// %bb.185:                             //   in Loop: Header=BB2_184 Depth=3
	cmp	x11, x0
	b.ge	.LBB2_187
// %bb.186:                             //   in Loop: Header=BB2_184 Depth=3
	str	q27, [sp, #1312]
	lsl	w13, w8, #2
	and	x13, x13, #0xc
	orr	x14, x10, x13
	orr	x13, x16, x13
	ldr	s0, [x13]
	ldr	s1, [x20, #80]
	str	q26, [sp, #1328]
	fmul	s0, s0, s1
	ldr	s2, [x14]
	fmul	s1, s2, s1
	b	.LBB2_188
.LBB2_187:                              //   in Loop: Header=BB2_184 Depth=3
	mov	w13, #-8388608
	fmov	s0, w13
	fmov	s1, s0
.LBB2_188:                              //   in Loop: Header=BB2_184 Depth=3
	lsl	x13, x8, #2
	add	x14, x30, x13
	str	s0, [x14, #16]
	str	s1, [x26, x13]
	cmp	x11, x4
	b.ge	.LBB2_190
// %bb.189:                             //   in Loop: Header=BB2_184 Depth=3
	str	q25, [sp, #1280]
	lsl	w14, w8, #2
	and	x14, x14, #0xc
	orr	x15, x17, x14
	orr	x14, x3, x14
	ldr	s0, [x14]
	ldr	s1, [x20, #80]
	str	q29, [sp, #1296]
	fmul	s0, s0, s1
	ldr	s2, [x15]
	fmul	s1, s2, s1
	b	.LBB2_191
.LBB2_190:                              //   in Loop: Header=BB2_184 Depth=3
	mov	w14, #-8388608
	fmov	s0, w14
	fmov	s1, s0
.LBB2_191:                              //   in Loop: Header=BB2_184 Depth=3
	add	x14, x30, x9
	str	s0, [x14]
	str	s1, [x14, #8192]
	cmp	x11, x2
	b.ge	.LBB2_193
// %bb.192:                             //   in Loop: Header=BB2_184 Depth=3
	str	q28, [sp, #1248]
	lsl	w14, w8, #2
	and	x14, x14, #0xc
	add	x15, sp, #1264
	orr	x15, x15, x14
	add	x6, sp, #1248
	orr	x14, x6, x14
	ldr	s0, [x14]
	ldr	s1, [x20, #80]
	str	q30, [sp, #1264]
	fmul	s0, s0, s1
	ldr	s2, [x15]
	fmul	s1, s2, s1
	b	.LBB2_194
.LBB2_193:                              //   in Loop: Header=BB2_184 Depth=3
	mov	w14, #-8388608
	fmov	s0, w14
	fmov	s1, s0
.LBB2_194:                              //   in Loop: Header=BB2_184 Depth=3
	str	s0, [x22, x13]
	cmp	x11, x5
	str	s1, [x28, x13]
	b.lt	.LBB2_181
// %bb.195:                             //   in Loop: Header=BB2_184 Depth=3
	mov	w11, #-8388608
	fmov	s0, w11
	fmov	s1, s0
	b	.LBB2_182
.LBB2_196:                              //   in Loop: Header=BB2_156 Depth=2
	mov	x8, xzr
	mov	w9, #16416
	ldr	q30, [sp, #656]                 // 16-byte Folded Reload
	mvni	v27.4s, #127, msl #16
	movi	v28.4s, #63, lsl #24
	movi	v29.4s, #191, lsl #24
	movi	v31.4s, #67, lsl #24
	add	x10, sp, #1200
	add	x16, sp, #1184
	add	x17, sp, #1168
	add	x3, sp, #1152
	b	.LBB2_200
.LBB2_197:                              //   in Loop: Header=BB2_200 Depth=3
	str	q3, [sp, #1088]
	lsl	w11, w8, #2
	and	x11, x11, #0xc
	add	x13, sp, #1104
	orr	x13, x13, x11
	add	x14, sp, #1088
	orr	x11, x14, x11
	ldr	s0, [x11]
	ldr	s1, [x20, #80]
	str	q7, [sp, #1104]
	fmul	s0, s0, s1
	ldr	s2, [x13]
	fmul	s1, s2, s1
.LBB2_198:                              //   in Loop: Header=BB2_200 Depth=3
	add	x11, x30, x9
	str	s0, [x11, #4096]
	str	s1, [x11, #12288]
.LBB2_199:                              //   in Loop: Header=BB2_200 Depth=3
	add	x8, x8, #1
	add	x9, x9, #4
	cmp	x8, #4
	b.eq	.LBB2_212
.LBB2_200:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_156 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	add	x11, x1, x8
	cmp	x11, x25
	b.ge	.LBB2_199
// %bb.201:                             //   in Loop: Header=BB2_200 Depth=3
	cmp	x11, x0
	b.ge	.LBB2_203
// %bb.202:                             //   in Loop: Header=BB2_200 Depth=3
	str	q21, [sp, #1184]
	lsl	w13, w8, #2
	and	x13, x13, #0xc
	orr	x14, x10, x13
	orr	x13, x16, x13
	ldr	s0, [x13]
	ldr	s1, [x20, #80]
	str	q20, [sp, #1200]
	fmul	s0, s0, s1
	ldr	s2, [x14]
	fmul	s1, s2, s1
	b	.LBB2_204
.LBB2_203:                              //   in Loop: Header=BB2_200 Depth=3
	mov	w13, #-8388608
	fmov	s0, w13
	fmov	s1, s0
.LBB2_204:                              //   in Loop: Header=BB2_200 Depth=3
	lsl	x13, x8, #2
	add	x14, x30, x13
	str	s0, [x14, #32]
	str	s1, [x23, x13]
	cmp	x11, x4
	b.ge	.LBB2_206
// %bb.205:                             //   in Loop: Header=BB2_200 Depth=3
	str	q23, [sp, #1152]
	lsl	w14, w8, #2
	and	x14, x14, #0xc
	orr	x15, x17, x14
	orr	x14, x3, x14
	ldr	s0, [x14]
	ldr	s1, [x20, #80]
	str	q22, [sp, #1168]
	fmul	s0, s0, s1
	ldr	s2, [x15]
	fmul	s1, s2, s1
	b	.LBB2_207
.LBB2_206:                              //   in Loop: Header=BB2_200 Depth=3
	mov	w14, #-8388608
	fmov	s0, w14
	fmov	s1, s0
.LBB2_207:                              //   in Loop: Header=BB2_200 Depth=3
	add	x14, x30, x9
	str	s0, [x14]
	str	s1, [x14, #8192]
	cmp	x11, x2
	b.ge	.LBB2_209
// %bb.208:                             //   in Loop: Header=BB2_200 Depth=3
	str	q19, [sp, #1120]
	lsl	w14, w8, #2
	and	x14, x14, #0xc
	add	x15, sp, #1136
	orr	x15, x15, x14
	add	x6, sp, #1120
	orr	x14, x6, x14
	ldr	s0, [x14]
	ldr	s1, [x20, #80]
	str	q24, [sp, #1136]
	fmul	s0, s0, s1
	ldr	s2, [x15]
	fmul	s1, s2, s1
	b	.LBB2_210
.LBB2_209:                              //   in Loop: Header=BB2_200 Depth=3
	mov	w14, #-8388608
	fmov	s0, w14
	fmov	s1, s0
.LBB2_210:                              //   in Loop: Header=BB2_200 Depth=3
	str	s0, [x12, x13]
	cmp	x11, x5
	str	s1, [x19, x13]
	b.lt	.LBB2_197
// %bb.211:                             //   in Loop: Header=BB2_200 Depth=3
	mov	w11, #-8388608
	fmov	s0, w11
	fmov	s1, s0
	b	.LBB2_198
.LBB2_212:                              //   in Loop: Header=BB2_156 Depth=2
	mov	x8, xzr
	mov	w9, #16432
	add	x10, sp, #1072
	add	x16, sp, #1056
	add	x17, sp, #1040
	add	x3, sp, #1024
	ldr	q3, [sp, #912]                  // 16-byte Folded Reload
	b	.LBB2_216
.LBB2_213:                              //   in Loop: Header=BB2_216 Depth=3
	ldp	q2, q0, [sp, #928]              // 32-byte Folded Reload
	str	q0, [sp, #960]
	lsl	w11, w8, #2
	and	x11, x11, #0xc
	add	x13, sp, #976
	orr	x13, x13, x11
	add	x14, sp, #960
	orr	x11, x14, x11
	ldr	s0, [x11]
	ldr	s1, [x20, #80]
	str	q2, [sp, #976]
	fmul	s0, s0, s1
	ldr	s2, [x13]
	fmul	s1, s2, s1
.LBB2_214:                              //   in Loop: Header=BB2_216 Depth=3
	add	x11, x30, x9
	str	s0, [x11, #4096]
	str	s1, [x11, #12288]
.LBB2_215:                              //   in Loop: Header=BB2_216 Depth=3
	add	x8, x8, #1
	add	x9, x9, #4
	cmp	x8, #4
	b.eq	.LBB2_155
.LBB2_216:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_156 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	add	x11, x7, x8
	add	x11, x11, #12
	cmp	x11, x25
	b.ge	.LBB2_215
// %bb.217:                             //   in Loop: Header=BB2_216 Depth=3
	cmp	x11, x0
	b.ge	.LBB2_219
// %bb.218:                             //   in Loop: Header=BB2_216 Depth=3
	str	q11, [sp, #1056]
	lsl	w13, w8, #2
	and	x13, x13, #0xc
	orr	x14, x10, x13
	orr	x13, x16, x13
	ldr	s0, [x13]
	ldr	s1, [x20, #80]
	str	q18, [sp, #1072]
	fmul	s0, s0, s1
	ldr	s2, [x14]
	fmul	s1, s2, s1
	b	.LBB2_220
.LBB2_219:                              //   in Loop: Header=BB2_216 Depth=3
	mov	w13, #-8388608
	fmov	s0, w13
	fmov	s1, s0
.LBB2_220:                              //   in Loop: Header=BB2_216 Depth=3
	lsl	x13, x8, #2
	add	x14, x30, x13
	str	s0, [x14, #48]
	ldr	x14, [sp, #776]                 // 8-byte Folded Reload
	str	s1, [x14, x13]
	cmp	x11, x4
	b.ge	.LBB2_222
// %bb.221:                             //   in Loop: Header=BB2_216 Depth=3
	str	q16, [sp, #1024]
	lsl	w14, w8, #2
	and	x14, x14, #0xc
	orr	x15, x17, x14
	orr	x14, x3, x14
	ldr	s0, [x14]
	ldr	s1, [x20, #80]
	str	q4, [sp, #1040]
	fmul	s0, s0, s1
	ldr	s2, [x15]
	fmul	s1, s2, s1
	b	.LBB2_223
.LBB2_222:                              //   in Loop: Header=BB2_216 Depth=3
	mov	w14, #-8388608
	fmov	s0, w14
	fmov	s1, s0
.LBB2_223:                              //   in Loop: Header=BB2_216 Depth=3
	add	x14, x30, x9
	str	s0, [x14]
	str	s1, [x14, #8192]
	cmp	x11, x2
	b.ge	.LBB2_225
// %bb.224:                             //   in Loop: Header=BB2_216 Depth=3
	str	q17, [sp, #992]
	lsl	w14, w8, #2
	and	x14, x14, #0xc
	add	x15, sp, #1008
	orr	x15, x15, x14
	add	x6, sp, #992
	orr	x14, x6, x14
	ldr	s0, [x14]
	ldr	s1, [x20, #80]
	str	q3, [sp, #1008]
	fmul	s0, s0, s1
	ldr	s2, [x15]
	fmul	s1, s2, s1
	b	.LBB2_226
.LBB2_225:                              //   in Loop: Header=BB2_216 Depth=3
	mov	w14, #-8388608
	fmov	s0, w14
	fmov	s1, s0
.LBB2_226:                              //   in Loop: Header=BB2_216 Depth=3
	ldr	x14, [sp, #792]                 // 8-byte Folded Reload
	str	s0, [x14, x13]
	cmp	x11, x5
	ldr	x11, [sp, #784]                 // 8-byte Folded Reload
	str	s1, [x11, x13]
	b.lt	.LBB2_213
// %bb.227:                             //   in Loop: Header=BB2_216 Depth=3
	mov	w11, #-8388608
	fmov	s0, w11
	fmov	s1, s0
	b	.LBB2_214
.LBB2_228:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x16, [sp, #464]                 // 8-byte Folded Reload
	cmp	w16, w27
	add	x17, sp, #1480
	ldp	x1, x0, [sp, #496]              // 16-byte Folded Reload
	ldr	x2, [sp, #352]                  // 8-byte Folded Reload
	ldp	x5, x3, [sp, #320]              // 16-byte Folded Reload
	mov	w15, #-8388608
	mov	w6, #2139095040
	mov	w7, #3472
	movk	w7, #14625, lsl #16
	mov	w19, #35379
	movk	w19, #15023, lsl #16
	mov	w22, #38510
	movk	w22, #15389, lsl #16
	ldr	x11, [sp, #512]                 // 8-byte Folded Reload
	b.ge	.LBB2_241
// %bb.229:                             //   in Loop: Header=BB2_7 Depth=1
	sxtw	x8, w16
	sub	x9, x25, x8
	cmp	x9, #8
	b.lo	.LBB2_239
// %bb.230:                             //   in Loop: Header=BB2_7 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_232
// %bb.231:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	b	.LBB2_234
.LBB2_232:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #144]                 // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_233:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14]
	stp	q27, q27, [x14, #32]
	stp	q27, q27, [x14, #-64]
	add	x12, x12, #32
	subs	x13, x13, #4
	stp	q27, q27, [x14, #-32]
	add	x14, x14, #128
	b.ne	.LBB2_233
.LBB2_234:                              //   in Loop: Header=BB2_7 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_237
// %bb.235:                             //   in Loop: Header=BB2_7 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #80]                  // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_236:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_236
.LBB2_237:                              //   in Loop: Header=BB2_7 Depth=1
	cmp	x9, x10
	ldr	x11, [sp, #512]                 // 8-byte Folded Reload
	b.eq	.LBB2_241
// %bb.238:                             //   in Loop: Header=BB2_7 Depth=1
	add	x8, x10, x8
.LBB2_239:                              //   in Loop: Header=BB2_7 Depth=1
	sub	x9, x25, x8
	add	x8, x17, x8, lsl #2
.LBB2_240:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_240
.LBB2_241:                              //   in Loop: Header=BB2_7 Depth=1
	cmp	w11, w27
	b.ge	.LBB2_254
// %bb.242:                             //   in Loop: Header=BB2_7 Depth=1
	sxtw	x8, w11
	sub	x9, x25, x8
	cmp	x9, #8
	b.lo	.LBB2_252
// %bb.243:                             //   in Loop: Header=BB2_7 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_245
// %bb.244:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	b	.LBB2_247
.LBB2_245:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #72]                  // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_246:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_246
.LBB2_247:                              //   in Loop: Header=BB2_7 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_250
// %bb.248:                             //   in Loop: Header=BB2_7 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #224]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_249:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_249
.LBB2_250:                              //   in Loop: Header=BB2_7 Depth=1
	cmp	x9, x10
	ldr	x11, [sp, #512]                 // 8-byte Folded Reload
	b.eq	.LBB2_254
// %bb.251:                             //   in Loop: Header=BB2_7 Depth=1
	add	x8, x10, x8
.LBB2_252:                              //   in Loop: Header=BB2_7 Depth=1
	sub	x9, x25, x8
	ldr	x10, [sp, #288]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_253:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_253
.LBB2_254:                              //   in Loop: Header=BB2_7 Depth=1
	cmp	w16, w27
	ldr	x4, [sp, #528]                  // 8-byte Folded Reload
	mov	w23, #22428
	movk	w23, #15715, lsl #16
	mov	w26, #65004
	movk	w26, #15989, lsl #16
	mov	w28, #29208
	movk	w28, #16177, lsl #16
	mov	w30, #-1021968384
	b.ge	.LBB2_267
// %bb.255:                             //   in Loop: Header=BB2_7 Depth=1
	mov	w8, w16
	sxtw	x8, w8
	sub	x9, x25, x8
	cmp	x9, #8
	b.lo	.LBB2_265
// %bb.256:                             //   in Loop: Header=BB2_7 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_258
// %bb.257:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	b	.LBB2_260
.LBB2_258:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #64]                  // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_259:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_259
.LBB2_260:                              //   in Loop: Header=BB2_7 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_263
// %bb.261:                             //   in Loop: Header=BB2_7 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #240]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_262:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_262
.LBB2_263:                              //   in Loop: Header=BB2_7 Depth=1
	cmp	x9, x10
	ldr	x11, [sp, #512]                 // 8-byte Folded Reload
	b.eq	.LBB2_267
// %bb.264:                             //   in Loop: Header=BB2_7 Depth=1
	add	x8, x10, x8
.LBB2_265:                              //   in Loop: Header=BB2_7 Depth=1
	sub	x9, x25, x8
	ldr	x10, [sp, #296]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_266:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_266
.LBB2_267:                              //   in Loop: Header=BB2_7 Depth=1
	cmp	w11, w27
	b.ge	.LBB2_280
// %bb.268:                             //   in Loop: Header=BB2_7 Depth=1
	mov	w8, w11
	sxtw	x8, w8
	sub	x9, x25, x8
	cmp	x9, #8
	b.lo	.LBB2_278
// %bb.269:                             //   in Loop: Header=BB2_7 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_271
// %bb.270:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	b	.LBB2_273
.LBB2_271:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #56]                  // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_272:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_272
.LBB2_273:                              //   in Loop: Header=BB2_7 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_276
// %bb.274:                             //   in Loop: Header=BB2_7 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #232]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_275:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_275
.LBB2_276:                              //   in Loop: Header=BB2_7 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_280
// %bb.277:                             //   in Loop: Header=BB2_7 Depth=1
	add	x8, x10, x8
.LBB2_278:                              //   in Loop: Header=BB2_7 Depth=1
	sub	x9, x25, x8
	ldr	x10, [sp, #280]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_279:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_279
.LBB2_280:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x8, [sp, #488]                  // 8-byte Folded Reload
	cmp	w8, w27
	b.ge	.LBB2_293
// %bb.281:                             //   in Loop: Header=BB2_7 Depth=1
	ldr	x8, [sp, #488]                  // 8-byte Folded Reload
	sxtw	x8, w8
	sub	x9, x25, x8
	cmp	x9, #8
	b.lo	.LBB2_291
// %bb.282:                             //   in Loop: Header=BB2_7 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_284
// %bb.283:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	b	.LBB2_286
.LBB2_284:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #48]                  // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_285:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_285
.LBB2_286:                              //   in Loop: Header=BB2_7 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_289
// %bb.287:                             //   in Loop: Header=BB2_7 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #112]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_288:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_288
.LBB2_289:                              //   in Loop: Header=BB2_7 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_293
// %bb.290:                             //   in Loop: Header=BB2_7 Depth=1
	add	x8, x10, x8
.LBB2_291:                              //   in Loop: Header=BB2_7 Depth=1
	sub	x9, x25, x8
	ldr	x10, [sp, #272]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_292:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_292
.LBB2_293:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x8, [sp, #480]                  // 8-byte Folded Reload
	cmp	w8, w27
	b.ge	.LBB2_306
// %bb.294:                             //   in Loop: Header=BB2_7 Depth=1
	ldr	x8, [sp, #480]                  // 8-byte Folded Reload
	sxtw	x8, w8
	sub	x9, x25, x8
	cmp	x9, #8
	b.lo	.LBB2_304
// %bb.295:                             //   in Loop: Header=BB2_7 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_297
// %bb.296:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	b	.LBB2_299
.LBB2_297:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #40]                  // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_298:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_298
.LBB2_299:                              //   in Loop: Header=BB2_7 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_302
// %bb.300:                             //   in Loop: Header=BB2_7 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #104]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_301:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_301
.LBB2_302:                              //   in Loop: Header=BB2_7 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_306
// %bb.303:                             //   in Loop: Header=BB2_7 Depth=1
	add	x8, x10, x8
.LBB2_304:                              //   in Loop: Header=BB2_7 Depth=1
	sub	x9, x25, x8
	ldr	x10, [sp, #256]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_305:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_305
.LBB2_306:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x8, [sp, #488]                  // 8-byte Folded Reload
	cmp	w8, w27
	b.ge	.LBB2_319
// %bb.307:                             //   in Loop: Header=BB2_7 Depth=1
                                        // kill: def $w8 killed $w8 killed $x8 def $x8
	sxtw	x8, w8
	sub	x9, x25, x8
	cmp	x9, #8
	b.lo	.LBB2_317
// %bb.308:                             //   in Loop: Header=BB2_7 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_310
// %bb.309:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	b	.LBB2_312
.LBB2_310:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #32]                  // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_311:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_311
.LBB2_312:                              //   in Loop: Header=BB2_7 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_315
// %bb.313:                             //   in Loop: Header=BB2_7 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #96]                  // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_314:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_314
.LBB2_315:                              //   in Loop: Header=BB2_7 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_319
// %bb.316:                             //   in Loop: Header=BB2_7 Depth=1
	add	x8, x10, x8
.LBB2_317:                              //   in Loop: Header=BB2_7 Depth=1
	sub	x9, x25, x8
	ldr	x10, [sp, #264]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_318:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_318
.LBB2_319:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	x8, [sp, #480]                  // 8-byte Folded Reload
	cmp	w8, w27
	b.ge	.LBB2_332
// %bb.320:                             //   in Loop: Header=BB2_7 Depth=1
                                        // kill: def $w8 killed $w8 killed $x8 def $x8
	sxtw	x8, w8
	sub	x9, x25, x8
	cmp	x9, #8
	b.lo	.LBB2_330
// %bb.321:                             //   in Loop: Header=BB2_7 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_323
// %bb.322:                             //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	b	.LBB2_325
.LBB2_323:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #24]                  // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_324:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_324
.LBB2_325:                              //   in Loop: Header=BB2_7 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_328
// %bb.326:                             //   in Loop: Header=BB2_7 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #88]                  // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_327:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_327
.LBB2_328:                              //   in Loop: Header=BB2_7 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_332
// %bb.329:                             //   in Loop: Header=BB2_7 Depth=1
	add	x8, x10, x8
.LBB2_330:                              //   in Loop: Header=BB2_7 Depth=1
	sub	x9, x25, x8
	ldr	x10, [sp, #248]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_331:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_331
.LBB2_332:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x8, xzr
	add	x9, sp, #1480
	ldr	x10, [sp, #304]                 // 8-byte Folded Reload
	b	.LBB2_334
.LBB2_333:                              //   in Loop: Header=BB2_334 Depth=2
	add	x8, x8, #1
	add	x10, x10, #2, lsl #12           // =8192
	add	x9, x9, #2, lsl #12             // =8192
	cmp	x8, #4
	b.eq	.LBB2_4
.LBB2_334:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB2_336 Depth 3
                                        //         Child Loop BB2_341 Depth 4
                                        //         Child Loop BB2_344 Depth 4
                                        //         Child Loop BB2_348 Depth 4
                                        //         Child Loop BB2_351 Depth 4
                                        //         Child Loop BB2_357 Depth 4
                                        //         Child Loop BB2_362 Depth 4
	mov	x12, xzr
	mov	w13, #1
	b	.LBB2_336
.LBB2_335:                              //   in Loop: Header=BB2_336 Depth=3
	mov	w13, wzr
	mov	w12, #1
	tbz	w11, #0, .LBB2_333
.LBB2_336:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_334 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_341 Depth 4
                                        //         Child Loop BB2_344 Depth 4
                                        //         Child Loop BB2_348 Depth 4
                                        //         Child Loop BB2_351 Depth 4
                                        //         Child Loop BB2_357 Depth 4
                                        //         Child Loop BB2_362 Depth 4
	mov	w11, w13
	cmp	w27, #1
	b.lt	.LBB2_339
// %bb.337:                             //   in Loop: Header=BB2_336 Depth=3
	cmp	x3, #3
	b.hs	.LBB2_340
// %bb.338:                             //   in Loop: Header=BB2_336 Depth=3
	mov	x13, xzr
	mov	w14, #-8388608
	fmov	s1, w14
	cbnz	x4, .LBB2_343
	b	.LBB2_345
.LBB2_339:                              //   in Loop: Header=BB2_336 Depth=3
	mov	w13, #-8388608
	fmov	s1, w13
	b	.LBB2_345
.LBB2_340:                              //   in Loop: Header=BB2_336 Depth=3
	mov	x13, xzr
	add	x14, x10, x12, lsl #12
	mov	w15, #-8388608
	fmov	s1, w15
.LBB2_341:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_334 Depth=2
                                        //       Parent Loop BB2_336 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	s0, s2, [x14, #-12]
	fcmp	s1, s0
	fcsel	s0, s0, s1, mi
	fcmp	s0, s2
	fcsel	s0, s2, s0, mi
	ldur	s1, [x14, #-4]
	fcmp	s0, s1
	fcsel	s0, s1, s0, mi
	ldr	s1, [x14], #16
	fcmp	s0, s1
	fcsel	s1, s1, s0, mi
	sub	x13, x13, #4
	cmp	x24, x13
	b.ne	.LBB2_341
// %bb.342:                             //   in Loop: Header=BB2_336 Depth=3
	neg	x13, x13
	cbz	x4, .LBB2_345
.LBB2_343:                              //   in Loop: Header=BB2_336 Depth=3
	add	x14, x9, x12, lsl #12
	add	x13, x14, x13, lsl #2
	mov	x14, x4
.LBB2_344:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_334 Depth=2
                                        //       Parent Loop BB2_336 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	s0, [x13], #4
	fcmp	s1, s0
	fcsel	s1, s0, s1, mi
	subs	x14, x14, #1
	b.ne	.LBB2_344
.LBB2_345:                              //   in Loop: Header=BB2_336 Depth=3
	dup	v2.4s, w6
	dup	v3.4s, w7
	dup	v4.4s, w19
	dup	v5.4s, w22
	dup	v6.4s, w23
	dup	v7.4s, w26
	dup	v16.4s, w28
	cmp	w27, #4
	dup	v17.4s, w30
	lsl	x13, x12, #12
	mov	w14, #2143289344
	dup	v18.4s, w14
	b.ge	.LBB2_347
// %bb.346:                             //   in Loop: Header=BB2_336 Depth=3
	mov	w14, wzr
	movi	d0, #0000000000000000
	b	.LBB2_349
.LBB2_347:                              //   in Loop: Header=BB2_336 Depth=3
	mov	x14, xzr
	dup	v19.4s, v1.s[0]
	movi	d0, #0000000000000000
	mov	x15, x13
.LBB2_348:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_334 Depth=2
                                        //       Parent Loop BB2_336 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	q20, [x9, x15]
	fsub	v20.4s, v20.4s, v19.4s
	dup	v21.4s, w21
	fmul	v20.4s, v20.4s, v21.4s
	fcmge	v21.4s, v20.4s, #0.0
	fcmlt	v22.4s, v20.4s, #0.0
	fcmeq	v23.4s, v20.4s, v2.4s
	fcmeq	v24.4s, v20.4s, v27.4s
	orr	v21.16b, v22.16b, v21.16b
	orr	v22.16b, v23.16b, v24.16b
	orn	v22.16b, v22.16b, v21.16b
	bic	v22.16b, v20.16b, v22.16b
	fcmlt	v23.4s, v22.4s, #0.0
	bsl	v23.16b, v29.16b, v28.16b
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
	fcmge	v23.4s, v20.4s, v31.4s
	add	x16, x14, #8
	add	x14, x14, #4
	bit	v22.16b, v2.16b, v23.16b
	fcmgt	v20.4s, v17.4s, v20.4s
	orn	v20.16b, v20.16b, v21.16b
	bic	v20.16b, v22.16b, v20.16b
	bic	v21.16b, v18.16b, v21.16b
	orr	v20.16b, v20.16b, v21.16b
	str	q20, [x9, x15]
	fadd	s0, s0, s20
	mov	s21, v20.s[1]
	fadd	s0, s21, s0
	mov	s21, v20.s[2]
	fadd	s0, s21, s0
	mov	s20, v20.s[3]
	fadd	s0, s20, s0
	add	x15, x15, #16
	cmp	x16, x25
	b.le	.LBB2_348
.LBB2_349:                              //   in Loop: Header=BB2_336 Depth=3
	cmp	w14, w27
	b.ge	.LBB2_352
// %bb.350:                             //   in Loop: Header=BB2_336 Depth=3
	sub	x15, x27, w14, uxtw
	add	x14, x13, w14, uxtw #2
.LBB2_351:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_334 Depth=2
                                        //       Parent Loop BB2_336 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	s19, [x9, x14]
	fsub	s19, s19, s1
	fmov	s20, w21
	fmul	s19, s19, s20
	dup	v19.4s, v19.s[0]
	fcmge	v20.4s, v19.4s, #0.0
	fcmlt	v21.4s, v19.4s, #0.0
	fcmeq	v22.4s, v19.4s, v2.4s
	fcmeq	v23.4s, v19.4s, v27.4s
	orr	v20.16b, v21.16b, v20.16b
	orr	v21.16b, v22.16b, v23.16b
	orn	v21.16b, v21.16b, v20.16b
	bic	v21.16b, v19.16b, v21.16b
	fcmlt	v22.4s, v21.4s, #0.0
	bsl	v22.16b, v29.16b, v28.16b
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
	fcmge	v22.4s, v19.4s, v31.4s
	bit	v21.16b, v2.16b, v22.16b
	fcmgt	v19.4s, v17.4s, v19.4s
	orn	v19.16b, v19.16b, v20.16b
	bic	v19.16b, v21.16b, v19.16b
	bic	v20.16b, v18.16b, v20.16b
	orr	v19.16b, v19.16b, v20.16b
	str	s19, [x9, x14]
	fadd	s0, s0, s19
	subs	x15, x15, #1
	add	x14, x14, #4
	b.ne	.LBB2_351
.LBB2_352:                              //   in Loop: Header=BB2_336 Depth=3
	cmp	w27, #1
	b.lt	.LBB2_335
// %bb.353:                             //   in Loop: Header=BB2_336 Depth=3
	cmp	w27, #8
	b.hs	.LBB2_355
// %bb.354:                             //   in Loop: Header=BB2_336 Depth=3
	mov	x14, xzr
	b	.LBB2_361
.LBB2_355:                              //   in Loop: Header=BB2_336 Depth=3
	dup	v1.4s, v0.s[0]
	mov	x14, xzr
	cbz	x1, .LBB2_358
// %bb.356:                             //   in Loop: Header=BB2_336 Depth=3
	add	x15, x9, x12, lsl #12
	mov	x16, x5
.LBB2_357:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_334 Depth=2
                                        //       Parent Loop BB2_336 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	q2, q3, [x15]
	fdiv	v2.4s, v2.4s, v1.4s
	fdiv	v3.4s, v3.4s, v1.4s
	stp	q2, q3, [x15]
	ldp	q2, q3, [x15, #32]
	fdiv	v2.4s, v2.4s, v1.4s
	fdiv	v3.4s, v3.4s, v1.4s
	stp	q2, q3, [x15, #32]
	add	x14, x14, #16
	subs	x16, x16, #2
	add	x15, x15, #64
	b.ne	.LBB2_357
.LBB2_358:                              //   in Loop: Header=BB2_336 Depth=3
	tbz	w2, #0, .LBB2_360
// %bb.359:                             //   in Loop: Header=BB2_336 Depth=3
	add	x15, x17, x8, lsl #13
	add	x12, x15, x12, lsl #12
	add	x12, x12, x14, lsl #2
	ldp	q2, q3, [x12]
	fdiv	v2.4s, v2.4s, v1.4s
	fdiv	v1.4s, v3.4s, v1.4s
	stp	q2, q1, [x12]
.LBB2_360:                              //   in Loop: Header=BB2_336 Depth=3
	cmp	x0, x27
	mov	x14, x0
	b.eq	.LBB2_335
.LBB2_361:                              //   in Loop: Header=BB2_336 Depth=3
	sub	x12, x27, x14
	add	x13, x13, x14, lsl #2
.LBB2_362:                              //   Parent Loop BB2_7 Depth=1
                                        //     Parent Loop BB2_334 Depth=2
                                        //       Parent Loop BB2_336 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	s1, [x9, x13]
	fdiv	s1, s1, s0
	str	s1, [x9, x13]
	subs	x12, x12, #1
	add	x13, x13, #4
	b.ne	.LBB2_362
	b	.LBB2_335
.LBB2_363:                              //   in Loop: Header=BB2_7 Depth=1
	adrp	x8, :got:stderr
	ldr	x8, [x8, :got_lo12:stderr]
	ldr	x3, [x8]
	adrp	x0, .L.str.6
	add	x0, x0, :lo12:.L.str.6
	mov	w1, #26
	mov	w2, #1
	bl	fwrite
	movi	v31.4s, #67, lsl #24
	movi	v29.4s, #191, lsl #24
	movi	v28.4s, #63, lsl #24
	mvni	v27.4s, #127, msl #16
	ldr	q30, [sp, #656]                 // 16-byte Folded Reload
	b	.LBB2_8
.LBB2_364:                              //   in Loop: Header=BB2_7 Depth=1
	mov	x9, xzr
	add	x10, x12, #4
	sub	x12, x8, #1
.LBB2_365:                              //   Parent Loop BB2_7 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x12, x9
	b.eq	.LBB2_368
// %bb.366:                             //   in Loop: Header=BB2_365 Depth=2
	ldr	w13, [x10, x9, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x9, x9, #1
	cmp	w13, w23
	b.lo	.LBB2_365
// %bb.367:                             //   in Loop: Header=BB2_7 Depth=1
	cmp	x9, x8
	b.lo	.LBB2_152
.LBB2_368:                              //   in Loop: Header=BB2_7 Depth=1
	ldr	w8, [x20, #52]
	add	w8, w4, w8
	add	w7, w8, #2
	b	.LBB2_153
.LBB2_369:
	and	w9, w8, #0x1
	ldp	w15, w10, [x20, #48]
	and	w11, w15, #0x3
	orr	w9, w9, w11
	cbnz	w9, .LBB2_744
// %bb.370:
	cmp	w8, #0
	cinc	w8, w8, lt
	asr	w9, w8, #1
	cmp	w9, w22
	b.le	.LBB2_990
// %bb.371:
	mov	w16, wzr
	add	w25, w10, w15
	ldrsw	x10, [x20, #56]
	add	x5, sp, #1480
	lsl	w17, w22, #1
	ldrsw	x11, [x20, #44]
	ldr	x14, [sp, #376]                 // 8-byte Folded Reload
	lsl	w8, w14, #1
	str	w8, [sp, #408]                  // 4-byte Folded Spill
	sxtw	x8, w22
	str	x8, [sp, #488]                  // 8-byte Folded Spill
	add	x2, x5, #1, lsl #12             // =4096
	add	x3, x5, #2, lsl #12             // =8192
	ldpsw	x8, x12, [x20, #64]
	add	x4, x5, #3, lsl #12             // =12288
	mov	w13, w25
	sxtw	x28, w13
	mul	x8, x8, x11
	add	x10, x10, #15
	mul	x11, x12, x11
	str	x11, [sp, #696]                 // 8-byte Folded Spill
	and	x10, x10, #0xfffffffffffffff0
	orr	x11, x10, #0x4
	mov	w10, wzr
	sxtw	x12, w14
	sxtw	x9, w9
	stp	x9, x12, [sp, #392]             // 16-byte Folded Spill
	lsl	x9, x25, #2
	add	x12, x4, x9
	str	x12, [sp, #480]                 // 8-byte Folded Spill
	add	x12, x3, x9
	str	x12, [sp, #472]                 // 8-byte Folded Spill
	add	x12, x2, x9
	add	x9, x5, x9
	stp	x9, x12, [sp, #456]             // 16-byte Folded Spill
	and	x27, x25, #0xfffffff8
	sub	x7, x27, #8
	lsr	x9, x7, #3
	add	x30, x9, #1
	mov	w9, #8304
	add	x9, x5, x9
	str	x9, [sp, #520]                  // 8-byte Folded Spill
	mov	w9, #8208
	add	x9, x5, x9
	str	x9, [sp, #552]                  // 8-byte Folded Spill
	mov	w9, #4208
	add	x9, x5, x9
	str	x9, [sp, #512]                  // 8-byte Folded Spill
	mov	w9, #4112
	add	x9, x5, x9
	str	x9, [sp, #544]                  // 8-byte Folded Spill
	mov	w9, #12400
	add	x9, x5, x9
	str	x9, [sp, #504]                  // 8-byte Folded Spill
	mov	w9, #12304
	add	x9, x5, x9
	str	x9, [sp, #536]                  // 8-byte Folded Spill
	and	x9, x25, #0xfffffffc
	neg	x23, x9
	mov	w9, #4108
	add	x9, x5, x9
	str	x9, [sp, #440]                  // 8-byte Folded Spill
	mov	w9, #8204
	add	x9, x5, x9
	str	x9, [sp, #432]                  // 8-byte Folded Spill
	mov	w9, #12300
	add	x9, x5, x9
	str	x9, [sp, #424]                  // 8-byte Folded Spill
	add	x9, x8, #1
	str	x9, [sp, #528]                  // 8-byte Folded Spill
	lsl	x24, x8, #2
	mvni	v31.4s, #127, msl #16
	movi	v8.4s, #63, lsl #24
	movi	v9.4s, #191, lsl #24
	movi	v10.4s, #67, lsl #24
	add	x8, x20, #80
	str	x8, [sp, #944]                  // 8-byte Folded Spill
	sub	x19, x25, #1
	and	x26, x25, #0x3
	and	x0, x30, #0x3ffffffffffffffe
	and	x8, x30, #0x3
	str	x8, [sp, #592]                  // 8-byte Folded Spill
	and	x8, x30, #0x3ffffffffffffffc
	str	x8, [sp, #448]                  // 8-byte Folded Spill
	and	x8, x25, #0x7
	str	x8, [sp, #576]                  // 8-byte Folded Spill
	str	x11, [sp, #640]                 // 8-byte Folded Spill
	lsl	x21, x11, #2
	add	x8, x5, #64
	str	x8, [sp, #496]                  // 8-byte Folded Spill
	add	x8, x5, #16
	str	x8, [sp, #568]                  // 8-byte Folded Spill
	add	x1, x5, #8
	add	x6, x5, #32
	mov	w22, #43579
	movk	w22, #16312, lsl #16
	str	w17, [sp, #384]                 // 4-byte Folded Spill
	mov	w8, w17
	str	x2, [sp, #784]                  // 8-byte Folded Spill
	str	x3, [sp, #776]                  // 8-byte Folded Spill
	str	x4, [sp, #768]                  // 8-byte Folded Spill
	str	x7, [sp, #760]                  // 8-byte Folded Spill
	str	x30, [sp, #752]                 // 8-byte Folded Spill
	str	x0, [sp, #688]                  // 8-byte Folded Spill
	str	x1, [sp, #680]                  // 8-byte Folded Spill
	str	x6, [sp, #672]                  // 8-byte Folded Spill
	b	.LBB2_373
.LBB2_372:                              //   in Loop: Header=BB2_373 Depth=1
	ldr	x9, [sp, #488]                  // 8-byte Folded Reload
	ldr	x8, [sp, #400]                  // 8-byte Folded Reload
	add	x9, x9, x8
	ldr	w10, [sp, #416]                 // 4-byte Folded Reload
	add	w10, w10, #1
	ldr	w8, [sp, #408]                  // 4-byte Folded Reload
	ldr	x11, [sp, #744]                 // 8-byte Folded Reload
	add	w8, w11, w8
	str	x9, [sp, #488]                  // 8-byte Folded Spill
	ldr	x11, [sp, #392]                 // 8-byte Folded Reload
	cmp	x9, x11
	b.ge	.LBB2_990
.LBB2_373:                              // =>This Loop Header: Depth=1
                                        //     Child Loop BB2_378 Depth 2
                                        //       Child Loop BB2_384 Depth 3
                                        //       Child Loop BB2_389 Depth 3
                                        //       Child Loop BB2_395 Depth 3
                                        //       Child Loop BB2_400 Depth 3
                                        //       Child Loop BB2_407 Depth 3
                                        //       Child Loop BB2_412 Depth 3
                                        //       Child Loop BB2_418 Depth 3
                                        //       Child Loop BB2_740 Depth 3
                                        //       Child Loop BB2_428 Depth 3
                                        //         Child Loop BB2_430 Depth 4
                                        //         Child Loop BB2_434 Depth 4
                                        //       Child Loop BB2_629 Depth 3
                                        //       Child Loop BB2_632 Depth 3
                                        //       Child Loop BB2_636 Depth 3
                                        //       Child Loop BB2_642 Depth 3
                                        //       Child Loop BB2_645 Depth 3
                                        //       Child Loop BB2_649 Depth 3
                                        //       Child Loop BB2_655 Depth 3
                                        //       Child Loop BB2_658 Depth 3
                                        //       Child Loop BB2_662 Depth 3
                                        //       Child Loop BB2_668 Depth 3
                                        //       Child Loop BB2_671 Depth 3
                                        //       Child Loop BB2_675 Depth 3
                                        //       Child Loop BB2_678 Depth 3
                                        //         Child Loop BB2_680 Depth 4
                                        //           Child Loop BB2_685 Depth 5
                                        //           Child Loop BB2_688 Depth 5
                                        //           Child Loop BB2_692 Depth 5
                                        //           Child Loop BB2_695 Depth 5
                                        //           Child Loop BB2_701 Depth 5
                                        //           Child Loop BB2_706 Depth 5
                                        //       Child Loop BB2_716 Depth 3
                                        //       Child Loop BB2_719 Depth 3
                                        //       Child Loop BB2_569 Depth 3
                                        //       Child Loop BB2_572 Depth 3
                                        //       Child Loop BB2_722 Depth 3
                                        //       Child Loop BB2_725 Depth 3
                                        //       Child Loop BB2_589 Depth 3
                                        //       Child Loop BB2_592 Depth 3
                                        //       Child Loop BB2_728 Depth 3
                                        //       Child Loop BB2_731 Depth 3
                                        //       Child Loop BB2_604 Depth 3
                                        //       Child Loop BB2_607 Depth 3
                                        //       Child Loop BB2_734 Depth 3
                                        //       Child Loop BB2_737 Depth 3
                                        //       Child Loop BB2_619 Depth 3
                                        //       Child Loop BB2_622 Depth 3
	sxtw	x8, w8
	cmp	w15, #1
	str	w10, [sp, #416]                 // 4-byte Folded Spill
	str	x8, [sp, #744]                  // 8-byte Folded Spill
	b.lt	.LBB2_372
// %bb.374:                             //   in Loop: Header=BB2_373 Depth=1
	mov	x13, xzr
	str	xzr, [sp, #800]                 // 8-byte Folded Spill
	add	x8, x8, #1
	str	x8, [sp, #632]                  // 8-byte Folded Spill
	ldr	w8, [sp, #384]                  // 4-byte Folded Reload
	ldr	w9, [sp, #408]                  // 4-byte Folded Reload
	madd	w8, w9, w10, w8
	ldr	x9, [sp, #488]                  // 8-byte Folded Reload
	lsl	w9, w9, #1
	sxtw	x10, w9
	orr	w9, w9, #0x1
	sxtw	x9, w9
	str	x9, [sp, #648]                  // 8-byte Folded Spill
	sxtw	x9, w8
	str	x9, [sp, #624]                  // 8-byte Folded Spill
	orr	w8, w8, #0x1
	sxtw	x8, w8
	str	x8, [sp, #616]                  // 8-byte Folded Spill
	str	x10, [sp, #704]                 // 8-byte Folded Spill
	orr	x8, x10, #0x1
	str	x8, [sp, #608]                  // 8-byte Folded Spill
	mov	w8, #1
	str	x8, [sp, #816]                  // 8-byte Folded Spill
	b	.LBB2_378
.LBB2_375:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x14, [x20]
	ldr	w8, [sp, #876]                  // 4-byte Folded Reload
	cbz	w8, .LBB2_562
// %bb.376:                             //   in Loop: Header=BB2_378 Depth=2
	ldrsw	x8, [x20, #72]
	ldr	x9, [sp, #736]                  // 8-byte Folded Reload
	mul	x9, x9, x8
	add	x5, x14, x9, lsl #2
	ldr	x11, [sp, #848]                 // 8-byte Folded Reload
	ldr	x9, [sp, #648]                  // 8-byte Folded Reload
	ldr	x10, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x10, x9, x11
	mul	x9, x9, x8
	add	x6, x14, x9, lsl #2
	ldr	x10, [sp, #728]                 // 8-byte Folded Reload
	mul	x10, x10, x8
	add	x7, x14, x10, lsl #2
	add	x8, x8, x9
	add	x8, x14, x8, lsl #2
	add	x1, sp, #1480
	str	w11, [sp, #8]
	str	x8, [sp]
	mov	x0, x20
	ldr	x2, [sp, #784]                  // 8-byte Folded Reload
	bl	mla_pv_row2x2
	ldr	x13, [sp, #848]                 // 8-byte Folded Reload
	movi	v10.4s, #67, lsl #24
	movi	v9.4s, #191, lsl #24
	movi	v8.4s, #63, lsl #24
	mvni	v31.4s, #127, msl #16
	ldr	x30, [sp, #752]                 // 8-byte Folded Reload
	ldr	x7, [sp, #760]                  // 8-byte Folded Reload
	ldr	x4, [sp, #768]                  // 8-byte Folded Reload
	ldr	x3, [sp, #776]                  // 8-byte Folded Reload
	ldr	x2, [sp, #784]                  // 8-byte Folded Reload
	add	x5, sp, #1480
	ldr	q30, [sp, #656]                 // 16-byte Folded Reload
	ldr	w15, [x20, #48]
.LBB2_377:                              //   in Loop: Header=BB2_378 Depth=2
	add	x13, x13, #2
	ldr	x8, [sp, #800]                  // 8-byte Folded Reload
	add	x8, x8, #1
	str	x8, [sp, #800]                  // 8-byte Folded Spill
	ldr	x8, [sp, #816]                  // 8-byte Folded Reload
	add	x8, x8, #2
	str	x8, [sp, #816]                  // 8-byte Folded Spill
	cmp	w15, w13
	b.le	.LBB2_372
.LBB2_378:                              //   Parent Loop BB2_373 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB2_384 Depth 3
                                        //       Child Loop BB2_389 Depth 3
                                        //       Child Loop BB2_395 Depth 3
                                        //       Child Loop BB2_400 Depth 3
                                        //       Child Loop BB2_407 Depth 3
                                        //       Child Loop BB2_412 Depth 3
                                        //       Child Loop BB2_418 Depth 3
                                        //       Child Loop BB2_740 Depth 3
                                        //       Child Loop BB2_428 Depth 3
                                        //         Child Loop BB2_430 Depth 4
                                        //         Child Loop BB2_434 Depth 4
                                        //       Child Loop BB2_629 Depth 3
                                        //       Child Loop BB2_632 Depth 3
                                        //       Child Loop BB2_636 Depth 3
                                        //       Child Loop BB2_642 Depth 3
                                        //       Child Loop BB2_645 Depth 3
                                        //       Child Loop BB2_649 Depth 3
                                        //       Child Loop BB2_655 Depth 3
                                        //       Child Loop BB2_658 Depth 3
                                        //       Child Loop BB2_662 Depth 3
                                        //       Child Loop BB2_668 Depth 3
                                        //       Child Loop BB2_671 Depth 3
                                        //       Child Loop BB2_675 Depth 3
                                        //       Child Loop BB2_678 Depth 3
                                        //         Child Loop BB2_680 Depth 4
                                        //           Child Loop BB2_685 Depth 5
                                        //           Child Loop BB2_688 Depth 5
                                        //           Child Loop BB2_692 Depth 5
                                        //           Child Loop BB2_695 Depth 5
                                        //           Child Loop BB2_701 Depth 5
                                        //           Child Loop BB2_706 Depth 5
                                        //       Child Loop BB2_716 Depth 3
                                        //       Child Loop BB2_719 Depth 3
                                        //       Child Loop BB2_569 Depth 3
                                        //       Child Loop BB2_572 Depth 3
                                        //       Child Loop BB2_722 Depth 3
                                        //       Child Loop BB2_725 Depth 3
                                        //       Child Loop BB2_589 Depth 3
                                        //       Child Loop BB2_592 Depth 3
                                        //       Child Loop BB2_728 Depth 3
                                        //       Child Loop BB2_731 Depth 3
                                        //       Child Loop BB2_604 Depth 3
                                        //       Child Loop BB2_607 Depth 3
                                        //       Child Loop BB2_734 Depth 3
                                        //       Child Loop BB2_737 Depth 3
                                        //       Child Loop BB2_619 Depth 3
                                        //       Child Loop BB2_622 Depth 3
	str	x15, [sp, #720]                 // 8-byte Folded Spill
	ldrsw	x9, [x20, #44]
	ldr	x8, [sp, #704]                  // 8-byte Folded Reload
	str	x9, [sp, #880]                  // 8-byte Folded Spill
	mul	x8, x9, x8
	str	x13, [sp, #848]                 // 8-byte Folded Spill
	str	x8, [sp, #712]                  // 8-byte Folded Spill
	add	x16, x8, x13
	ldpsw	x12, x11, [x20, #64]
	mul	x8, x16, x12
	orr	x17, x16, #0x1
	ldr	x6, [x20, #8]
	mul	x9, x17, x12
	add	x10, x6, x8, lsl #2
	add	x8, x10, x24
	str	x8, [sp, #912]                  // 8-byte Folded Spill
	add	x1, x6, x9, lsl #2
	str	x10, [sp, #928]                 // 8-byte Folded Spill
	mov	x13, x1
	ldr	x15, [sp, #696]                 // 8-byte Folded Reload
	cbz	w11, .LBB2_380
// %bb.379:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x13, [x20, #16]
	mul	x9, x16, x11
	add	x9, x13, x9, lsl #2
	str	x9, [sp, #928]                  // 8-byte Folded Spill
	add	x9, x9, x15, lsl #2
	str	x9, [sp, #912]                  // 8-byte Folded Spill
	mul	x14, x17, x11
	add	x13, x13, x14, lsl #2
.LBB2_380:                              //   in Loop: Header=BB2_378 Depth=2
	str	x17, [sp, #728]                 // 8-byte Folded Spill
	str	x16, [sp, #736]                 // 8-byte Folded Spill
	add	x0, x1, x24
	add	x14, x13, x15, lsl #2
	cmp	w11, #0
	csel	x9, x0, x14, eq
	str	x9, [sp, #896]                  // 8-byte Folded Spill
	ldr	w14, [x20, #100]
	mov	w9, w25
	str	x9, [sp, #832]                  // 8-byte Folded Spill
	cbz	w14, .LBB2_423
// %bb.381:                             //   in Loop: Header=BB2_378 Depth=2
	cbz	w12, .LBB2_392
// %bb.382:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	w10, [x10]
	and	w10, w10, #0x7fffffff
	mov	w9, #1484783616
	cmp	w10, w9
	mov	w9, w25
	str	x9, [sp, #832]                  // 8-byte Folded Spill
	b.hi	.LBB2_405
// %bb.383:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x15, xzr
	ldr	x9, [sp, #744]                  // 8-byte Folded Reload
	ldr	x10, [sp, #848]                 // 8-byte Folded Reload
	ldr	x14, [sp, #880]                 // 8-byte Folded Reload
	madd	x10, x9, x14, x10
	mul	x14, x10, x12
	add	x10, x6, x14, lsl #2
	add	x16, x10, #4
	sub	x10, x12, #1
	mov	w9, #1
	movk	w9, #22656, lsl #16
.LBB2_384:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x10, x15
	b.eq	.LBB2_387
// %bb.385:                             //   in Loop: Header=BB2_384 Depth=3
	ldr	w17, [x16, x15, lsl #2]
	and	w17, w17, #0x7fffffff
	add	x15, x15, #1
	cmp	w17, w9
	b.lo	.LBB2_384
// %bb.386:                             //   in Loop: Header=BB2_378 Depth=2
	cmp	x15, x12
	mov	w9, w25
	str	x9, [sp, #832]                  // 8-byte Folded Spill
	b.lo	.LBB2_404
.LBB2_387:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	w8, [x8]
	and	w8, w8, #0x7fffffff
	mov	w9, #1484783616
	cmp	w8, w9
	mov	w8, w25
	str	x8, [sp, #832]                  // 8-byte Folded Spill
	b.hi	.LBB2_404
// %bb.388:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #528]                  // 8-byte Folded Reload
	add	x15, x6, x9, lsl #2
	mov	w9, #1
	movk	w9, #22656, lsl #16
	add	x14, x15, x14, lsl #2
.LBB2_389:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x10, x8
	b.eq	.LBB2_392
// %bb.390:                             //   in Loop: Header=BB2_389 Depth=3
	ldr	w15, [x14, x8, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x8, x8, #1
	cmp	w15, w9
	b.lo	.LBB2_389
// %bb.391:                             //   in Loop: Header=BB2_378 Depth=2
	cmp	x8, x12
	mov	w8, w25
	str	x8, [sp, #832]                  // 8-byte Folded Spill
	b.lo	.LBB2_404
.LBB2_392:                              //   in Loop: Header=BB2_378 Depth=2
	cbz	w11, .LBB2_403
// %bb.393:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #928]                  // 8-byte Folded Reload
	ldr	w8, [x8]
	and	w8, w8, #0x7fffffff
	mov	w9, #1484783616
	cmp	w8, w9
	mov	w9, #1
	movk	w9, #22656, lsl #16
	mov	w8, w25
	str	x8, [sp, #832]                  // 8-byte Folded Spill
	b.hi	.LBB2_404
// %bb.394:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x10, xzr
	ldr	x8, [sp, #928]                  // 8-byte Folded Reload
	add	x14, x8, #4
	sub	x8, x11, #1
.LBB2_395:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x8, x10
	b.eq	.LBB2_398
// %bb.396:                             //   in Loop: Header=BB2_395 Depth=3
	ldr	w15, [x14, x10, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x10, x10, #1
	cmp	w15, w9
	b.lo	.LBB2_395
// %bb.397:                             //   in Loop: Header=BB2_378 Depth=2
	cmp	x10, x11
	mov	w9, w25
	str	x9, [sp, #832]                  // 8-byte Folded Spill
	b.lo	.LBB2_404
.LBB2_398:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #912]                  // 8-byte Folded Reload
	ldr	w10, [x9]
	and	w10, w10, #0x7fffffff
	mov	w9, #1484783616
	cmp	w10, w9
	mov	w9, #1
	movk	w9, #22656, lsl #16
	mov	w10, w25
	str	x10, [sp, #832]                 // 8-byte Folded Spill
	b.hi	.LBB2_404
// %bb.399:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x10, xzr
	ldr	x14, [sp, #912]                 // 8-byte Folded Reload
	add	x14, x14, #4
.LBB2_400:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x8, x10
	b.eq	.LBB2_403
// %bb.401:                             //   in Loop: Header=BB2_400 Depth=3
	ldr	w15, [x14, x10, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x10, x10, #1
	cmp	w15, w9
	b.lo	.LBB2_400
// %bb.402:                             //   in Loop: Header=BB2_378 Depth=2
	cmp	x10, x11
	mov	w8, w25
	str	x8, [sp, #832]                  // 8-byte Folded Spill
	b.lo	.LBB2_404
.LBB2_403:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	w8, [x20, #52]
	ldr	x9, [sp, #848]                  // 8-byte Folded Reload
	orr	w10, w9, #0x1
	add	w8, w10, w8
	str	x8, [sp, #832]                  // 8-byte Folded Spill
.LBB2_404:                              //   in Loop: Header=BB2_378 Depth=2
	cbz	w12, .LBB2_415
.LBB2_405:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	w8, [x1]
	and	w8, w8, #0x7fffffff
	mov	w9, #1484783616
	cmp	w8, w9
	b.hi	.LBB2_422
// %bb.406:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x14, xzr
	ldr	x8, [sp, #744]                  // 8-byte Folded Reload
	ldr	x9, [sp, #816]                  // 8-byte Folded Reload
	ldr	x10, [sp, #880]                 // 8-byte Folded Reload
	madd	x8, x8, x10, x9
	mul	x10, x8, x12
	add	x8, x6, x10, lsl #2
	add	x15, x8, #4
	sub	x8, x12, #1
	mov	w9, #1
	movk	w9, #22656, lsl #16
.LBB2_407:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x8, x14
	b.eq	.LBB2_410
// %bb.408:                             //   in Loop: Header=BB2_407 Depth=3
	ldr	w16, [x15, x14, lsl #2]
	and	w16, w16, #0x7fffffff
	add	x14, x14, #1
	cmp	w16, w9
	b.lo	.LBB2_407
// %bb.409:                             //   in Loop: Header=BB2_378 Depth=2
	cmp	x14, x12
	b.lo	.LBB2_422
.LBB2_410:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	w14, [x0]
	and	w14, w14, #0x7fffffff
	mov	w9, #1484783616
	cmp	w14, w9
	b.hi	.LBB2_422
// %bb.411:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x14, xzr
	ldr	x9, [sp, #528]                  // 8-byte Folded Reload
	add	x15, x6, x9, lsl #2
	add	x10, x15, x10, lsl #2
	mov	w9, #1
	movk	w9, #22656, lsl #16
.LBB2_412:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x8, x14
	b.eq	.LBB2_415
// %bb.413:                             //   in Loop: Header=BB2_412 Depth=3
	ldr	w15, [x10, x14, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x14, x14, #1
	cmp	w15, w9
	b.lo	.LBB2_412
// %bb.414:                             //   in Loop: Header=BB2_378 Depth=2
	cmp	x14, x12
	mov	w9, w25
	b.lo	.LBB2_423
.LBB2_415:                              //   in Loop: Header=BB2_378 Depth=2
	cbz	w11, .LBB2_743
// %bb.416:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	w8, [x13]
	and	w8, w8, #0x7fffffff
	mov	w9, #1484783616
	cmp	w8, w9
	b.hi	.LBB2_422
// %bb.417:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x10, xzr
	add	x14, x13, #4
	sub	x8, x11, #1
	mov	w9, #1
	movk	w9, #22656, lsl #16
.LBB2_418:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x8, x10
	b.eq	.LBB2_421
// %bb.419:                             //   in Loop: Header=BB2_418 Depth=3
	ldr	w15, [x14, x10, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x10, x10, #1
	cmp	w15, w9
	b.lo	.LBB2_418
// %bb.420:                             //   in Loop: Header=BB2_378 Depth=2
	cmp	x10, x11
	b.lo	.LBB2_422
.LBB2_421:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x14, [sp, #896]                 // 8-byte Folded Reload
	ldr	w10, [x14]
	and	w10, w10, #0x7fffffff
	mov	w9, #1484783616
	cmp	w10, w9
	b.ls	.LBB2_739
.LBB2_422:                              //   in Loop: Header=BB2_378 Depth=2
	mov	w9, w25
.LBB2_423:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x14, [sp, #832]                 // 8-byte Folded Reload
	cmp	w14, w9
	csel	w1, w14, w9, gt
	cmp	w1, #0
	str	x9, [sp, #792]                  // 8-byte Folded Spill
	b.le	.LBB2_574
// %bb.424:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x2, xzr
	and	x8, x11, #0xffffffff
	mov	w10, w9
	sxtw	x11, w10
	mov	w10, w14
	sxtw	x0, w10
	and	x9, x12, #0xffffffff
	ldr	x10, [sp, #744]                 // 8-byte Folded Reload
	ldr	x14, [sp, #880]                 // 8-byte Folded Reload
	mul	x10, x10, x14
	ldr	x14, [sp, #816]                 // 8-byte Folded Reload
	add	x14, x14, x10
	mul	x14, x14, x12
	add	x4, x6, x14, lsl #2
	ldr	x14, [sp, #848]                 // 8-byte Folded Reload
	add	x10, x14, x10
	mul	x10, x10, x12
	add	x6, x6, x10, lsl #2
	ldr	x10, [sp, #640]                 // 8-byte Folded Reload
	orr	x14, xzr, #0x8
	madd	x7, x10, x12, x14
	mov	w30, #8
	b	.LBB2_428
.LBB2_425:                              //   in Loop: Header=BB2_428 Depth=3
	ldr	s2, [x15]
	fmul	s1, s2, v1.s[3]
	fmul	s0, s2, v0.s[3]
.LBB2_426:                              //   in Loop: Header=BB2_428 Depth=3
	str	s1, [x14, #8192]
	str	s0, [x14, #12288]
.LBB2_427:                              //   in Loop: Header=BB2_428 Depth=3
	add	x2, x2, #16
	add	x30, x30, #16
	add	x7, x7, #16
	cmp	x2, x1
	b.hs	.LBB2_561
.LBB2_428:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_430 Depth 4
                                        //         Child Loop BB2_434 Depth 4
	cmp	w12, #1
	b.lt	.LBB2_432
// %bb.429:                             //   in Loop: Header=BB2_428 Depth=3
	movi	v22.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	ldr	x14, [x20, #32]
	movi	v7.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	mov	x3, x6
	movi	v23.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	mov	x17, x4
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
	mov	x16, x4
	movi	v0.2d, #0000000000000000
.LBB2_430:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        //       Parent Loop BB2_428 Depth=3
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
	b.ne	.LBB2_430
// %bb.431:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	w8, #1
	b.ge	.LBB2_433
	b	.LBB2_435
.LBB2_432:                              //   in Loop: Header=BB2_428 Depth=3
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
	b.lt	.LBB2_435
.LBB2_433:                              //   in Loop: Header=BB2_428 Depth=3
	ldr	x14, [sp, #928]                 // 8-byte Folded Reload
	ldr	x10, [x20, #32]
	ldr	x15, [sp, #912]                 // 8-byte Folded Reload
	mov	x16, x13
	add	x10, x10, x7, lsl #2
	ldr	x17, [sp, #896]                 // 8-byte Folded Reload
	mov	x3, x8
.LBB2_434:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        //       Parent Loop BB2_428 Depth=3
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
	b.ne	.LBB2_434
.LBB2_435:                              //   in Loop: Header=BB2_428 Depth=3
	cmp	x2, x28
	add	x5, sp, #1480
	ldr	x15, [sp, #944]                 // 8-byte Folded Reload
	b.ge	.LBB2_443
// %bb.436:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x2, x0
	b.ge	.LBB2_438
// %bb.437:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s25, [x15]
	fmul	s24, s25, v22.s[0]
	fmul	s25, s25, v23.s[0]
	b	.LBB2_439
.LBB2_438:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s24, w10
	fmov	s25, s24
.LBB2_439:                              //   in Loop: Header=BB2_428 Depth=3
	add	x10, x5, x2, lsl #2
	str	s24, [x10]
	str	s25, [x10, #4096]
	cmp	x2, x11
	b.ge	.LBB2_441
// %bb.440:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s25, [x15]
	fmul	s24, s25, v21.s[0]
	fmul	s25, s25, v20.s[0]
	b	.LBB2_442
.LBB2_441:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s24, w14
	fmov	s25, s24
.LBB2_442:                              //   in Loop: Header=BB2_428 Depth=3
	str	s24, [x10, #8192]
	str	s25, [x10, #12288]
.LBB2_443:                              //   in Loop: Header=BB2_428 Depth=3
	orr	x10, x2, #0x1
	cmp	x10, x28
	b.ge	.LBB2_451
// %bb.444:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_446
// %bb.445:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s25, [x15]
	fmul	s24, s25, v22.s[1]
	fmul	s25, s25, v23.s[1]
	b	.LBB2_447
.LBB2_446:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s24, w14
	fmov	s25, s24
.LBB2_447:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s24, [x14]
	str	s25, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_449
// %bb.448:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s25, [x15]
	fmul	s24, s25, v21.s[1]
	fmul	s25, s25, v20.s[1]
	b	.LBB2_450
.LBB2_449:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s24, w10
	fmov	s25, s24
.LBB2_450:                              //   in Loop: Header=BB2_428 Depth=3
	str	s24, [x14, #8192]
	str	s25, [x14, #12288]
.LBB2_451:                              //   in Loop: Header=BB2_428 Depth=3
	orr	x10, x2, #0x2
	cmp	x10, x28
	b.ge	.LBB2_459
// %bb.452:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_454
// %bb.453:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s25, [x15]
	fmul	s24, s25, v22.s[2]
	fmul	s25, s25, v23.s[2]
	b	.LBB2_455
.LBB2_454:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s24, w14
	fmov	s25, s24
.LBB2_455:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s24, [x14]
	str	s25, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_457
// %bb.456:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s25, [x15]
	fmul	s24, s25, v21.s[2]
	fmul	s25, s25, v20.s[2]
	b	.LBB2_458
.LBB2_457:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s24, w10
	fmov	s25, s24
.LBB2_458:                              //   in Loop: Header=BB2_428 Depth=3
	str	s24, [x14, #8192]
	str	s25, [x14, #12288]
.LBB2_459:                              //   in Loop: Header=BB2_428 Depth=3
	orr	x10, x2, #0x3
	cmp	x10, x28
	b.ge	.LBB2_467
// %bb.460:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_462
// %bb.461:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s24, [x15]
	fmul	s22, s24, v22.s[3]
	fmul	s23, s24, v23.s[3]
	b	.LBB2_463
.LBB2_462:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s22, w14
	fmov	s23, s22
.LBB2_463:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s22, [x14]
	str	s23, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_465
// %bb.464:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s22, [x15]
	fmul	s21, s22, v21.s[3]
	fmul	s20, s22, v20.s[3]
	b	.LBB2_466
.LBB2_465:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s21, w10
	fmov	s20, s21
.LBB2_466:                              //   in Loop: Header=BB2_428 Depth=3
	str	s21, [x14, #8192]
	str	s20, [x14, #12288]
.LBB2_467:                              //   in Loop: Header=BB2_428 Depth=3
	orr	x10, x2, #0x4
	cmp	x10, x28
	b.ge	.LBB2_475
// %bb.468:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_470
// %bb.469:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s21, [x15]
	fmul	s20, s21, v19.s[0]
	fmul	s21, s21, v18.s[0]
	b	.LBB2_471
.LBB2_470:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s20, w14
	fmov	s21, s20
.LBB2_471:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s20, [x14]
	str	s21, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_473
// %bb.472:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s21, [x15]
	fmul	s20, s21, v17.s[0]
	fmul	s21, s21, v16.s[0]
	b	.LBB2_474
.LBB2_473:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s20, w10
	fmov	s21, s20
.LBB2_474:                              //   in Loop: Header=BB2_428 Depth=3
	str	s20, [x14, #8192]
	str	s21, [x14, #12288]
.LBB2_475:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #5
	orr	x10, x2, x10
	cmp	x10, x28
	b.ge	.LBB2_483
// %bb.476:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_478
// %bb.477:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s21, [x15]
	fmul	s20, s21, v19.s[1]
	fmul	s21, s21, v18.s[1]
	b	.LBB2_479
.LBB2_478:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s20, w14
	fmov	s21, s20
.LBB2_479:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s20, [x14]
	str	s21, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_481
// %bb.480:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s21, [x15]
	fmul	s20, s21, v17.s[1]
	fmul	s21, s21, v16.s[1]
	b	.LBB2_482
.LBB2_481:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s20, w10
	fmov	s21, s20
.LBB2_482:                              //   in Loop: Header=BB2_428 Depth=3
	str	s20, [x14, #8192]
	str	s21, [x14, #12288]
.LBB2_483:                              //   in Loop: Header=BB2_428 Depth=3
	orr	x10, x2, #0x6
	cmp	x10, x28
	b.ge	.LBB2_491
// %bb.484:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_486
// %bb.485:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s21, [x15]
	fmul	s20, s21, v19.s[2]
	fmul	s21, s21, v18.s[2]
	b	.LBB2_487
.LBB2_486:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s20, w14
	fmov	s21, s20
.LBB2_487:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s20, [x14]
	str	s21, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_489
// %bb.488:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s21, [x15]
	fmul	s20, s21, v17.s[2]
	fmul	s21, s21, v16.s[2]
	b	.LBB2_490
.LBB2_489:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s20, w10
	fmov	s21, s20
.LBB2_490:                              //   in Loop: Header=BB2_428 Depth=3
	str	s20, [x14, #8192]
	str	s21, [x14, #12288]
.LBB2_491:                              //   in Loop: Header=BB2_428 Depth=3
	orr	x10, x2, #0x7
	cmp	x10, x28
	b.ge	.LBB2_499
// %bb.492:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_494
// %bb.493:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s20, [x15]
	fmul	s19, s20, v19.s[3]
	fmul	s18, s20, v18.s[3]
	b	.LBB2_495
.LBB2_494:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s19, w14
	fmov	s18, s19
.LBB2_495:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s19, [x14]
	str	s18, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_497
// %bb.496:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s18, [x15]
	fmul	s17, s18, v17.s[3]
	fmul	s16, s18, v16.s[3]
	b	.LBB2_498
.LBB2_497:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s17, w10
	fmov	s16, s17
.LBB2_498:                              //   in Loop: Header=BB2_428 Depth=3
	str	s17, [x14, #8192]
	str	s16, [x14, #12288]
.LBB2_499:                              //   in Loop: Header=BB2_428 Depth=3
	orr	x10, x2, #0x8
	cmp	x10, x28
	b.ge	.LBB2_507
// %bb.500:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_502
// %bb.501:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s17, [x15]
	fmul	s16, s17, v7.s[0]
	fmul	s17, s17, v6.s[0]
	b	.LBB2_503
.LBB2_502:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s16, w14
	fmov	s17, s16
.LBB2_503:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s16, [x14]
	str	s17, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_505
// %bb.504:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s17, [x15]
	fmul	s16, s17, v5.s[0]
	fmul	s17, s17, v4.s[0]
	b	.LBB2_506
.LBB2_505:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s16, w10
	fmov	s17, s16
.LBB2_506:                              //   in Loop: Header=BB2_428 Depth=3
	str	s16, [x14, #8192]
	str	s17, [x14, #12288]
.LBB2_507:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #9
	orr	x10, x2, x10
	cmp	x10, x28
	b.ge	.LBB2_515
// %bb.508:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_510
// %bb.509:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s17, [x15]
	fmul	s16, s17, v7.s[1]
	fmul	s17, s17, v6.s[1]
	b	.LBB2_511
.LBB2_510:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s16, w14
	fmov	s17, s16
.LBB2_511:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s16, [x14]
	str	s17, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_513
// %bb.512:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s17, [x15]
	fmul	s16, s17, v5.s[1]
	fmul	s17, s17, v4.s[1]
	b	.LBB2_514
.LBB2_513:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s16, w10
	fmov	s17, s16
.LBB2_514:                              //   in Loop: Header=BB2_428 Depth=3
	str	s16, [x14, #8192]
	str	s17, [x14, #12288]
.LBB2_515:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #10
	orr	x10, x2, x10
	cmp	x10, x28
	b.ge	.LBB2_523
// %bb.516:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_518
// %bb.517:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s17, [x15]
	fmul	s16, s17, v7.s[2]
	fmul	s17, s17, v6.s[2]
	b	.LBB2_519
.LBB2_518:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s16, w14
	fmov	s17, s16
.LBB2_519:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s16, [x14]
	str	s17, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_521
// %bb.520:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s17, [x15]
	fmul	s16, s17, v5.s[2]
	fmul	s17, s17, v4.s[2]
	b	.LBB2_522
.LBB2_521:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s16, w10
	fmov	s17, s16
.LBB2_522:                              //   in Loop: Header=BB2_428 Depth=3
	str	s16, [x14, #8192]
	str	s17, [x14, #12288]
.LBB2_523:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #11
	orr	x10, x2, x10
	cmp	x10, x28
	b.ge	.LBB2_531
// %bb.524:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_526
// %bb.525:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s16, [x15]
	fmul	s7, s16, v7.s[3]
	fmul	s6, s16, v6.s[3]
	b	.LBB2_527
.LBB2_526:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s7, w14
	fmov	s6, s7
.LBB2_527:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s7, [x14]
	str	s6, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_529
// %bb.528:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s6, [x15]
	fmul	s5, s6, v5.s[3]
	fmul	s4, s6, v4.s[3]
	b	.LBB2_530
.LBB2_529:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s5, w10
	fmov	s4, s5
.LBB2_530:                              //   in Loop: Header=BB2_428 Depth=3
	str	s5, [x14, #8192]
	str	s4, [x14, #12288]
.LBB2_531:                              //   in Loop: Header=BB2_428 Depth=3
	orr	x10, x2, #0xc
	cmp	x10, x28
	b.ge	.LBB2_539
// %bb.532:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_534
// %bb.533:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s5, [x15]
	fmul	s4, s5, v3.s[0]
	fmul	s5, s5, v2.s[0]
	b	.LBB2_535
.LBB2_534:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s4, w14
	fmov	s5, s4
.LBB2_535:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s4, [x14]
	str	s5, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_537
// %bb.536:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s5, [x15]
	fmul	s4, s5, v1.s[0]
	fmul	s5, s5, v0.s[0]
	b	.LBB2_538
.LBB2_537:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s4, w10
	fmov	s5, s4
.LBB2_538:                              //   in Loop: Header=BB2_428 Depth=3
	str	s4, [x14, #8192]
	str	s5, [x14, #12288]
.LBB2_539:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #13
	orr	x10, x2, x10
	cmp	x10, x28
	b.ge	.LBB2_547
// %bb.540:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_542
// %bb.541:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s5, [x15]
	fmul	s4, s5, v3.s[1]
	fmul	s5, s5, v2.s[1]
	b	.LBB2_543
.LBB2_542:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s4, w14
	fmov	s5, s4
.LBB2_543:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s4, [x14]
	str	s5, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_545
// %bb.544:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s5, [x15]
	fmul	s4, s5, v1.s[1]
	fmul	s5, s5, v0.s[1]
	b	.LBB2_546
.LBB2_545:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s4, w10
	fmov	s5, s4
.LBB2_546:                              //   in Loop: Header=BB2_428 Depth=3
	str	s4, [x14, #8192]
	str	s5, [x14, #12288]
.LBB2_547:                              //   in Loop: Header=BB2_428 Depth=3
	orr	x10, x2, #0xe
	cmp	x10, x28
	b.ge	.LBB2_555
// %bb.548:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_550
// %bb.549:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s5, [x15]
	fmul	s4, s5, v3.s[2]
	fmul	s5, s5, v2.s[2]
	b	.LBB2_551
.LBB2_550:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s4, w14
	fmov	s5, s4
.LBB2_551:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s4, [x14]
	str	s5, [x14, #4096]
	cmp	x10, x11
	b.ge	.LBB2_553
// %bb.552:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s5, [x15]
	fmul	s4, s5, v1.s[2]
	fmul	s5, s5, v0.s[2]
	b	.LBB2_554
.LBB2_553:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s4, w10
	fmov	s5, s4
.LBB2_554:                              //   in Loop: Header=BB2_428 Depth=3
	str	s4, [x14, #8192]
	str	s5, [x14, #12288]
.LBB2_555:                              //   in Loop: Header=BB2_428 Depth=3
	orr	x10, x2, #0xf
	cmp	x10, x28
	b.ge	.LBB2_427
// %bb.556:                             //   in Loop: Header=BB2_428 Depth=3
	cmp	x10, x0
	b.ge	.LBB2_558
// %bb.557:                             //   in Loop: Header=BB2_428 Depth=3
	ldr	s4, [x15]
	fmul	s3, s4, v3.s[3]
	fmul	s2, s4, v2.s[3]
	b	.LBB2_559
.LBB2_558:                              //   in Loop: Header=BB2_428 Depth=3
	mov	w14, #-8388608
	fmov	s3, w14
	fmov	s2, s3
.LBB2_559:                              //   in Loop: Header=BB2_428 Depth=3
	add	x14, x5, x10, lsl #2
	str	s3, [x14]
	str	s2, [x14, #4096]
	cmp	x10, x11
	b.lt	.LBB2_425
// %bb.560:                             //   in Loop: Header=BB2_428 Depth=3
	mov	w10, #-8388608
	fmov	s1, w10
	fmov	s0, s1
	b	.LBB2_426
.LBB2_561:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x2, [sp, #784]                  // 8-byte Folded Reload
	ldr	x3, [sp, #776]                  // 8-byte Folded Reload
	ldr	x4, [sp, #768]                  // 8-byte Folded Reload
	ldr	x7, [sp, #760]                  // 8-byte Folded Reload
	ldr	x30, [sp, #752]                 // 8-byte Folded Reload
	ldr	x14, [sp, #832]                 // 8-byte Folded Reload
	b	.LBB2_575
.LBB2_562:                              //   in Loop: Header=BB2_378 Depth=2
	ldrsw	x15, [x20, #76]
	cmp	w25, #1
	ldr	x13, [sp, #848]                 // 8-byte Folded Reload
	b.lt	.LBB2_579
// %bb.563:                             //   in Loop: Header=BB2_378 Depth=2
	cmp	w25, #8
	b.lo	.LBB2_566
// %bb.564:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #736]                  // 8-byte Folded Reload
	mul	x8, x8, x15
	add	x9, x14, x8, lsl #2
	add	x10, x14, x25, lsl #2
	add	x8, x10, x8, lsl #2
	cmp	x5, x8
	cset	w8, lo
	ldr	x10, [sp, #456]                 // 8-byte Folded Reload
	cmp	x9, x10
	b.hs	.LBB2_707
// %bb.565:                             //   in Loop: Header=BB2_378 Depth=2
	tbz	w8, #0, .LBB2_707
.LBB2_566:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
.LBB2_567:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x10, x8
	ldr	x9, [sp, #576]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_570
// %bb.568:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #744]                  // 8-byte Folded Reload
	ldr	x10, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x10, x13
	mul	x9, x9, x15
	add	x9, x14, x9, lsl #2
	ldr	x11, [sp, #576]                 // 8-byte Folded Reload
	mov	x10, x8
.LBB2_569:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x12, x10, #2
	ldr	s0, [x5, x12]
	str	s0, [x9, x12]
	add	x10, x10, #1
	subs	x11, x11, #1
	b.ne	.LBB2_569
.LBB2_570:                              //   in Loop: Header=BB2_378 Depth=2
	mvn	x8, x8
	add	x8, x8, x25
	cmp	x8, #7
	mov	w9, w25
	b.lo	.LBB2_580
// %bb.571:                             //   in Loop: Header=BB2_378 Depth=2
	sub	x8, x25, x10
	ldr	x9, [sp, #744]                  // 8-byte Folded Reload
	ldr	x11, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x11, x13
	madd	x9, x9, x15, x10
	add	x9, x14, x9, lsl #2
	add	x9, x9, #16
	ldr	x11, [sp, #568]                 // 8-byte Folded Reload
	add	x10, x11, x10, lsl #2
.LBB2_572:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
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
	b.ne	.LBB2_572
// %bb.573:                             //   in Loop: Header=BB2_378 Depth=2
	mov	w9, w25
	b	.LBB2_580
.LBB2_574:                              //   in Loop: Header=BB2_378 Depth=2
	sxtw	x0, w14
	sxtw	x11, w9
.LBB2_575:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	w14, w25
	ldr	x1, [sp, #680]                  // 8-byte Folded Reload
	ldr	x6, [sp, #672]                  // 8-byte Folded Reload
	mov	w15, #-8388608
	b.ge	.LBB2_637
// %bb.576:                             //   in Loop: Header=BB2_378 Depth=2
	sub	x8, x28, x0
	cmp	x8, #8
	mov	x9, x0
	b.lo	.LBB2_635
// %bb.577:                             //   in Loop: Header=BB2_378 Depth=2
	and	x9, x8, #0xfffffffffffffff8
	sub	x12, x9, #8
	lsr	x10, x12, #3
	add	x10, x10, #1
	cmp	x12, #24
	b.hs	.LBB2_628
// %bb.578:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x12, xzr
	b	.LBB2_630
.LBB2_579:                              //   in Loop: Header=BB2_378 Depth=2
	mov	w9, wzr
.LBB2_580:                              //   in Loop: Header=BB2_378 Depth=2
	sub	w8, w15, #1
	str	w8, [sp, #912]                  // 4-byte Folded Spill
	ldr	x8, [sp, #624]                  // 8-byte Folded Reload
	ldr	x10, [sp, #880]                 // 8-byte Folded Reload
	mul	x8, x10, x8
	str	x8, [sp, #792]                  // 8-byte Folded Spill
	cmp	w9, w15
	str	x14, [sp, #896]                 // 8-byte Folded Spill
	str	x15, [sp, #832]                 // 8-byte Folded Spill
	b.ge	.LBB2_582
// %bb.581:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #928]                  // 8-byte Folded Reload
	ldr	x10, [sp, #792]                 // 8-byte Folded Reload
	add	x8, x10, x8
	mul	x8, x8, x15
	add	x8, x8, w9, uxtw
	add	x0, x14, x8, lsl #2
	ldr	w8, [sp, #912]                  // 4-byte Folded Reload
	sub	w8, w8, w9
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	bl	memset
	ldr	x15, [sp, #832]                 // 8-byte Folded Reload
	ldr	x14, [sp, #896]                 // 8-byte Folded Reload
	ldr	x13, [sp, #848]                 // 8-byte Folded Reload
	movi	v10.4s, #67, lsl #24
	movi	v9.4s, #191, lsl #24
	movi	v8.4s, #63, lsl #24
	mvni	v31.4s, #127, msl #16
	ldr	x30, [sp, #752]                 // 8-byte Folded Reload
	ldr	x7, [sp, #760]                  // 8-byte Folded Reload
	ldr	x4, [sp, #768]                  // 8-byte Folded Reload
	ldr	x3, [sp, #776]                  // 8-byte Folded Reload
	ldr	x2, [sp, #784]                  // 8-byte Folded Reload
	add	x5, sp, #1480
	ldr	q30, [sp, #656]                 // 16-byte Folded Reload
.LBB2_582:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #608]                  // 8-byte Folded Reload
	ldr	x9, [sp, #880]                  // 8-byte Folded Reload
	mul	x8, x8, x9
	cmp	w25, #1
	str	x8, [sp, #728]                  // 8-byte Folded Spill
	b.lt	.LBB2_594
// %bb.583:                             //   in Loop: Header=BB2_378 Depth=2
	cmp	w25, #8
	b.lo	.LBB2_586
// %bb.584:                             //   in Loop: Header=BB2_378 Depth=2
	add	x8, x8, x13
	mul	x8, x8, x15
	add	x9, x14, x8, lsl #2
	ldr	x10, [sp, #464]                 // 8-byte Folded Reload
	cmp	x9, x10
	b.hs	.LBB2_709
// %bb.585:                             //   in Loop: Header=BB2_378 Depth=2
	add	x9, x14, x25, lsl #2
	add	x8, x9, x8, lsl #2
	cmp	x2, x8
	b.hs	.LBB2_709
.LBB2_586:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
.LBB2_587:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x9, x8
	cbz	x26, .LBB2_590
// %bb.588:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #632]                  // 8-byte Folded Reload
	ldr	x10, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x10, x13
	mul	x9, x9, x15
	add	x10, x14, x9, lsl #2
	mov	x11, x26
	mov	x9, x8
.LBB2_589:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x12, x9, #2
	ldr	s0, [x2, x12]
	str	s0, [x10, x12]
	add	x9, x9, #1
	subs	x11, x11, #1
	b.ne	.LBB2_589
.LBB2_590:                              //   in Loop: Header=BB2_378 Depth=2
	mvn	x8, x8
	add	x8, x8, x25
	cmp	x8, #3
	mov	w10, w25
	b.lo	.LBB2_595
// %bb.591:                             //   in Loop: Header=BB2_378 Depth=2
	sub	x8, x25, x9
	ldr	x10, [sp, #632]                 // 8-byte Folded Reload
	ldr	x11, [sp, #880]                 // 8-byte Folded Reload
	madd	x10, x10, x11, x13
	madd	x10, x10, x15, x9
	add	x10, x14, x10, lsl #2
	add	x10, x10, #8
	ldr	x11, [sp, #440]                 // 8-byte Folded Reload
	add	x9, x11, x9, lsl #2
.LBB2_592:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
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
	b.ne	.LBB2_592
// %bb.593:                             //   in Loop: Header=BB2_378 Depth=2
	mov	w10, w25
	b	.LBB2_595
.LBB2_594:                              //   in Loop: Header=BB2_378 Depth=2
	mov	w10, wzr
.LBB2_595:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #616]                  // 8-byte Folded Reload
	ldr	x9, [sp, #880]                  // 8-byte Folded Reload
	mul	x8, x9, x8
	str	x8, [sp, #736]                  // 8-byte Folded Spill
	cmp	w10, w15
	b.ge	.LBB2_597
// %bb.596:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #928]                  // 8-byte Folded Reload
	ldr	x9, [sp, #736]                  // 8-byte Folded Reload
	add	x8, x9, x8
	mul	x8, x8, x15
	add	x8, x8, w10, uxtw
	add	x0, x14, x8, lsl #2
	ldr	w8, [sp, #912]                  // 4-byte Folded Reload
	sub	w8, w8, w10
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	bl	memset
	ldr	x15, [sp, #832]                 // 8-byte Folded Reload
	ldr	x14, [sp, #896]                 // 8-byte Folded Reload
	ldr	x13, [sp, #848]                 // 8-byte Folded Reload
	movi	v10.4s, #67, lsl #24
	movi	v9.4s, #191, lsl #24
	movi	v8.4s, #63, lsl #24
	mvni	v31.4s, #127, msl #16
	ldr	x30, [sp, #752]                 // 8-byte Folded Reload
	ldr	x7, [sp, #760]                  // 8-byte Folded Reload
	ldr	x4, [sp, #768]                  // 8-byte Folded Reload
	ldr	x3, [sp, #776]                  // 8-byte Folded Reload
	ldr	x2, [sp, #784]                  // 8-byte Folded Reload
	add	x5, sp, #1480
	ldr	q30, [sp, #656]                 // 16-byte Folded Reload
.LBB2_597:                              //   in Loop: Header=BB2_378 Depth=2
	orr	x16, x13, #0x1
	cmp	w25, #1
	b.lt	.LBB2_609
// %bb.598:                             //   in Loop: Header=BB2_378 Depth=2
	cmp	w25, #8
	b.lo	.LBB2_601
// %bb.599:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #712]                  // 8-byte Folded Reload
	add	x8, x8, x16
	mul	x8, x8, x15
	add	x9, x14, x8, lsl #2
	ldr	x10, [sp, #472]                 // 8-byte Folded Reload
	cmp	x9, x10
	b.hs	.LBB2_711
// %bb.600:                             //   in Loop: Header=BB2_378 Depth=2
	add	x9, x14, x25, lsl #2
	add	x8, x9, x8, lsl #2
	cmp	x3, x8
	b.hs	.LBB2_711
.LBB2_601:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
.LBB2_602:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x9, x8
	cbz	x26, .LBB2_605
// %bb.603:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #744]                  // 8-byte Folded Reload
	ldr	x10, [sp, #816]                 // 8-byte Folded Reload
	ldr	x11, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x11, x10
	mul	x9, x9, x15
	add	x10, x14, x9, lsl #2
	mov	x11, x26
	mov	x9, x8
.LBB2_604:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x12, x9, #2
	ldr	s0, [x3, x12]
	str	s0, [x10, x12]
	add	x9, x9, #1
	subs	x11, x11, #1
	b.ne	.LBB2_604
.LBB2_605:                              //   in Loop: Header=BB2_378 Depth=2
	mvn	x8, x8
	add	x8, x8, x25
	cmp	x8, #3
	mov	w10, w25
	b.lo	.LBB2_610
// %bb.606:                             //   in Loop: Header=BB2_378 Depth=2
	sub	x8, x25, x9
	ldr	x10, [sp, #744]                 // 8-byte Folded Reload
	ldr	x11, [sp, #816]                 // 8-byte Folded Reload
	ldr	x12, [sp, #880]                 // 8-byte Folded Reload
	madd	x10, x10, x12, x11
	madd	x10, x10, x15, x9
	add	x10, x14, x10, lsl #2
	add	x10, x10, #8
	ldr	x11, [sp, #432]                 // 8-byte Folded Reload
	add	x9, x11, x9, lsl #2
.LBB2_607:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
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
	b.ne	.LBB2_607
// %bb.608:                             //   in Loop: Header=BB2_378 Depth=2
	mov	w10, w25
	b	.LBB2_610
.LBB2_609:                              //   in Loop: Header=BB2_378 Depth=2
	mov	w10, wzr
.LBB2_610:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #928]                  // 8-byte Folded Reload
	orr	x17, x8, #0x1
	cmp	w10, w15
	b.ge	.LBB2_612
// %bb.611:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #792]                  // 8-byte Folded Reload
	add	x8, x8, x17
	mul	x8, x8, x15
	add	x8, x8, w10, uxtw
	add	x0, x14, x8, lsl #2
	ldr	w8, [sp, #912]                  // 4-byte Folded Reload
	sub	w8, w8, w10
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	str	x16, [sp, #928]                 // 8-byte Folded Spill
	str	x17, [sp, #792]                 // 8-byte Folded Spill
	bl	memset
	ldr	x17, [sp, #792]                 // 8-byte Folded Reload
	ldr	x16, [sp, #928]                 // 8-byte Folded Reload
	ldr	x15, [sp, #832]                 // 8-byte Folded Reload
	ldr	x14, [sp, #896]                 // 8-byte Folded Reload
	ldr	x13, [sp, #848]                 // 8-byte Folded Reload
	movi	v10.4s, #67, lsl #24
	movi	v9.4s, #191, lsl #24
	movi	v8.4s, #63, lsl #24
	mvni	v31.4s, #127, msl #16
	ldr	x30, [sp, #752]                 // 8-byte Folded Reload
	ldr	x7, [sp, #760]                  // 8-byte Folded Reload
	ldr	x4, [sp, #768]                  // 8-byte Folded Reload
	ldr	x3, [sp, #776]                  // 8-byte Folded Reload
	ldr	x2, [sp, #784]                  // 8-byte Folded Reload
	add	x5, sp, #1480
	ldr	q30, [sp, #656]                 // 16-byte Folded Reload
.LBB2_612:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	w25, #1
	b.lt	.LBB2_624
// %bb.613:                             //   in Loop: Header=BB2_378 Depth=2
	cmp	w25, #8
	b.lo	.LBB2_616
// %bb.614:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #728]                  // 8-byte Folded Reload
	add	x8, x8, x16
	mul	x8, x8, x15
	add	x9, x14, x8, lsl #2
	ldr	x10, [sp, #480]                 // 8-byte Folded Reload
	cmp	x9, x10
	b.hs	.LBB2_713
// %bb.615:                             //   in Loop: Header=BB2_378 Depth=2
	add	x9, x14, x25, lsl #2
	add	x8, x9, x8, lsl #2
	cmp	x4, x8
	b.hs	.LBB2_713
.LBB2_616:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
.LBB2_617:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x9, x8
	cbz	x26, .LBB2_620
// %bb.618:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #632]                  // 8-byte Folded Reload
	ldr	x10, [sp, #816]                 // 8-byte Folded Reload
	ldr	x11, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x11, x10
	mul	x9, x9, x15
	add	x10, x14, x9, lsl #2
	mov	x11, x26
	mov	x9, x8
.LBB2_619:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x12, x9, #2
	ldr	s0, [x4, x12]
	str	s0, [x10, x12]
	add	x9, x9, #1
	subs	x11, x11, #1
	b.ne	.LBB2_619
.LBB2_620:                              //   in Loop: Header=BB2_378 Depth=2
	mvn	x8, x8
	add	x8, x8, x25
	cmp	x8, #3
	mov	w10, w25
	b.lo	.LBB2_625
// %bb.621:                             //   in Loop: Header=BB2_378 Depth=2
	sub	x8, x25, x9
	ldr	x10, [sp, #632]                 // 8-byte Folded Reload
	ldr	x11, [sp, #816]                 // 8-byte Folded Reload
	ldr	x12, [sp, #880]                 // 8-byte Folded Reload
	madd	x10, x10, x12, x11
	madd	x10, x10, x15, x9
	add	x10, x14, x10, lsl #2
	add	x10, x10, #8
	ldr	x11, [sp, #424]                 // 8-byte Folded Reload
	add	x9, x11, x9, lsl #2
.LBB2_622:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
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
	b.ne	.LBB2_622
// %bb.623:                             //   in Loop: Header=BB2_378 Depth=2
	mov	w10, w25
	b	.LBB2_625
.LBB2_624:                              //   in Loop: Header=BB2_378 Depth=2
	mov	w10, wzr
.LBB2_625:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	w10, w15
	b.ge	.LBB2_627
// %bb.626:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #736]                  // 8-byte Folded Reload
	add	x8, x8, x17
	mul	x8, x8, x15
	add	x8, x8, w10, uxtw
	add	x0, x14, x8, lsl #2
	ldr	w8, [sp, #912]                  // 4-byte Folded Reload
	sub	w8, w8, w10
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	bl	memset
	ldr	x13, [sp, #848]                 // 8-byte Folded Reload
	movi	v10.4s, #67, lsl #24
	movi	v9.4s, #191, lsl #24
	movi	v8.4s, #63, lsl #24
	mvni	v31.4s, #127, msl #16
	ldr	x30, [sp, #752]                 // 8-byte Folded Reload
	ldr	x7, [sp, #760]                  // 8-byte Folded Reload
	ldr	x4, [sp, #768]                  // 8-byte Folded Reload
	ldr	x3, [sp, #776]                  // 8-byte Folded Reload
	ldr	x2, [sp, #784]                  // 8-byte Folded Reload
	add	x5, sp, #1480
	ldr	q30, [sp, #656]                 // 16-byte Folded Reload
.LBB2_627:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x15, [sp, #720]                 // 8-byte Folded Reload
	b	.LBB2_377
.LBB2_628:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x12, xzr
	and	x13, x10, #0x3ffffffffffffffc
	ldr	x14, [sp, #496]                 // 8-byte Folded Reload
	add	x14, x14, x0, lsl #2
.LBB2_629:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x14]
	stp	q31, q31, [x14, #32]
	stp	q31, q31, [x14, #-64]
	add	x12, x12, #32
	subs	x13, x13, #4
	stp	q31, q31, [x14, #-32]
	add	x14, x14, #128
	b.ne	.LBB2_629
.LBB2_630:                              //   in Loop: Header=BB2_378 Depth=2
	and	x10, x10, #0x3
	cbz	x10, .LBB2_633
// %bb.631:                             //   in Loop: Header=BB2_378 Depth=2
	add	x12, x0, x12
	ldr	x13, [sp, #568]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_632:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x12, #-16]
	add	x12, x12, #32
	subs	x10, x10, #1
	b.ne	.LBB2_632
.LBB2_633:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	x8, x9
	ldr	x14, [sp, #832]                 // 8-byte Folded Reload
	b.eq	.LBB2_637
// %bb.634:                             //   in Loop: Header=BB2_378 Depth=2
	add	x9, x0, x9
.LBB2_635:                              //   in Loop: Header=BB2_378 Depth=2
	sub	x8, x28, x9
	add	x9, x5, x9, lsl #2
.LBB2_636:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	subs	x8, x8, #1
	str	w15, [x9], #4
	b.ne	.LBB2_636
.LBB2_637:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #792]                  // 8-byte Folded Reload
	cmp	w8, w25
	b.ge	.LBB2_650
// %bb.638:                             //   in Loop: Header=BB2_378 Depth=2
	sub	x8, x28, x11
	cmp	x8, #8
	mov	x9, x11
	b.lo	.LBB2_648
// %bb.639:                             //   in Loop: Header=BB2_378 Depth=2
	and	x9, x8, #0xfffffffffffffff8
	sub	x12, x9, #8
	lsr	x10, x12, #3
	add	x10, x10, #1
	cmp	x12, #24
	b.hs	.LBB2_641
// %bb.640:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x12, xzr
	b	.LBB2_643
.LBB2_641:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x12, xzr
	and	x13, x10, #0x3ffffffffffffffc
	ldr	x14, [sp, #520]                 // 8-byte Folded Reload
	add	x14, x14, x11, lsl #2
.LBB2_642:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x14, #-112]
	stp	q31, q31, [x14, #-80]
	stp	q31, q31, [x14, #-48]
	stp	q31, q31, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_642
.LBB2_643:                              //   in Loop: Header=BB2_378 Depth=2
	and	x10, x10, #0x3
	cbz	x10, .LBB2_646
// %bb.644:                             //   in Loop: Header=BB2_378 Depth=2
	add	x12, x11, x12
	ldr	x13, [sp, #552]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_645:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x12, #-16]
	add	x12, x12, #32
	subs	x10, x10, #1
	b.ne	.LBB2_645
.LBB2_646:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	x8, x9
	ldr	x14, [sp, #832]                 // 8-byte Folded Reload
	b.eq	.LBB2_650
// %bb.647:                             //   in Loop: Header=BB2_378 Depth=2
	add	x9, x11, x9
.LBB2_648:                              //   in Loop: Header=BB2_378 Depth=2
	sub	x8, x28, x9
	add	x9, x3, x9, lsl #2
.LBB2_649:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	subs	x8, x8, #1
	str	w15, [x9], #4
	b.ne	.LBB2_649
.LBB2_650:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	w14, w25
	b.ge	.LBB2_663
// %bb.651:                             //   in Loop: Header=BB2_378 Depth=2
	sub	x8, x28, x0
	cmp	x8, #8
	b.lo	.LBB2_661
// %bb.652:                             //   in Loop: Header=BB2_378 Depth=2
	and	x9, x8, #0xfffffffffffffff8
	sub	x12, x9, #8
	lsr	x10, x12, #3
	add	x10, x10, #1
	cmp	x12, #24
	b.hs	.LBB2_654
// %bb.653:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x12, xzr
	b	.LBB2_656
.LBB2_654:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x12, xzr
	and	x13, x10, #0x3ffffffffffffffc
	ldr	x14, [sp, #512]                 // 8-byte Folded Reload
	add	x14, x14, x0, lsl #2
.LBB2_655:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x14, #-112]
	stp	q31, q31, [x14, #-80]
	stp	q31, q31, [x14, #-48]
	stp	q31, q31, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_655
.LBB2_656:                              //   in Loop: Header=BB2_378 Depth=2
	and	x10, x10, #0x3
	cbz	x10, .LBB2_659
// %bb.657:                             //   in Loop: Header=BB2_378 Depth=2
	add	x12, x0, x12
	ldr	x13, [sp, #544]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_658:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x12, #-16]
	add	x12, x12, #32
	subs	x10, x10, #1
	b.ne	.LBB2_658
.LBB2_659:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	x8, x9
	b.eq	.LBB2_663
// %bb.660:                             //   in Loop: Header=BB2_378 Depth=2
	add	x0, x0, x9
.LBB2_661:                              //   in Loop: Header=BB2_378 Depth=2
	sub	x8, x28, x0
	add	x9, x2, x0, lsl #2
.LBB2_662:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	subs	x8, x8, #1
	str	w15, [x9], #4
	b.ne	.LBB2_662
.LBB2_663:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x8, [sp, #792]                  // 8-byte Folded Reload
	cmp	w8, w25
	ldr	x0, [sp, #688]                  // 8-byte Folded Reload
	b.ge	.LBB2_676
// %bb.664:                             //   in Loop: Header=BB2_378 Depth=2
	sub	x8, x28, x11
	cmp	x8, #8
	b.lo	.LBB2_674
// %bb.665:                             //   in Loop: Header=BB2_378 Depth=2
	and	x9, x8, #0xfffffffffffffff8
	sub	x12, x9, #8
	lsr	x10, x12, #3
	add	x10, x10, #1
	cmp	x12, #24
	b.hs	.LBB2_667
// %bb.666:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x12, xzr
	b	.LBB2_669
.LBB2_667:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x12, xzr
	and	x13, x10, #0x3ffffffffffffffc
	ldr	x14, [sp, #504]                 // 8-byte Folded Reload
	add	x14, x14, x11, lsl #2
.LBB2_668:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x14, #-112]
	stp	q31, q31, [x14, #-80]
	stp	q31, q31, [x14, #-48]
	stp	q31, q31, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_668
.LBB2_669:                              //   in Loop: Header=BB2_378 Depth=2
	and	x10, x10, #0x3
	cbz	x10, .LBB2_672
// %bb.670:                             //   in Loop: Header=BB2_378 Depth=2
	add	x12, x11, x12
	ldr	x13, [sp, #536]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_671:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	stp	q31, q31, [x12, #-16]
	add	x12, x12, #32
	subs	x10, x10, #1
	b.ne	.LBB2_671
.LBB2_672:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	x8, x9
	b.eq	.LBB2_676
// %bb.673:                             //   in Loop: Header=BB2_378 Depth=2
	add	x11, x11, x9
.LBB2_674:                              //   in Loop: Header=BB2_378 Depth=2
	sub	x8, x28, x11
	add	x9, x4, x11, lsl #2
.LBB2_675:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	subs	x8, x8, #1
	str	w15, [x9], #4
	b.ne	.LBB2_675
.LBB2_676:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x10, xzr
	ldr	x8, [sp, #800]                  // 8-byte Folded Reload
	lsl	x8, x8, #1
	str	x8, [sp, #928]                  // 8-byte Folded Spill
	mov	w8, #1
	b	.LBB2_678
.LBB2_677:                              //   in Loop: Header=BB2_678 Depth=3
	mov	w8, wzr
	mov	w10, #1
	tbz	w11, #0, .LBB2_375
.LBB2_678:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_680 Depth 4
                                        //           Child Loop BB2_685 Depth 5
                                        //           Child Loop BB2_688 Depth 5
                                        //           Child Loop BB2_692 Depth 5
                                        //           Child Loop BB2_695 Depth 5
                                        //           Child Loop BB2_701 Depth 5
                                        //           Child Loop BB2_706 Depth 5
	mov	x16, xzr
	mov	w11, w8
	lsl	x8, x10, #13
	add	x12, x1, x8
	add	x13, x5, x8
	add	x14, x6, x8
	mov	w8, #1
	b	.LBB2_680
.LBB2_679:                              //   in Loop: Header=BB2_680 Depth=4
	mov	w8, wzr
	mov	w16, #1
	tbz	w15, #0, .LBB2_677
.LBB2_680:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        //       Parent Loop BB2_678 Depth=3
                                        // =>      This Loop Header: Depth=4
                                        //           Child Loop BB2_685 Depth 5
                                        //           Child Loop BB2_688 Depth 5
                                        //           Child Loop BB2_692 Depth 5
                                        //           Child Loop BB2_695 Depth 5
                                        //           Child Loop BB2_701 Depth 5
                                        //           Child Loop BB2_706 Depth 5
	mov	w15, w8
	cmp	w25, #1
	b.lt	.LBB2_683
// %bb.681:                             //   in Loop: Header=BB2_680 Depth=4
	cmp	x19, #3
	b.hs	.LBB2_684
// %bb.682:                             //   in Loop: Header=BB2_680 Depth=4
	mov	x8, xzr
	mov	w9, #-8388608
	fmov	s1, w9
	cbnz	x26, .LBB2_687
	b	.LBB2_689
.LBB2_683:                              //   in Loop: Header=BB2_680 Depth=4
	mov	w8, #-8388608
	fmov	s1, w8
	b	.LBB2_689
.LBB2_684:                              //   in Loop: Header=BB2_680 Depth=4
	mov	x8, xzr
	add	x9, x12, x16, lsl #12
	mov	w17, #-8388608
	fmov	s1, w17
.LBB2_685:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        //       Parent Loop BB2_678 Depth=3
                                        //         Parent Loop BB2_680 Depth=4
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
	b.ne	.LBB2_685
// %bb.686:                             //   in Loop: Header=BB2_680 Depth=4
	neg	x8, x8
	cbz	x26, .LBB2_689
.LBB2_687:                              //   in Loop: Header=BB2_680 Depth=4
	add	x8, x8, x16, lsl #10
	add	x8, x13, x8, lsl #2
	mov	x9, x26
.LBB2_688:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        //       Parent Loop BB2_678 Depth=3
                                        //         Parent Loop BB2_680 Depth=4
                                        // =>        This Inner Loop Header: Depth=5
	ldr	s0, [x8], #4
	fcmp	s1, s0
	fcsel	s1, s0, s1, mi
	subs	x9, x9, #1
	b.ne	.LBB2_688
.LBB2_689:                              //   in Loop: Header=BB2_680 Depth=4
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
	cmp	w25, #4
	mov	w8, #2143289344
	dup	v18.4s, w8
	b.ge	.LBB2_691
// %bb.690:                             //   in Loop: Header=BB2_680 Depth=4
	mov	w8, wzr
	movi	d0, #0000000000000000
	b	.LBB2_693
.LBB2_691:                              //   in Loop: Header=BB2_680 Depth=4
	mov	x8, xzr
	dup	v19.4s, v1.s[0]
	add	x9, x13, x16, lsl #12
	movi	d0, #0000000000000000
.LBB2_692:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        //       Parent Loop BB2_678 Depth=3
                                        //         Parent Loop BB2_680 Depth=4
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
	cmp	x17, x28
	b.le	.LBB2_692
.LBB2_693:                              //   in Loop: Header=BB2_680 Depth=4
	cmp	w8, w25
	b.ge	.LBB2_696
// %bb.694:                             //   in Loop: Header=BB2_680 Depth=4
	mov	w9, w8
	sub	x8, x25, x9
	add	x9, x9, x16, lsl #10
	add	x9, x13, x9, lsl #2
.LBB2_695:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        //       Parent Loop BB2_678 Depth=3
                                        //         Parent Loop BB2_680 Depth=4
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
	b.ne	.LBB2_695
.LBB2_696:                              //   in Loop: Header=BB2_680 Depth=4
	cmp	w25, #1
	b.lt	.LBB2_679
// %bb.697:                             //   in Loop: Header=BB2_680 Depth=4
	cmp	w25, #8
	b.hs	.LBB2_699
// %bb.698:                             //   in Loop: Header=BB2_680 Depth=4
	mov	x9, xzr
	b	.LBB2_705
.LBB2_699:                              //   in Loop: Header=BB2_680 Depth=4
	dup	v1.4s, v0.s[0]
	mov	x8, xzr
	cbz	x7, .LBB2_702
// %bb.700:                             //   in Loop: Header=BB2_680 Depth=4
	add	x9, x14, x16, lsl #12
	mov	x17, x0
.LBB2_701:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        //       Parent Loop BB2_678 Depth=3
                                        //         Parent Loop BB2_680 Depth=4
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
	b.ne	.LBB2_701
.LBB2_702:                              //   in Loop: Header=BB2_680 Depth=4
	tbz	w30, #0, .LBB2_704
// %bb.703:                             //   in Loop: Header=BB2_680 Depth=4
	add	x9, x5, x10, lsl #13
	add	x9, x9, x16, lsl #12
	add	x8, x9, x8, lsl #2
	ldp	q2, q3, [x8]
	fdiv	v2.4s, v2.4s, v1.4s
	fdiv	v1.4s, v3.4s, v1.4s
	stp	q2, q1, [x8]
.LBB2_704:                              //   in Loop: Header=BB2_680 Depth=4
	cmp	x27, x25
	mov	x9, x27
	b.eq	.LBB2_679
.LBB2_705:                              //   in Loop: Header=BB2_680 Depth=4
	sub	x8, x25, x9
	add	x9, x9, x16, lsl #10
	add	x9, x13, x9, lsl #2
.LBB2_706:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        //       Parent Loop BB2_678 Depth=3
                                        //         Parent Loop BB2_680 Depth=4
                                        // =>        This Inner Loop Header: Depth=5
	ldr	s1, [x9]
	fdiv	s1, s1, s0
	str	s1, [x9], #4
	subs	x8, x8, #1
	b.ne	.LBB2_706
	b	.LBB2_679
.LBB2_707:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	x7, #24
	b.hs	.LBB2_715
// %bb.708:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
	b	.LBB2_717
.LBB2_709:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	x7, #24
	b.hs	.LBB2_721
// %bb.710:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
	b	.LBB2_723
.LBB2_711:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	x7, #24
	b.hs	.LBB2_727
// %bb.712:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
	b	.LBB2_729
.LBB2_713:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	x7, #24
	b.hs	.LBB2_733
// %bb.714:                             //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
	b	.LBB2_735
.LBB2_715:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #744]                  // 8-byte Folded Reload
	ldr	x10, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x10, x13
	mul	x9, x9, x15
	add	x9, x14, x9, lsl #2
	add	x9, x9, #64
	ldr	x10, [sp, #496]                 // 8-byte Folded Reload
	ldr	x11, [sp, #448]                 // 8-byte Folded Reload
.LBB2_716:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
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
	b.ne	.LBB2_716
.LBB2_717:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #592]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_720
// %bb.718:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #744]                  // 8-byte Folded Reload
	ldr	x10, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x10, x13
	madd	x9, x9, x15, x8
	add	x9, x14, x9, lsl #2
	add	x9, x9, #16
	ldr	x10, [sp, #568]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	ldr	x10, [sp, #592]                 // 8-byte Folded Reload
.LBB2_719:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x8, #-16]
	stp	q0, q1, [x9, #-16]
	subs	x10, x10, #1
	add	x9, x9, #32
	add	x8, x8, #32
	b.ne	.LBB2_719
.LBB2_720:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	x27, x25
	mov	x8, x27
	mov	w9, w25
	b.eq	.LBB2_580
	b	.LBB2_567
.LBB2_721:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #632]                  // 8-byte Folded Reload
	ldr	x10, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x10, x13
	mul	x9, x9, x15
	add	x9, x14, x9, lsl #2
	add	x9, x9, #64
	ldr	x10, [sp, #512]                 // 8-byte Folded Reload
	ldr	x11, [sp, #448]                 // 8-byte Folded Reload
.LBB2_722:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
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
	b.ne	.LBB2_722
.LBB2_723:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #592]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_726
// %bb.724:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #632]                  // 8-byte Folded Reload
	ldr	x10, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x10, x13
	madd	x9, x9, x15, x8
	add	x9, x14, x9, lsl #2
	add	x9, x9, #16
	ldr	x10, [sp, #544]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	ldr	x10, [sp, #592]                 // 8-byte Folded Reload
.LBB2_725:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x8, #-16]
	stp	q0, q1, [x9, #-16]
	subs	x10, x10, #1
	add	x9, x9, #32
	add	x8, x8, #32
	b.ne	.LBB2_725
.LBB2_726:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	x27, x25
	mov	x8, x27
	mov	w10, w25
	b.eq	.LBB2_595
	b	.LBB2_587
.LBB2_727:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #744]                  // 8-byte Folded Reload
	ldr	x10, [sp, #816]                 // 8-byte Folded Reload
	ldr	x11, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x11, x10
	mul	x9, x9, x15
	add	x9, x14, x9, lsl #2
	add	x9, x9, #64
	ldr	x10, [sp, #520]                 // 8-byte Folded Reload
	ldr	x11, [sp, #448]                 // 8-byte Folded Reload
.LBB2_728:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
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
	b.ne	.LBB2_728
.LBB2_729:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #592]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_732
// %bb.730:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #744]                  // 8-byte Folded Reload
	ldr	x10, [sp, #816]                 // 8-byte Folded Reload
	ldr	x11, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x11, x10
	madd	x9, x9, x15, x8
	add	x9, x14, x9, lsl #2
	add	x9, x9, #16
	ldr	x10, [sp, #552]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	ldr	x10, [sp, #592]                 // 8-byte Folded Reload
.LBB2_731:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x8, #-16]
	stp	q0, q1, [x9, #-16]
	subs	x10, x10, #1
	add	x9, x9, #32
	add	x8, x8, #32
	b.ne	.LBB2_731
.LBB2_732:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	x27, x25
	mov	x8, x27
	mov	w10, w25
	b.eq	.LBB2_610
	b	.LBB2_602
.LBB2_733:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #632]                  // 8-byte Folded Reload
	ldr	x10, [sp, #816]                 // 8-byte Folded Reload
	ldr	x11, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x11, x10
	mul	x9, x9, x15
	add	x9, x14, x9, lsl #2
	add	x9, x9, #64
	ldr	x10, [sp, #504]                 // 8-byte Folded Reload
	ldr	x11, [sp, #448]                 // 8-byte Folded Reload
.LBB2_734:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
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
	b.ne	.LBB2_734
.LBB2_735:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #592]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_738
// %bb.736:                             //   in Loop: Header=BB2_378 Depth=2
	ldr	x9, [sp, #632]                  // 8-byte Folded Reload
	ldr	x10, [sp, #816]                 // 8-byte Folded Reload
	ldr	x11, [sp, #880]                 // 8-byte Folded Reload
	madd	x9, x9, x11, x10
	madd	x9, x9, x15, x8
	add	x9, x14, x9, lsl #2
	add	x9, x9, #16
	ldr	x10, [sp, #536]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	ldr	x10, [sp, #592]                 // 8-byte Folded Reload
.LBB2_737:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x8, #-16]
	stp	q0, q1, [x9, #-16]
	subs	x10, x10, #1
	add	x9, x9, #32
	add	x8, x8, #32
	b.ne	.LBB2_737
.LBB2_738:                              //   in Loop: Header=BB2_378 Depth=2
	cmp	x27, x25
	mov	x8, x27
	mov	w10, w25
	b.eq	.LBB2_625
	b	.LBB2_617
.LBB2_739:                              //   in Loop: Header=BB2_378 Depth=2
	mov	x10, xzr
	add	x14, x14, #4
	mov	w9, #1
	movk	w9, #22656, lsl #16
.LBB2_740:                              //   Parent Loop BB2_373 Depth=1
                                        //     Parent Loop BB2_378 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x8, x10
	b.eq	.LBB2_743
// %bb.741:                             //   in Loop: Header=BB2_740 Depth=3
	ldr	w15, [x14, x10, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x10, x10, #1
	cmp	w15, w9
	b.lo	.LBB2_740
// %bb.742:                             //   in Loop: Header=BB2_378 Depth=2
	cmp	x10, x11
	b.lo	.LBB2_422
.LBB2_743:                              //   in Loop: Header=BB2_378 Depth=2
	ldr	w8, [x20, #52]
	ldr	x9, [sp, #848]                  // 8-byte Folded Reload
	add	w8, w9, w8
	add	w9, w8, #2
	b	.LBB2_423
.LBB2_744:
	add	w9, w8, #3
	add	w11, w8, #6
	cmp	w9, #0
	csel	w9, w11, w9, lt
	asr	w9, w9, #2
	cmp	w9, w22
	b.le	.LBB2_990
// %bb.745:
	add	w19, w15, w10
	ldr	w10, [sp, #876]                 // 4-byte Folded Reload
	cmp	w10, #0
	ldrsw	x10, [x20, #56]
	add	x13, sp, #1480
	mov	w11, w22
	cset	w12, eq
	str	w12, [sp, #372]                 // 4-byte Folded Spill
	add	x14, x13, #1, lsl #12           // =4096
	add	x12, x13, #2, lsl #12           // =8192
	stp	x12, x14, [sp, #424]            // 16-byte Folded Spill
	add	x12, x13, #3, lsl #12           // =12288
	str	x12, [sp, #416]                 // 8-byte Folded Spill
	mov	w12, w19
	sxtw	x14, w11
	sxtw	x27, w12
	add	x10, x10, #15
	and	x10, x10, #0xfffffffffffffff0
	orr	x12, x10, #0x4
	ldr	x11, [sp, #376]                 // 8-byte Folded Reload
	mov	w10, w11
	sxtw	x10, w10
	sxtw	x9, w9
	stp	x9, x10, [sp, #384]             // 16-byte Folded Spill
	lsl	w9, w22, #2
	neg	w10, w9
	str	w10, [sp, #408]                 // 4-byte Folded Spill
	sub	x10, x19, #1
	str	x10, [sp, #736]                 // 8-byte Folded Spill
	and	x10, x19, #0xfffffff8
	str	x10, [sp, #680]                 // 8-byte Folded Spill
	sub	x10, x10, #8
	str	x10, [sp, #672]                 // 8-byte Folded Spill
	lsr	x10, x10, #3
	add	x10, x10, #1
	and	x17, x19, #0x3
	and	x16, x10, #0x3ffffffffffffffe
	str	x16, [sp, #568]                 // 8-byte Folded Spill
	and	x16, x10, #0x3
	str	x16, [sp, #536]                 // 8-byte Folded Spill
	str	x10, [sp, #640]                 // 8-byte Folded Spill
	and	x10, x10, #0x3ffffffffffffffc
	stp	x10, x12, [sp, #472]            // 16-byte Folded Spill
	lsl	w10, w11, #2
	str	w10, [sp, #376]                 // 4-byte Folded Spill
	lsl	x21, x12, #2
	add	x10, x13, #32
	str	x10, [sp, #520]                 // 8-byte Folded Spill
	and	x10, x19, #0xfffffffc
	neg	x10, x10
	str	x10, [sp, #696]                 // 8-byte Folded Spill
	add	x10, x13, #8
	str	x10, [sp, #488]                 // 8-byte Folded Spill
	adrp	x10, .LCPI2_0
	ldr	q0, [x10, :lo12:.LCPI2_0]
	str	q0, [sp, #352]                  // 16-byte Folded Spill
	adrp	x10, .LCPI2_1
	ldr	q0, [x10, :lo12:.LCPI2_1]
	str	q0, [sp, #336]                  // 16-byte Folded Spill
	mov	w24, #4096
	fmov	d29, x24
	mov	w23, #8192
	fmov	d31, x23
	mvni	v8.4s, #127, msl #16
	movi	v9.4s, #63, lsl #24
	movi	v10.4s, #191, lsl #24
	movi	v11.4s, #67, lsl #24
	stp	q31, q29, [sp, #576]            // 32-byte Folded Spill
	str	x17, [sp, #632]                 // 8-byte Folded Spill
	str	x20, [sp, #560]                 // 8-byte Folded Spill
.LBB2_746:                              // =>This Loop Header: Depth=1
                                        //     Child Loop BB2_750 Depth 2
                                        //       Child Loop BB2_756 Depth 3
                                        //       Child Loop BB2_761 Depth 3
                                        //       Child Loop BB2_766 Depth 3
                                        //       Child Loop BB2_771 Depth 3
                                        //       Child Loop BB2_777 Depth 3
                                        //       Child Loop BB2_782 Depth 3
                                        //       Child Loop BB2_787 Depth 3
                                        //       Child Loop BB2_792 Depth 3
                                        //       Child Loop BB2_799 Depth 3
                                        //         Child Loop BB2_802 Depth 4
                                        //         Child Loop BB2_812 Depth 4
                                        //         Child Loop BB2_823 Depth 4
                                        //       Child Loop BB2_901 Depth 3
                                        //       Child Loop BB2_915 Depth 3
                                        //         Child Loop BB2_920 Depth 4
                                        //         Child Loop BB2_923 Depth 4
                                        //         Child Loop BB2_927 Depth 4
                                        //         Child Loop BB2_930 Depth 4
                                        //         Child Loop BB2_936 Depth 4
                                        //         Child Loop BB2_940 Depth 4
                                        //         Child Loop BB2_956 Depth 4
                                        //         Child Loop BB2_959 Depth 4
                                        //         Child Loop BB2_948 Depth 4
                                        //         Child Loop BB2_951 Depth 4
                                        //       Child Loop BB2_977 Depth 3
                                        //         Child Loop BB2_981 Depth 4
                                        //         Child Loop BB2_984 Depth 4
                                        //       Child Loop BB2_969 Depth 3
	sxtw	x9, w9
	str	x9, [sp, #528]                  // 8-byte Folded Spill
	lsl	w9, w14, #2
	sub	w28, w8, w9
	cmp	w28, #4
	mov	w10, #4
	csel	w25, w28, w10, lt
	cmp	w15, #1
	b.lt	.LBB2_988
// %bb.747:                             //   in Loop: Header=BB2_746 Depth=1
	str	x14, [sp, #400]                 // 8-byte Folded Spill
	mov	x0, xzr
	ldr	w10, [sp, #876]                 // 4-byte Folded Reload
	cmp	w10, #0
	cset	w10, ne
	sxtw	x11, w9
	str	x11, [sp, #768]                 // 8-byte Folded Spill
	cmp	w28, #3
	cset	w11, gt
	and	w10, w10, w11
	str	w10, [sp, #496]                 // 4-byte Folded Spill
	cmp	w28, #1
	cset	w10, lt
	orr	w11, w9, #0x1
	sxtw	x11, w11
	str	x11, [sp, #464]                 // 8-byte Folded Spill
	orr	w11, w9, #0x2
	sxtw	x11, w11
	orr	w9, w9, #0x3
	sxtw	x9, w9
	stp	x9, x11, [sp, #448]             // 16-byte Folded Spill
	ldr	w9, [sp, #372]                  // 4-byte Folded Reload
	orr	w9, w9, w10
	str	w9, [sp, #440]                  // 4-byte Folded Spill
	ldr	w9, [sp, #408]                  // 4-byte Folded Reload
	add	w8, w8, w9
	cmp	w8, #4
	mov	w9, #4
	csel	w8, w8, w9, lt
	cmp	w8, #1
	csinc	w9, w8, wzr, gt
	sub	x10, x9, #1
	add	w8, w9, #1
	str	x10, [sp, #688]                 // 8-byte Folded Spill
	dup	v0.2d, x10
	ldr	q1, [sp, #352]                  // 16-byte Folded Reload
	cmhs	v1.2d, v0.2d, v1.2d
	xtn	v1.2s, v1.2d
	mov	w10, v1.s[1]
	str	w10, [sp, #728]                 // 4-byte Folded Spill
	and	x8, x8, #0xe
	str	x8, [sp, #720]                  // 8-byte Folded Spill
	fmov	w8, s1
	str	w8, [sp, #712]                  // 4-byte Folded Spill
	ldr	q1, [sp, #336]                  // 16-byte Folded Reload
	cmhi	v0.2d, v0.2d, v1.2d
	xtn	v0.2s, v0.2d
	mov	w8, v0.s[1]
	str	w8, [sp, #624]                  // 4-byte Folded Spill
	fmov	w8, s0
	str	w8, [sp, #616]                  // 4-byte Folded Spill
	str	x9, [sp, #704]                  // 8-byte Folded Spill
	lsl	x8, x9, #12
	str	x8, [sp, #944]                  // 8-byte Folded Spill
	mov	w8, #1
	str	w8, [sp, #608]                  // 4-byte Folded Spill
	str	w28, [sp, #896]                 // 4-byte Folded Spill
	b	.LBB2_750
.LBB2_748:                              //   in Loop: Header=BB2_750 Depth=2
	ldr	x8, [x20]
	ldrsw	x9, [x20, #72]
	ldr	x22, [sp, #848]                 // 8-byte Folded Reload
	ldr	x10, [sp, #464]                 // 8-byte Folded Reload
	madd	x10, x1, x10, x22
	ldr	x11, [sp, #544]                 // 8-byte Folded Reload
	mul	x11, x11, x9
	mul	x10, x10, x9
	add	x5, x8, x11, lsl #2
	add	x6, x8, x10, lsl #2
	ldr	x10, [sp, #456]                 // 8-byte Folded Reload
	madd	x10, x1, x10, x22
	mul	x10, x10, x9
	add	x7, x8, x10, lsl #2
	ldr	x10, [sp, #448]                 // 8-byte Folded Reload
	madd	x10, x1, x10, x22
	mul	x9, x10, x9
	add	x8, x8, x9, lsl #2
	add	x1, sp, #1480
	str	w22, [sp, #8]
	str	x8, [sp]
	mov	x0, x20
	ldp	x3, x2, [sp, #424]              // 16-byte Folded Reload
	ldr	x4, [sp, #416]                  // 8-byte Folded Reload
	bl	mla_pv_row4
	mov	x0, x22
	movi	v11.4s, #67, lsl #24
	movi	v10.4s, #191, lsl #24
	movi	v9.4s, #63, lsl #24
	mvni	v8.4s, #127, msl #16
	ldp	q31, q29, [sp, #576]            // 32-byte Folded Reload
	ldr	q30, [sp, #656]                 // 16-byte Folded Reload
.LBB2_749:                              //   in Loop: Header=BB2_750 Depth=2
	add	x0, x0, #1
	ldrsw	x15, [x20, #48]
	ldr	w8, [sp, #608]                  // 4-byte Folded Reload
	add	w8, w8, #1
	str	w8, [sp, #608]                  // 4-byte Folded Spill
	cmp	x0, x15
	b.ge	.LBB2_987
.LBB2_750:                              //   Parent Loop BB2_746 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB2_756 Depth 3
                                        //       Child Loop BB2_761 Depth 3
                                        //       Child Loop BB2_766 Depth 3
                                        //       Child Loop BB2_771 Depth 3
                                        //       Child Loop BB2_777 Depth 3
                                        //       Child Loop BB2_782 Depth 3
                                        //       Child Loop BB2_787 Depth 3
                                        //       Child Loop BB2_792 Depth 3
                                        //       Child Loop BB2_799 Depth 3
                                        //         Child Loop BB2_802 Depth 4
                                        //         Child Loop BB2_812 Depth 4
                                        //         Child Loop BB2_823 Depth 4
                                        //       Child Loop BB2_901 Depth 3
                                        //       Child Loop BB2_915 Depth 3
                                        //         Child Loop BB2_920 Depth 4
                                        //         Child Loop BB2_923 Depth 4
                                        //         Child Loop BB2_927 Depth 4
                                        //         Child Loop BB2_930 Depth 4
                                        //         Child Loop BB2_936 Depth 4
                                        //         Child Loop BB2_940 Depth 4
                                        //         Child Loop BB2_956 Depth 4
                                        //         Child Loop BB2_959 Depth 4
                                        //         Child Loop BB2_948 Depth 4
                                        //         Child Loop BB2_951 Depth 4
                                        //       Child Loop BB2_977 Depth 3
                                        //         Child Loop BB2_981 Depth 4
                                        //         Child Loop BB2_984 Depth 4
                                        //       Child Loop BB2_969 Depth 3
	ldr	w8, [x20, #44]
	str	x8, [sp, #512]                  // 8-byte Folded Spill
	sxtw	x1, w8
	ldr	x8, [sp, #768]                  // 8-byte Folded Reload
	madd	x14, x1, x8, x0
	ldpsw	x10, x2, [x20, #64]
	mul	x9, x14, x10
	ldr	x8, [x20, #8]
	str	x10, [sp, #912]                 // 8-byte Folded Spill
	mul	x11, x10, x1
	cmp	w25, #1
	csel	x10, x11, xzr, gt
	add	x9, x8, x9, lsl #2
	lsl	x12, x11, #2
	cmp	w25, #3
	add	x11, x9, x10, lsl #2
	add	x13, x11, x12
	str	x9, [sp, #800]                  // 8-byte Folded Spill
	add	x12, x13, x12
	csel	x12, x9, x12, eq
	cmp	w25, #2
	csel	x13, x13, x9, gt
	str	x13, [sp, #784]                 // 8-byte Folded Spill
	csel	x12, x12, x9, gt
	str	x12, [sp, #776]                 // 8-byte Folded Spill
	str	x9, [sp, #832]                  // 8-byte Folded Spill
	str	x9, [sp, #816]                  // 8-byte Folded Spill
	str	x9, [sp, #792]                  // 8-byte Folded Spill
	cbz	w2, .LBB2_752
// %bb.751:                             //   in Loop: Header=BB2_750 Depth=2
	ldr	x12, [x20, #16]
	mul	x13, x14, x2
	add	x15, x12, x13, lsl #2
	mul	x12, x2, x1
	cmp	w25, #1
	csel	x13, x12, xzr, gt
	add	x13, x15, x13, lsl #2
	lsl	x12, x12, #2
	str	x13, [sp, #816]                 // 8-byte Folded Spill
	add	x13, x13, x12
	cmp	w25, #2
	csel	x13, x13, x15, gt
	str	x13, [sp, #800]                 // 8-byte Folded Spill
	add	x12, x13, x12
	cmp	w25, #3
	str	x15, [sp, #832]                 // 8-byte Folded Spill
	csel	x12, x12, x15, gt
	str	x12, [sp, #792]                 // 8-byte Folded Spill
.LBB2_752:                              //   in Loop: Header=BB2_750 Depth=2
	str	x14, [sp, #544]                 // 8-byte Folded Spill
	ldr	w12, [x20, #100]
	mov	w13, w19
	str	w12, [sp, #504]                 // 4-byte Folded Spill
	cbz	w12, .LBB2_796
// %bb.753:                             //   in Loop: Header=BB2_750 Depth=2
	ldr	x12, [sp, #912]                 // 8-byte Folded Reload
	cbz	w12, .LBB2_774
// %bb.754:                             //   in Loop: Header=BB2_750 Depth=2
	ldr	w9, [x9]
	and	w9, w9, #0x7fffffff
	mov	w12, #1484783616
	cmp	w9, w12
	mov	w13, w19
	b.hi	.LBB2_796
// %bb.755:                             //   in Loop: Header=BB2_750 Depth=2
	mov	x13, xzr
	ldr	x9, [sp, #528]                  // 8-byte Folded Reload
	madd	x9, x9, x1, x0
	ldr	x15, [sp, #912]                 // 8-byte Folded Reload
	mul	x12, x9, x15
	add	x9, x8, x12, lsl #2
	add	x14, x9, #4
	sub	x9, x15, #1
.LBB2_756:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x13
	b.eq	.LBB2_759
// %bb.757:                             //   in Loop: Header=BB2_756 Depth=3
	ldr	w15, [x14, x13, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x13, x13, #1
	mov	w16, #1
	movk	w16, #22656, lsl #16
	cmp	w15, w16
	b.lo	.LBB2_756
// %bb.758:                             //   in Loop: Header=BB2_750 Depth=2
	ldr	x14, [sp, #912]                 // 8-byte Folded Reload
	cmp	x13, x14
	mov	w13, w19
	b.lo	.LBB2_796
.LBB2_759:                              //   in Loop: Header=BB2_750 Depth=2
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w13, #1484783616
	cmp	w11, w13
	mov	w13, w19
	b.hi	.LBB2_796
// %bb.760:                             //   in Loop: Header=BB2_750 Depth=2
	mov	x11, xzr
	add	x12, x10, x12
	add	x12, x8, x12, lsl #2
	add	x12, x12, #4
.LBB2_761:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_764
// %bb.762:                             //   in Loop: Header=BB2_761 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_761
// %bb.763:                             //   in Loop: Header=BB2_750 Depth=2
	ldr	x12, [sp, #912]                 // 8-byte Folded Reload
	cmp	x11, x12
	mov	w13, w19
	b.lo	.LBB2_796
.LBB2_764:                              //   in Loop: Header=BB2_750 Depth=2
	ldr	x11, [sp, #784]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_796
// %bb.765:                             //   in Loop: Header=BB2_750 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #784]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_766:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_769
// %bb.767:                             //   in Loop: Header=BB2_766 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_766
// %bb.768:                             //   in Loop: Header=BB2_750 Depth=2
	ldr	x12, [sp, #912]                 // 8-byte Folded Reload
	cmp	x11, x12
	mov	w13, w19
	b.lo	.LBB2_796
.LBB2_769:                              //   in Loop: Header=BB2_750 Depth=2
	ldr	x11, [sp, #776]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_796
// %bb.770:                             //   in Loop: Header=BB2_750 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #776]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_771:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_774
// %bb.772:                             //   in Loop: Header=BB2_771 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_771
// %bb.773:                             //   in Loop: Header=BB2_750 Depth=2
	ldr	x9, [sp, #912]                  // 8-byte Folded Reload
	cmp	x11, x9
	mov	w13, w19
	b.lo	.LBB2_796
.LBB2_774:                              //   in Loop: Header=BB2_750 Depth=2
	cbz	w2, .LBB2_795
// %bb.775:                             //   in Loop: Header=BB2_750 Depth=2
	ldr	x9, [sp, #832]                  // 8-byte Folded Reload
	ldr	w9, [x9]
	and	w9, w9, #0x7fffffff
	mov	w11, #1484783616
	cmp	w9, w11
	mov	w13, w19
	b.hi	.LBB2_796
// %bb.776:                             //   in Loop: Header=BB2_750 Depth=2
	mov	x11, xzr
	ldr	x9, [sp, #832]                  // 8-byte Folded Reload
	add	x12, x9, #4
	sub	x9, x2, #1
.LBB2_777:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_780
// %bb.778:                             //   in Loop: Header=BB2_777 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_777
// %bb.779:                             //   in Loop: Header=BB2_750 Depth=2
	cmp	x11, x2
	mov	w13, w19
	b.lo	.LBB2_796
.LBB2_780:                              //   in Loop: Header=BB2_750 Depth=2
	ldr	x11, [sp, #816]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_796
// %bb.781:                             //   in Loop: Header=BB2_750 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #816]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_782:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_785
// %bb.783:                             //   in Loop: Header=BB2_782 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_782
// %bb.784:                             //   in Loop: Header=BB2_750 Depth=2
	cmp	x11, x2
	mov	w13, w19
	b.lo	.LBB2_796
.LBB2_785:                              //   in Loop: Header=BB2_750 Depth=2
	ldr	x11, [sp, #800]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_796
// %bb.786:                             //   in Loop: Header=BB2_750 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #800]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_787:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_790
// %bb.788:                             //   in Loop: Header=BB2_787 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_787
// %bb.789:                             //   in Loop: Header=BB2_750 Depth=2
	cmp	x11, x2
	mov	w13, w19
	b.lo	.LBB2_796
.LBB2_790:                              //   in Loop: Header=BB2_750 Depth=2
	ldr	x11, [sp, #792]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_796
// %bb.791:                             //   in Loop: Header=BB2_750 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #792]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_792:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_795
// %bb.793:                             //   in Loop: Header=BB2_792 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_792
// %bb.794:                             //   in Loop: Header=BB2_750 Depth=2
	cmp	x11, x2
	mov	w13, w19
	b.lo	.LBB2_796
.LBB2_795:                              //   in Loop: Header=BB2_750 Depth=2
	ldr	w9, [x20, #52]
	add	w9, w0, w9
	add	w13, w9, #1
.LBB2_796:                              //   in Loop: Header=BB2_750 Depth=2
	str	x1, [sp, #648]                  // 8-byte Folded Spill
	str	x0, [sp, #848]                  // 8-byte Folded Spill
	str	x13, [sp, #552]                 // 8-byte Folded Spill
	cmp	w13, #1
	b.lt	.LBB2_898
// %bb.797:                             //   in Loop: Header=BB2_750 Depth=2
	mov	x0, xzr
	ldr	x9, [sp, #552]                  // 8-byte Folded Reload
	mov	w1, w9
	ldr	x13, [sp, #912]                 // 8-byte Folded Reload
	and	x9, x13, #0xffffffff
	str	x9, [sp, #760]                  // 8-byte Folded Spill
	and	x9, x2, #0xffffffff
	str	x9, [sp, #752]                  // 8-byte Folded Spill
	ldr	x9, [sp, #528]                  // 8-byte Folded Reload
	ldr	x11, [sp, #848]                 // 8-byte Folded Reload
	ldr	x12, [sp, #648]                 // 8-byte Folded Reload
	madd	x9, x9, x12, x11
	mul	x9, x9, x13
	add	x8, x8, x9, lsl #2
	str	x8, [sp, #744]                  // 8-byte Folded Spill
	ldr	x8, [sp, #480]                  // 8-byte Folded Reload
	orr	x9, xzr, #0x8
	madd	x14, x8, x13, x9
	ldr	x6, [sp, #520]                  // 8-byte Folded Reload
	mov	w7, #8
	str	x2, [sp, #880]                  // 8-byte Folded Spill
	b	.LBB2_799
.LBB2_798:                              //   in Loop: Header=BB2_799 Depth=3
	add	x0, x0, #16
	add	x7, x7, #16
	ldr	x14, [sp, #928]                 // 8-byte Folded Reload
	add	x14, x14, #16
	add	x6, x6, #64
	cmp	x0, x1
	ldr	x2, [sp, #880]                  // 8-byte Folded Reload
	b.hs	.LBB2_898
.LBB2_799:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_802 Depth 4
                                        //         Child Loop BB2_812 Depth 4
                                        //         Child Loop BB2_823 Depth 4
	ldr	x8, [sp, #912]                  // 8-byte Folded Reload
	cmp	w8, #1
	b.lt	.LBB2_808
// %bb.800:                             //   in Loop: Header=BB2_799 Depth=3
	movi	v0.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	ldr	x12, [x20, #32]
	movi	v19.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	ldr	x8, [sp, #760]                  // 8-byte Folded Reload
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	ldr	x9, [sp, #776]                  // 8-byte Folded Reload
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	ldr	x11, [sp, #784]                 // 8-byte Folded Reload
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	add	x12, x12, x7, lsl #2
	ldr	x13, [sp, #744]                 // 8-byte Folded Reload
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	ldr	w15, [sp, #896]                 // 4-byte Folded Reload
	b	.LBB2_802
.LBB2_801:                              //   in Loop: Header=BB2_802 Depth=4
	ldr	s28, [x13], #4
	fmla	v18.4s, v26.4s, v28.s[0]
	fmla	v19.4s, v25.4s, v28.s[0]
	fmla	v20.4s, v27.4s, v28.s[0]
	fmla	v0.4s, v24.4s, v28.s[0]
	add	x11, x11, #4
	add	x9, x9, #4
	subs	x8, x8, #1
	add	x12, x12, x21
	b.eq	.LBB2_809
.LBB2_802:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_799 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	q26, q25, [x12, #-32]
	cmp	w25, #2
	ldp	q27, q24, [x12]
	b.lt	.LBB2_805
// %bb.803:                             //   in Loop: Header=BB2_802 Depth=4
	ldr	s28, [x13, x10, lsl #2]
	fmla	v2.4s, v26.4s, v28.s[0]
	fmla	v3.4s, v25.4s, v28.s[0]
	fmla	v4.4s, v27.4s, v28.s[0]
	fmla	v5.4s, v24.4s, v28.s[0]
	cmp	w25, #2
	b.gt	.LBB2_806
.LBB2_804:                              //   in Loop: Header=BB2_802 Depth=4
	cmp	w25, #4
	b.lt	.LBB2_801
	b	.LBB2_807
.LBB2_805:                              //   in Loop: Header=BB2_802 Depth=4
	cmp	w25, #2
	b.le	.LBB2_804
.LBB2_806:                              //   in Loop: Header=BB2_802 Depth=4
	ldr	s28, [x11]
	fmla	v6.4s, v26.4s, v28.s[0]
	fmla	v7.4s, v25.4s, v28.s[0]
	fmla	v16.4s, v27.4s, v28.s[0]
	fmla	v17.4s, v24.4s, v28.s[0]
	cmp	w25, #4
	b.lt	.LBB2_801
.LBB2_807:                              //   in Loop: Header=BB2_802 Depth=4
	ldr	s28, [x9]
	fmla	v21.4s, v26.4s, v28.s[0]
	fmla	v22.4s, v25.4s, v28.s[0]
	fmla	v23.4s, v27.4s, v28.s[0]
	fmla	v1.4s, v24.4s, v28.s[0]
	b	.LBB2_801
.LBB2_808:                              //   in Loop: Header=BB2_799 Depth=3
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
	ldr	w15, [sp, #896]                 // 4-byte Folded Reload
.LBB2_809:                              //   in Loop: Header=BB2_799 Depth=3
	cmp	w2, #1
	str	x14, [sp, #928]                 // 8-byte Folded Spill
	b.lt	.LBB2_818
// %bb.810:                             //   in Loop: Header=BB2_799 Depth=3
	ldr	x8, [sp, #832]                  // 8-byte Folded Reload
	ldr	x12, [x20, #32]
	ldr	x9, [sp, #752]                  // 8-byte Folded Reload
	ldr	x11, [sp, #792]                 // 8-byte Folded Reload
	add	x12, x12, x14, lsl #2
	ldr	x13, [sp, #800]                 // 8-byte Folded Reload
	ldr	x14, [sp, #816]                 // 8-byte Folded Reload
	b	.LBB2_812
.LBB2_811:                              //   in Loop: Header=BB2_812 Depth=4
	ldr	s28, [x8], #4
	fmla	v18.4s, v26.4s, v28.s[0]
	fmla	v19.4s, v25.4s, v28.s[0]
	fmla	v20.4s, v27.4s, v28.s[0]
	add	x14, x14, #4
	add	x13, x13, #4
	add	x11, x11, #4
	subs	x9, x9, #1
	fmla	v0.4s, v24.4s, v28.s[0]
	add	x12, x12, x21
	b.eq	.LBB2_818
.LBB2_812:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_799 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	q26, q25, [x12, #-32]
	cmp	w25, #2
	ldp	q27, q24, [x12]
	b.lt	.LBB2_815
// %bb.813:                             //   in Loop: Header=BB2_812 Depth=4
	ldr	s28, [x14]
	fmla	v2.4s, v26.4s, v28.s[0]
	fmla	v3.4s, v25.4s, v28.s[0]
	fmla	v4.4s, v27.4s, v28.s[0]
	fmla	v5.4s, v24.4s, v28.s[0]
	cmp	w25, #2
	b.gt	.LBB2_816
.LBB2_814:                              //   in Loop: Header=BB2_812 Depth=4
	cmp	w25, #4
	b.lt	.LBB2_811
	b	.LBB2_817
.LBB2_815:                              //   in Loop: Header=BB2_812 Depth=4
	cmp	w25, #2
	b.le	.LBB2_814
.LBB2_816:                              //   in Loop: Header=BB2_812 Depth=4
	ldr	s28, [x13]
	fmla	v6.4s, v26.4s, v28.s[0]
	fmla	v7.4s, v25.4s, v28.s[0]
	fmla	v16.4s, v27.4s, v28.s[0]
	fmla	v17.4s, v24.4s, v28.s[0]
	cmp	w25, #4
	b.lt	.LBB2_811
.LBB2_817:                              //   in Loop: Header=BB2_812 Depth=4
	ldr	s28, [x11]
	fmla	v21.4s, v26.4s, v28.s[0]
	fmla	v22.4s, v25.4s, v28.s[0]
	fmla	v23.4s, v27.4s, v28.s[0]
	fmla	v1.4s, v24.4s, v28.s[0]
	b	.LBB2_811
.LBB2_818:                              //   in Loop: Header=BB2_799 Depth=3
	cmp	w15, #1
	b.lt	.LBB2_798
// %bb.819:                             //   in Loop: Header=BB2_799 Depth=3
	mov	x22, xzr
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
	b	.LBB2_823
.LBB2_820:                              //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s24, s25, v24.s[3]
.LBB2_821:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	str	s24, [x5, #28]
.LBB2_822:                              //   in Loop: Header=BB2_823 Depth=4
	add	x22, x22, #1, lsl #12           // =4096
	ldr	x5, [sp, #944]                  // 8-byte Folded Reload
	cmp	x5, x22
	b.eq	.LBB2_798
.LBB2_823:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_799 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	fmov	d24, xzr
	fmov	d25, x22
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
	b.ge	.LBB2_828
// %bb.824:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[0]
	add	x5, x6, x22
	stur	s25, [x5, #-32]
	cmp	x17, x27
	b.lt	.LBB2_829
.LBB2_825:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x12, x27
	b.ge	.LBB2_835
.LBB2_826:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x12, x1
	b.hs	.LBB2_831
// %bb.827:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[2]
	b	.LBB2_832
.LBB2_828:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x17, x27
	b.ge	.LBB2_825
.LBB2_829:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x17, x1
	b.hs	.LBB2_833
// %bb.830:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[1]
	b	.LBB2_834
.LBB2_831:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_832:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	stur	s25, [x5, #-24]
	cmp	x11, x27
	b.ge	.LBB2_840
	b	.LBB2_836
.LBB2_833:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_834:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	stur	s25, [x5, #-28]
	cmp	x12, x27
	b.lt	.LBB2_826
.LBB2_835:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x11, x27
	b.ge	.LBB2_840
.LBB2_836:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x11, x1
	b.hs	.LBB2_838
// %bb.837:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s24, s25, v24.s[3]
	b	.LBB2_839
.LBB2_838:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s24, w5
.LBB2_839:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	stur	s24, [x5, #-20]
.LBB2_840:                              //   in Loop: Header=BB2_823 Depth=4
	fmov	d24, xzr
	fmov	d25, x23
	fmov	d26, x22
	cmeq	v25.2d, v26.2d, v25.2d
	dup	v25.2d, v25.d[0]
	bsl	v25.16b, v7.16b, v22.16b
	fmov	d27, x24
	cmeq	v27.2d, v26.2d, v27.2d
	dup	v27.2d, v27.d[0]
	bit	v25.16b, v3.16b, v27.16b
	cmeq	v24.2d, v26.2d, v24.2d
	dup	v24.2d, v24.d[0]
	bsl	v24.16b, v19.16b, v25.16b
	cmp	x26, x27
	b.ge	.LBB2_843
// %bb.841:                             //   in Loop: Header=BB2_823 Depth=4
	cmp	x26, x1
	b.hs	.LBB2_846
// %bb.842:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[0]
	b	.LBB2_847
.LBB2_843:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x16, x27
	b.ge	.LBB2_848
.LBB2_844:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x16, x1
	b.hs	.LBB2_851
// %bb.845:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[1]
	b	.LBB2_852
.LBB2_846:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_847:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	stur	s25, [x5, #-16]
	cmp	x16, x27
	b.lt	.LBB2_844
.LBB2_848:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x15, x27
	b.ge	.LBB2_853
.LBB2_849:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x15, x1
	b.hs	.LBB2_854
// %bb.850:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[2]
	b	.LBB2_855
.LBB2_851:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_852:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	stur	s25, [x5, #-12]
	cmp	x15, x27
	b.lt	.LBB2_849
.LBB2_853:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x14, x27
	b.lt	.LBB2_856
	b	.LBB2_860
.LBB2_854:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_855:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	stur	s25, [x5, #-8]
	cmp	x14, x27
	b.ge	.LBB2_860
.LBB2_856:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x14, x1
	b.hs	.LBB2_858
// %bb.857:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s24, s25, v24.s[3]
	b	.LBB2_859
.LBB2_858:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s24, w5
.LBB2_859:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	stur	s24, [x5, #-4]
.LBB2_860:                              //   in Loop: Header=BB2_823 Depth=4
	fmov	d24, xzr
	fmov	d25, x23
	fmov	d26, x22
	cmeq	v25.2d, v26.2d, v25.2d
	dup	v25.2d, v25.d[0]
	bsl	v25.16b, v16.16b, v23.16b
	fmov	d27, x24
	cmeq	v27.2d, v26.2d, v27.2d
	dup	v27.2d, v27.d[0]
	bit	v25.16b, v4.16b, v27.16b
	cmeq	v24.2d, v26.2d, v24.2d
	dup	v24.2d, v24.d[0]
	bsl	v24.16b, v20.16b, v25.16b
	cmp	x28, x27
	b.ge	.LBB2_863
// %bb.861:                             //   in Loop: Header=BB2_823 Depth=4
	cmp	x28, x1
	b.hs	.LBB2_866
// %bb.862:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[0]
	b	.LBB2_867
.LBB2_863:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x13, x27
	b.ge	.LBB2_868
.LBB2_864:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x13, x1
	b.hs	.LBB2_871
// %bb.865:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[1]
	b	.LBB2_872
.LBB2_866:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_867:                              //   in Loop: Header=BB2_823 Depth=4
	str	s25, [x6, x22]
	cmp	x13, x27
	b.lt	.LBB2_864
.LBB2_868:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x2, x27
	b.ge	.LBB2_873
.LBB2_869:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x2, x1
	b.hs	.LBB2_874
// %bb.870:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[2]
	b	.LBB2_875
.LBB2_871:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_872:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	str	s25, [x5, #4]
	cmp	x2, x27
	b.lt	.LBB2_869
.LBB2_873:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x3, x27
	b.lt	.LBB2_876
	b	.LBB2_880
.LBB2_874:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_875:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	str	s25, [x5, #8]
	cmp	x3, x27
	b.ge	.LBB2_880
.LBB2_876:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x3, x1
	b.hs	.LBB2_878
// %bb.877:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s24, s25, v24.s[3]
	b	.LBB2_879
.LBB2_878:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s24, w5
.LBB2_879:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	str	s24, [x5, #12]
.LBB2_880:                              //   in Loop: Header=BB2_823 Depth=4
	fmov	d24, xzr
	fmov	d25, x23
	fmov	d26, x22
	cmeq	v25.2d, v26.2d, v25.2d
	dup	v25.2d, v25.d[0]
	bsl	v25.16b, v17.16b, v1.16b
	fmov	d27, x24
	cmeq	v27.2d, v26.2d, v27.2d
	dup	v27.2d, v27.d[0]
	bit	v25.16b, v5.16b, v27.16b
	cmeq	v24.2d, v26.2d, v24.2d
	dup	v24.2d, v24.d[0]
	bsl	v24.16b, v0.16b, v25.16b
	cmp	x30, x27
	b.ge	.LBB2_883
// %bb.881:                             //   in Loop: Header=BB2_823 Depth=4
	cmp	x30, x1
	b.hs	.LBB2_886
// %bb.882:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[0]
	b	.LBB2_887
.LBB2_883:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x4, x27
	b.ge	.LBB2_888
.LBB2_884:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x4, x1
	b.hs	.LBB2_891
// %bb.885:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[1]
	b	.LBB2_892
.LBB2_886:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_887:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	str	s25, [x5, #16]
	cmp	x4, x27
	b.lt	.LBB2_884
.LBB2_888:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x9, x27
	b.ge	.LBB2_893
.LBB2_889:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x9, x1
	b.hs	.LBB2_894
// %bb.890:                             //   in Loop: Header=BB2_823 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[2]
	b	.LBB2_895
.LBB2_891:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_892:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	str	s25, [x5, #20]
	cmp	x9, x27
	b.lt	.LBB2_889
.LBB2_893:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x8, x27
	b.ge	.LBB2_822
	b	.LBB2_896
.LBB2_894:                              //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_895:                              //   in Loop: Header=BB2_823 Depth=4
	add	x5, x6, x22
	str	s25, [x5, #24]
	cmp	x8, x27
	b.ge	.LBB2_822
.LBB2_896:                              //   in Loop: Header=BB2_823 Depth=4
	cmp	x8, x1
	b.lo	.LBB2_820
// %bb.897:                             //   in Loop: Header=BB2_823 Depth=4
	mov	w5, #-8388608
	fmov	s24, w5
	b	.LBB2_821
.LBB2_898:                              //   in Loop: Header=BB2_750 Depth=2
	ldr	x8, [sp, #552]                  // 8-byte Folded Reload
	sxtw	x8, w8
	add	x8, x8, #15
	and	x9, x8, #0xfffffffffffffff0
	cmp	w9, w19
	ldr	x17, [sp, #632]                 // 8-byte Folded Reload
	ldr	x13, [sp, #696]                 // 8-byte Folded Reload
	mov	w0, #43579
	movk	w0, #16312, lsl #16
	ldr	w11, [sp, #896]                 // 4-byte Folded Reload
	ldr	x14, [sp, #704]                 // 8-byte Folded Reload
	ldr	x1, [sp, #648]                  // 8-byte Folded Reload
	b.ge	.LBB2_911
// %bb.899:                             //   in Loop: Header=BB2_750 Depth=2
	sub	x8, x27, x9
	add	x10, sp, #1480
	add	x9, x10, x9, lsl #2
	b	.LBB2_901
.LBB2_900:                              //   in Loop: Header=BB2_901 Depth=3
	subs	x8, x8, #1
	add	x9, x9, #4
	b.eq	.LBB2_911
.LBB2_901:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	w11, #1
	b.lt	.LBB2_900
// %bb.902:                             //   in Loop: Header=BB2_901 Depth=3
	ldr	w10, [sp, #712]                 // 4-byte Folded Reload
	tbz	w10, #0, .LBB2_904
// %bb.903:                             //   in Loop: Header=BB2_901 Depth=3
	mov	w10, #-8388608
	str	w10, [x9]
.LBB2_904:                              //   in Loop: Header=BB2_901 Depth=3
	ldr	w10, [sp, #728]                 // 4-byte Folded Reload
	tbz	w10, #0, .LBB2_906
// %bb.905:                             //   in Loop: Header=BB2_901 Depth=3
	mov	w10, #-8388608
	str	w10, [x9, #4096]
.LBB2_906:                              //   in Loop: Header=BB2_901 Depth=3
	ldr	x10, [sp, #720]                 // 8-byte Folded Reload
	cmp	x10, #2
	b.eq	.LBB2_900
// %bb.907:                             //   in Loop: Header=BB2_901 Depth=3
	ldr	w10, [sp, #616]                 // 4-byte Folded Reload
	tbz	w10, #0, .LBB2_909
// %bb.908:                             //   in Loop: Header=BB2_901 Depth=3
	mov	w10, #-8388608
	str	w10, [x9, #8192]
.LBB2_909:                              //   in Loop: Header=BB2_901 Depth=3
	ldr	w10, [sp, #624]                 // 4-byte Folded Reload
	tbz	w10, #0, .LBB2_900
// %bb.910:                             //   in Loop: Header=BB2_901 Depth=3
	mov	w10, #-8388608
	str	w10, [x9, #12288]
	b	.LBB2_900
.LBB2_911:                              //   in Loop: Header=BB2_750 Depth=2
	cmp	w11, #1
	b.lt	.LBB2_963
// %bb.912:                             //   in Loop: Header=BB2_750 Depth=2
	mov	x28, xzr
	ldr	x8, [sp, #544]                  // 8-byte Folded Reload
	lsl	x8, x8, #2
	str	x8, [sp, #912]                  // 8-byte Folded Spill
	ldr	x8, [sp, #528]                  // 8-byte Folded Reload
	ldr	x9, [sp, #848]                  // 8-byte Folded Reload
	madd	x8, x8, x1, x9
	lsl	x2, x1, #2
	lsl	x22, x8, #2
	add	x26, sp, #1480
	ldr	x4, [sp, #520]                  // 8-byte Folded Reload
	ldr	x6, [sp, #488]                  // 8-byte Folded Reload
	str	x2, [sp, #928]                  // 8-byte Folded Spill
	b	.LBB2_915
.LBB2_913:                              //   in Loop: Header=BB2_915 Depth=3
	ldr	w8, [sp, #876]                  // 4-byte Folded Reload
	cbz	w8, .LBB2_952
.LBB2_914:                              //   in Loop: Header=BB2_915 Depth=3
	add	x28, x28, #1
	add	x6, x6, #1, lsl #12             // =4096
	add	x26, x26, #1, lsl #12           // =4096
	add	x4, x4, #1, lsl #12             // =4096
	add	x22, x22, x2
	cmp	x28, x14
	b.eq	.LBB2_963
.LBB2_915:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_920 Depth 4
                                        //         Child Loop BB2_923 Depth 4
                                        //         Child Loop BB2_927 Depth 4
                                        //         Child Loop BB2_930 Depth 4
                                        //         Child Loop BB2_936 Depth 4
                                        //         Child Loop BB2_940 Depth 4
                                        //         Child Loop BB2_956 Depth 4
                                        //         Child Loop BB2_959 Depth 4
                                        //         Child Loop BB2_948 Depth 4
                                        //         Child Loop BB2_951 Depth 4
	cmp	w19, #1
	b.lt	.LBB2_918
// %bb.916:                             //   in Loop: Header=BB2_915 Depth=3
	ldr	x8, [sp, #736]                  // 8-byte Folded Reload
	cmp	x8, #3
	b.hs	.LBB2_919
// %bb.917:                             //   in Loop: Header=BB2_915 Depth=3
	mov	x8, xzr
	mov	w9, #-8388608
	fmov	s1, w9
	cbnz	x17, .LBB2_922
	b	.LBB2_924
.LBB2_918:                              //   in Loop: Header=BB2_915 Depth=3
	mov	w8, #-8388608
	fmov	s1, w8
	b	.LBB2_924
.LBB2_919:                              //   in Loop: Header=BB2_915 Depth=3
	mov	x8, xzr
	mov	w9, #-8388608
	fmov	s1, w9
	mov	x9, x6
.LBB2_920:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_915 Depth=3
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
	b.ne	.LBB2_920
// %bb.921:                             //   in Loop: Header=BB2_915 Depth=3
	neg	x8, x8
	cbz	x17, .LBB2_924
.LBB2_922:                              //   in Loop: Header=BB2_915 Depth=3
	add	x8, x26, x8, lsl #2
	mov	x9, x17
.LBB2_923:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_915 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	s0, [x8], #4
	fcmp	s1, s0
	fcsel	s1, s0, s1, mi
	subs	x9, x9, #1
	b.ne	.LBB2_923
.LBB2_924:                              //   in Loop: Header=BB2_915 Depth=3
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
	b.ge	.LBB2_926
// %bb.925:                             //   in Loop: Header=BB2_915 Depth=3
	mov	w8, wzr
	movi	d0, #0000000000000000
	b	.LBB2_928
.LBB2_926:                              //   in Loop: Header=BB2_915 Depth=3
	mov	x8, xzr
	dup	v19.4s, v1.s[0]
	movi	d0, #0000000000000000
	mov	x9, x26
.LBB2_927:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_915 Depth=3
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
	b.le	.LBB2_927
.LBB2_928:                              //   in Loop: Header=BB2_915 Depth=3
	cmp	w8, w19
	b.ge	.LBB2_931
// %bb.929:                             //   in Loop: Header=BB2_915 Depth=3
	mov	w8, w8
.LBB2_930:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_915 Depth=3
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
	b.ne	.LBB2_930
.LBB2_931:                              //   in Loop: Header=BB2_915 Depth=3
	cmp	w19, #1
	b.lt	.LBB2_913
// %bb.932:                             //   in Loop: Header=BB2_915 Depth=3
	cmp	w19, #8
	b.hs	.LBB2_934
// %bb.933:                             //   in Loop: Header=BB2_915 Depth=3
	mov	x8, xzr
	b	.LBB2_940
.LBB2_934:                              //   in Loop: Header=BB2_915 Depth=3
	dup	v1.4s, v0.s[0]
	ldr	x8, [sp, #672]                  // 8-byte Folded Reload
	cbz	x8, .LBB2_937
// %bb.935:                             //   in Loop: Header=BB2_915 Depth=3
	mov	x8, xzr
	ldr	x9, [sp, #568]                  // 8-byte Folded Reload
	mov	x10, x4
.LBB2_936:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_915 Depth=3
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
	b.ne	.LBB2_936
.LBB2_937:                              //   in Loop: Header=BB2_915 Depth=3
	ldr	x9, [sp, #640]                  // 8-byte Folded Reload
	tbz	w9, #0, .LBB2_939
// %bb.938:                             //   in Loop: Header=BB2_915 Depth=3
	add	x9, sp, #1480
	add	x9, x9, x28, lsl #12
	add	x8, x9, x8, lsl #2
	ldp	q2, q3, [x8]
	fdiv	v2.4s, v2.4s, v1.4s
	fdiv	v1.4s, v3.4s, v1.4s
	stp	q2, q1, [x8]
.LBB2_939:                              //   in Loop: Header=BB2_915 Depth=3
	ldr	x8, [sp, #680]                  // 8-byte Folded Reload
	cmp	x8, x19
	b.eq	.LBB2_941
.LBB2_940:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_915 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	lsl	x9, x8, #2
	ldr	s1, [x26, x9]
	fdiv	s1, s1, s0
	str	s1, [x26, x9]
	add	x8, x8, #1
	cmp	x19, x8
	b.ne	.LBB2_940
.LBB2_941:                              //   in Loop: Header=BB2_915 Depth=3
	ldr	w8, [sp, #876]                  // 4-byte Folded Reload
	cbnz	w8, .LBB2_914
// %bb.942:                             //   in Loop: Header=BB2_915 Depth=3
	ldr	x8, [x20]
	ldr	x9, [sp, #768]                  // 8-byte Folded Reload
	add	x9, x28, x9
	ldr	x10, [sp, #848]                 // 8-byte Folded Reload
	madd	x10, x9, x1, x10
	ldr	w9, [x20, #76]
	sxtw	x11, w9
	mul	x10, x10, x11
	cmp	w19, #8
	b.lo	.LBB2_945
// %bb.943:                             //   in Loop: Header=BB2_915 Depth=3
	add	x12, sp, #1480
	add	x12, x12, x28, lsl #12
	add	x13, x12, x19, lsl #2
	add	x14, x8, x10, lsl #2
	cmp	x14, x13
	b.hs	.LBB2_953
// %bb.944:                             //   in Loop: Header=BB2_915 Depth=3
	ldr	x13, [sp, #912]                 // 8-byte Folded Reload
	madd	x13, x2, x28, x13
	add	x14, x8, x19, lsl #2
	madd	x13, x13, x11, x14
	cmp	x13, x12
	b.ls	.LBB2_953
.LBB2_945:                              //   in Loop: Header=BB2_915 Depth=3
	mov	x12, xzr
.LBB2_946:                              //   in Loop: Header=BB2_915 Depth=3
	mov	x13, x12
	cbz	x17, .LBB2_949
// %bb.947:                             //   in Loop: Header=BB2_915 Depth=3
	madd	x14, x22, x11, x8
	mov	x15, x17
	mov	x13, x12
.LBB2_948:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_915 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	lsl	x16, x13, #2
	ldr	s0, [x26, x16]
	str	s0, [x14, x16]
	add	x13, x13, #1
	subs	x15, x15, #1
	b.ne	.LBB2_948
.LBB2_949:                              //   in Loop: Header=BB2_915 Depth=3
	mvn	x12, x12
	add	x12, x12, x19
	cmp	x12, #3
	b.lo	.LBB2_961
// %bb.950:                             //   in Loop: Header=BB2_915 Depth=3
	sub	x12, x19, x13
	madd	x11, x22, x11, x8
	lsl	x13, x13, #2
.LBB2_951:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_915 Depth=3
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
	b.ne	.LBB2_951
	b	.LBB2_961
.LBB2_952:                              //   in Loop: Header=BB2_915 Depth=3
	mov	w11, wzr
	ldr	x8, [x20]
	ldr	x9, [sp, #768]                  // 8-byte Folded Reload
	add	x9, x28, x9
	ldr	x10, [sp, #848]                 // 8-byte Folded Reload
	madd	x9, x9, x1, x10
	ldrsw	x12, [x20, #76]
	mul	x10, x9, x12
	mov	w9, w12
	cmp	w11, w9
	b.ge	.LBB2_914
	b	.LBB2_962
.LBB2_953:                              //   in Loop: Header=BB2_915 Depth=3
	ldr	x12, [sp, #672]                 // 8-byte Folded Reload
	cmp	x12, #24
	madd	x12, x22, x11, x8
	b.hs	.LBB2_955
// %bb.954:                             //   in Loop: Header=BB2_915 Depth=3
	mov	x13, xzr
	b	.LBB2_957
.LBB2_955:                              //   in Loop: Header=BB2_915 Depth=3
	mov	x14, xzr
	mov	x13, xzr
	add	x15, x12, #64
	ldr	x16, [sp, #472]                 // 8-byte Folded Reload
.LBB2_956:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_915 Depth=3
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
	b.ne	.LBB2_956
.LBB2_957:                              //   in Loop: Header=BB2_915 Depth=3
	ldr	x14, [sp, #536]                 // 8-byte Folded Reload
	cbz	x14, .LBB2_960
// %bb.958:                             //   in Loop: Header=BB2_915 Depth=3
	lsl	x13, x13, #2
	ldr	x14, [sp, #536]                 // 8-byte Folded Reload
.LBB2_959:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_915 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	add	x15, x26, x13
	ldp	q0, q1, [x15]
	add	x15, x12, x13
	stp	q0, q1, [x15]
	subs	x14, x14, #1
	add	x13, x13, #32
	b.ne	.LBB2_959
.LBB2_960:                              //   in Loop: Header=BB2_915 Depth=3
	ldr	x12, [sp, #680]                 // 8-byte Folded Reload
	cmp	x12, x19
	ldr	x17, [sp, #632]                 // 8-byte Folded Reload
	mov	w0, #43579
	movk	w0, #16312, lsl #16
	b.ne	.LBB2_946
.LBB2_961:                              //   in Loop: Header=BB2_915 Depth=3
	mov	w11, w19
	ldr	x13, [sp, #696]                 // 8-byte Folded Reload
	ldr	x14, [sp, #704]                 // 8-byte Folded Reload
	cmp	w11, w9
	b.ge	.LBB2_914
.LBB2_962:                              //   in Loop: Header=BB2_915 Depth=3
	add	x10, x10, w11, uxtw
	add	x0, x8, x10, lsl #2
	mvn	w8, w11
	add	w8, w9, w8
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	mov	x20, x4
	mov	x24, x6
	bl	memset
	mov	x6, x24
	mov	w24, #4096
	mov	x4, x20
	ldr	x20, [sp, #560]                 // 8-byte Folded Reload
	ldr	x2, [sp, #928]                  // 8-byte Folded Reload
	ldr	x1, [sp, #648]                  // 8-byte Folded Reload
	ldr	x14, [sp, #704]                 // 8-byte Folded Reload
	mov	w0, #43579
	movk	w0, #16312, lsl #16
	movi	v11.4s, #67, lsl #24
	movi	v10.4s, #191, lsl #24
	movi	v9.4s, #63, lsl #24
	mvni	v8.4s, #127, msl #16
	ldp	q31, q29, [sp, #576]            // 32-byte Folded Reload
	ldr	x13, [sp, #696]                 // 8-byte Folded Reload
	ldr	x17, [sp, #632]                 // 8-byte Folded Reload
	ldr	q30, [sp, #656]                 // 16-byte Folded Reload
	b	.LBB2_914
.LBB2_963:                              //   in Loop: Header=BB2_750 Depth=2
	ldr	w8, [sp, #496]                  // 4-byte Folded Reload
	tbnz	w8, #0, .LBB2_748
// %bb.964:                             //   in Loop: Header=BB2_750 Depth=2
	ldr	x0, [sp, #848]                  // 8-byte Folded Reload
	ldr	w8, [sp, #440]                  // 4-byte Folded Reload
	tbnz	w8, #0, .LBB2_749
// %bb.965:                             //   in Loop: Header=BB2_750 Depth=2
	mov	x8, xzr
	ldr	w14, [x20, #72]
	add	w9, w0, #1
	add	x10, sp, #1480
	ldr	x11, [sp, #488]                 // 8-byte Folded Reload
	ldr	x15, [sp, #512]                 // 8-byte Folded Reload
                                        // kill: def $w15 killed $w15 killed $x15 def $x15
	ldr	w13, [sp, #504]                 // 4-byte Folded Reload
	mov	w12, w19
	cbnz	w13, .LBB2_967
	b	.LBB2_973
.LBB2_966:                              //   in Loop: Header=BB2_750 Depth=2
	add	x8, x8, #1
	ldr	w15, [x20, #44]
	add	x10, x10, #1, lsl #12           // =4096
	add	x11, x11, #1, lsl #12           // =4096
	ldr	w13, [x20, #100]
	mov	w12, w19
	cbz	w13, .LBB2_973
.LBB2_967:                              //   in Loop: Header=BB2_750 Depth=2
	ldr	w16, [x20, #52]
	add	w13, w9, w16
	cmp	w13, w19
	mov	w12, w19
	b.ge	.LBB2_973
// %bb.968:                             //   in Loop: Header=BB2_750 Depth=2
	ldr	w12, [sp, #608]                 // 4-byte Folded Reload
	add	w12, w16, w12
	sxtw	x12, w12
.LBB2_969:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldr	s0, [x10, x12, lsl #2]
	fcmp	s0, #0.0
	b.ne	.LBB2_972
// %bb.970:                             //   in Loop: Header=BB2_969 Depth=3
	add	x12, x12, #1
	cmp	x12, x27
	b.lt	.LBB2_969
// %bb.971:                             //   in Loop: Header=BB2_750 Depth=2
	mov	w12, w13
	b	.LBB2_973
.LBB2_972:                              //   in Loop: Header=BB2_750 Depth=2
	mov	w12, w19
	cmp	w14, #1
	b.ge	.LBB2_974
	b	.LBB2_986
.LBB2_973:                              //   in Loop: Header=BB2_750 Depth=2
	cmp	w14, #1
	b.lt	.LBB2_986
.LBB2_974:                              //   in Loop: Header=BB2_750 Depth=2
	mov	x13, xzr
	ldr	x16, [x20]
	ldr	x17, [sp, #768]                 // 8-byte Folded Reload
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
	b	.LBB2_977
.LBB2_975:                              //   in Loop: Header=BB2_977 Depth=3
	movi	v0.2d, #0000000000000000
.LBB2_976:                              //   in Loop: Header=BB2_977 Depth=3
	lsl	x0, x13, #2
	add	x13, x13, #4
	str	q0, [x14, x0]
	ldrsw	x0, [x20, #72]
	cmp	x13, x0
	b.ge	.LBB2_985
.LBB2_977:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_981 Depth 4
                                        //         Child Loop BB2_984 Depth 4
	cmp	w12, #1
	b.lt	.LBB2_975
// %bb.978:                             //   in Loop: Header=BB2_977 Depth=3
	ldr	x1, [x20, #24]
	ldrsw	x2, [x20, #60]
	cmp	x15, #3
	lsl	x0, x2, #2
	b.hs	.LBB2_980
// %bb.979:                             //   in Loop: Header=BB2_977 Depth=3
	mov	x4, xzr
	movi	v0.2d, #0000000000000000
	cbnz	x16, .LBB2_983
	b	.LBB2_976
.LBB2_980:                              //   in Loop: Header=BB2_977 Depth=3
	mov	x3, xzr
	lsl	x4, x2, #3
	add	x5, x1, x13, lsl #2
	lsl	x6, x2, #4
	add	x7, x2, x2, lsl #1
	lsl	x7, x7, #2
	movi	v0.2d, #0000000000000000
	mov	x22, x11
.LBB2_981:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_977 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	q1, [x5]
	ldp	s2, s3, [x22, #-8]
	fmla	v0.4s, v1.4s, v2.s[0]
	ldr	q1, [x5, x0]
	fmla	v0.4s, v1.4s, v3.s[0]
	ldr	q1, [x5, x4]
	add	x26, x22, #16
	ld1r	{ v2.4s }, [x22], #4
	fmla	v0.4s, v1.4s, v2.4s
	ldr	q1, [x5, x7]
	ldr	s2, [x22]
	fmla	v0.4s, v1.4s, v2.s[0]
	add	x5, x5, x6
	sub	x3, x3, #4
	cmp	x17, x3
	mov	x22, x26
	b.ne	.LBB2_981
// %bb.982:                             //   in Loop: Header=BB2_977 Depth=3
	neg	x4, x3
	cbz	x16, .LBB2_976
.LBB2_983:                              //   in Loop: Header=BB2_977 Depth=3
	lsl	x3, x4, #2
	madd	x2, x4, x2, x13
	add	x1, x1, x2, lsl #2
	mov	x2, x16
.LBB2_984:                              //   Parent Loop BB2_746 Depth=1
                                        //     Parent Loop BB2_750 Depth=2
                                        //       Parent Loop BB2_977 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	q1, [x1]
	ldr	s2, [x10, x3]
	fmla	v0.4s, v1.4s, v2.s[0]
	add	x3, x3, #4
	add	x1, x1, x0
	subs	x2, x2, #1
	b.ne	.LBB2_984
	b	.LBB2_976
.LBB2_985:                              //   in Loop: Header=BB2_750 Depth=2
	mov	w14, w0
	ldr	x0, [sp, #848]                  // 8-byte Folded Reload
.LBB2_986:                              //   in Loop: Header=BB2_750 Depth=2
	ldr	x12, [sp, #688]                 // 8-byte Folded Reload
	cmp	x8, x12
	b.ne	.LBB2_966
	b	.LBB2_749
.LBB2_987:                              //   in Loop: Header=BB2_746 Depth=1
	ldr	x14, [sp, #400]                 // 8-byte Folded Reload
.LBB2_988:                              //   in Loop: Header=BB2_746 Depth=1
	ldr	x8, [sp, #392]                  // 8-byte Folded Reload
	add	x14, x14, x8
	ldr	x8, [sp, #384]                  // 8-byte Folded Reload
	cmp	x14, x8
	b.ge	.LBB2_990
// %bb.989:                             //   in Loop: Header=BB2_746 Depth=1
	ldr	w8, [x20, #40]
	ldr	w9, [sp, #408]                  // 4-byte Folded Reload
	ldr	w10, [sp, #376]                 // 4-byte Folded Reload
	sub	w9, w9, w10
	str	w9, [sp, #408]                  // 4-byte Folded Spill
	ldr	x9, [sp, #528]                  // 8-byte Folded Reload
	add	w9, w9, w10
	b	.LBB2_746
.LBB2_990:
	add	sp, sp, #8, lsl #12             // =32768
	add	sp, sp, #1488
	ldp	x20, x19, [sp, #144]            // 16-byte Folded Reload
	ldp	x22, x21, [sp, #128]            // 16-byte Folded Reload
	ldp	x24, x23, [sp, #112]            // 16-byte Folded Reload
	ldp	x26, x25, [sp, #96]             // 16-byte Folded Reload
	ldp	x28, x27, [sp, #80]             // 16-byte Folded Reload
	ldp	x29, x30, [sp, #64]             // 16-byte Folded Reload
	ldp	d9, d8, [sp, #48]               // 16-byte Folded Reload
	ldp	d11, d10, [sp, #32]             // 16-byte Folded Reload
	ldp	d13, d12, [sp, #16]             // 16-byte Folded Reload
	ldp	d15, d14, [sp], #160            // 16-byte Folded Reload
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
	.asciz	"attn_out_u8v1.bin"
	.size	.L.str.3, 18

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
	.type	mla_u8_calls,@object            // @mla_u8_calls
	.local	mla_u8_calls
	.comm	mla_u8_calls,4,4
	.type	.L.str.6,@object                // @.str.6
.L.str.6:
	.asciz	"[8-unit path active var1]\n"
	.size	.L.str.6, 27

	.section	".note.GNU-stack","",@progbits
	.addrsig
	.addrsig_sym worker
	.addrsig_sym mtx
	.addrsig_sym cv
