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
	sub	sp, sp, #1632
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
	str	w3, [sp, #940]                  // 4-byte Folded Spill
	str	x2, [sp, #272]                  // 8-byte Folded Spill
	mov	w24, w1
	mov	x20, x0
	ldr	w9, [x0, #40]
	and	w10, w9, #0x1
	ldp	w8, w11, [x0, #48]
	and	w12, w8, #0x3
	orr	w10, w10, w12
	fmov	v29.4s, #1.00000000
	str	q29, [sp, #736]                 // 16-byte Folded Spill
	cbnz	w10, .LBB2_467
// %bb.1:
	cmp	w9, #0
	cinc	w9, w9, lt
	asr	w9, w9, #1
	add	w10, w8, #3
	cmp	w8, #0
	csel	w10, w10, w8, lt
	asr	w10, w10, #2
	str	w10, [sp, #268]                 // 4-byte Folded Spill
	mul	w9, w10, w9
	str	w9, [sp, #228]                  // 4-byte Folded Spill
	cmp	w9, w24
	b.le	.LBB2_713
// %bb.2:
	add	w26, w11, w8
	add	x11, sp, #1624
	ldrsw	x8, [x20, #56]
	add	x12, x11, #1, lsl #12           // =4096
	add	x13, x11, #2, lsl #12           // =8192
	add	x14, x11, #3, lsl #12           // =12288
	mov	w9, w26
	lsl	x10, x26, #2
	sxtw	x21, w9
	stp	x14, x13, [sp, #488]            // 16-byte Folded Spill
	add	x9, x14, x10
	str	x9, [sp, #456]                  // 8-byte Folded Spill
	add	x9, x13, x10
	str	x9, [sp, #448]                  // 8-byte Folded Spill
	add	x8, x8, #15
	and	x8, x8, #0xfffffffffffffff0
	add	x9, x12, x10
	str	x9, [sp, #432]                  // 8-byte Folded Spill
	orr	x9, x8, #0x4
	add	x8, x11, x10
	str	x8, [sp, #416]                  // 8-byte Folded Spill
	and	x8, x26, #0xfffffff8
	str	x8, [sp, #520]                  // 8-byte Folded Spill
	sub	x8, x8, #8
	stp	x12, x8, [sp, #504]             // 16-byte Folded Spill
	lsr	x8, x8, #3
	add	x10, x8, #1
	mov	w8, #4112
	add	x8, x11, x8
	str	x8, [sp, #320]                  // 8-byte Folded Spill
	mov	w8, #8208
	add	x8, x11, x8
	str	x8, [sp, #312]                  // 8-byte Folded Spill
	mov	w8, #12304
	add	x8, x11, x8
	str	x8, [sp, #304]                  // 8-byte Folded Spill
	mov	w8, #4128
	add	x8, x11, x8
	str	x8, [sp, #128]                  // 8-byte Folded Spill
	mov	w8, #8224
	add	x8, x11, x8
	str	x8, [sp, #120]                  // 8-byte Folded Spill
	mov	w8, #12320
	add	x8, x11, x8
	str	x8, [sp, #112]                  // 8-byte Folded Spill
	mov	w8, #4144
	add	x8, x11, x8
	str	x8, [sp, #104]                  // 8-byte Folded Spill
	mov	w8, #8240
	add	x8, x11, x8
	str	x8, [sp, #96]                   // 8-byte Folded Spill
	mov	w8, #12336
	add	x8, x11, x8
	str	x8, [sp, #88]                   // 8-byte Folded Spill
	mov	w8, #4208
	add	x8, x11, x8
	str	x8, [sp, #256]                  // 8-byte Folded Spill
	mov	w8, #8304
	add	x8, x11, x8
	str	x8, [sp, #248]                  // 8-byte Folded Spill
	mov	w8, #12400
	add	x8, x11, x8
	str	x8, [sp, #240]                  // 8-byte Folded Spill
	mov	w8, #16496
	add	x8, x11, x8
	str	x8, [sp, #48]                   // 8-byte Folded Spill
	mov	w8, #16400
	add	x8, x11, x8
	str	x8, [sp, #80]                   // 8-byte Folded Spill
	mov	w8, #20592
	add	x8, x11, x8
	str	x8, [sp, #40]                   // 8-byte Folded Spill
	mov	w8, #20496
	add	x8, x11, x8
	str	x8, [sp, #72]                   // 8-byte Folded Spill
	mov	w8, #24688
	add	x8, x11, x8
	str	x8, [sp, #32]                   // 8-byte Folded Spill
	mov	w8, #24592
	add	x8, x11, x8
	str	x8, [sp, #64]                   // 8-byte Folded Spill
	mov	w8, #28784
	add	x8, x11, x8
	str	x8, [sp, #24]                   // 8-byte Folded Spill
	mov	w8, #28688
	add	x8, x11, x8
	str	x8, [sp, #56]                   // 8-byte Folded Spill
	and	x8, x26, #0xfffffffc
	neg	x25, x8
	mov	w8, #4108
	add	x8, x11, x8
	str	x8, [sp, #384]                  // 8-byte Folded Spill
	mov	w8, #8204
	add	x8, x11, x8
	str	x8, [sp, #376]                  // 8-byte Folded Spill
	mov	w8, #12300
	add	x8, x11, x8
	str	x8, [sp, #368]                  // 8-byte Folded Spill
	mvni	v27.4s, #127, msl #16
	movi	v28.4s, #63, lsl #24
	movi	v30.4s, #191, lsl #24
	movi	v31.4s, #67, lsl #24
	add	x22, x20, #80
	add	x8, x11, #4, lsl #12            // =16384
	str	x8, [sp, #168]                  // 8-byte Folded Spill
	add	x8, x11, #5, lsl #12            // =20480
	str	x8, [sp, #160]                  // 8-byte Folded Spill
	add	x8, x11, #6, lsl #12            // =24576
	str	x8, [sp, #152]                  // 8-byte Folded Spill
	add	x8, x11, #7, lsl #12            // =28672
	stp	x9, x8, [sp, #136]              // 16-byte Folded Spill
	sub	x8, x26, #1
	stp	x8, x10, [sp, #208]             // 16-byte Folded Spill
	and	x8, x26, #0x3
	str	x8, [sp, #760]                  // 8-byte Folded Spill
	and	x8, x10, #0x3ffffffffffffffe
	str	x8, [sp, #200]                  // 8-byte Folded Spill
	and	x8, x10, #0x3
	str	x8, [sp, #528]                  // 8-byte Folded Spill
	and	x8, x10, #0x3ffffffffffffffc
	str	x8, [sp, #408]                  // 8-byte Folded Spill
	lsl	w19, w24, #2
	ldr	x8, [sp, #272]                  // 8-byte Folded Reload
	lsl	w8, w8, #2
	str	w8, [sp, #196]                  // 4-byte Folded Spill
	ldr	w8, [sp, #268]                  // 4-byte Folded Reload
	lsl	w8, w8, #2
	str	w8, [sp, #348]                  // 4-byte Folded Spill
	lsl	x10, x9, #2
	add	x8, x11, #64
	str	x8, [sp, #232]                  // 8-byte Folded Spill
	add	x8, x11, #16
	str	x8, [sp, #280]                  // 8-byte Folded Spill
	add	x8, x11, #8
	str	x8, [sp, #480]                  // 8-byte Folded Spill
	add	x8, x11, #32
	stp	x8, x10, [sp, #176]             // 16-byte Folded Spill
	mov	w23, #43579
	movk	w23, #16312, lsl #16
	mov	w27, #1484783616
	mov	w28, #1
	movk	w28, #22656, lsl #16
	b	.LBB2_6
.LBB2_3:                                //   in Loop: Header=BB2_6 Depth=1
	ldr	x19, [x20]
	ldr	w8, [sp, #940]                  // 4-byte Folded Reload
	cbz	w8, .LBB2_9
// %bb.4:                               //   in Loop: Header=BB2_6 Depth=1
	ldrsw	x8, [x20, #72]
	ldr	x10, [sp, #592]                 // 8-byte Folded Reload
	mul	x9, x10, x8
	add	x5, x19, x9, lsl #2
	ldr	x9, [sp, #288]                  // 8-byte Folded Reload
	mul	x9, x9, x8
	add	x6, x19, x9, lsl #2
	orr	x10, x10, #0x1
	mul	x10, x10, x8
	add	x7, x19, x10, lsl #2
	add	x8, x8, x9
	add	x8, x19, x8, lsl #2
	add	x1, sp, #1624
	ldr	x19, [sp, #296]                 // 8-byte Folded Reload
	str	w19, [sp, #8]
	str	x8, [sp]
	mov	x0, x20
	ldp	x4, x2, [sp, #160]              // 16-byte Folded Reload
	ldr	x3, [sp, #504]                  // 8-byte Folded Reload
	bl	mla_pv_row2x2
	ldrsw	x8, [x20, #44]
	ldr	x9, [sp, #608]                  // 8-byte Folded Reload
	mul	x9, x8, x9
	ldr	x10, [sp, #352]                 // 8-byte Folded Reload
	mul	x8, x8, x10
	ldrsw	x10, [x20, #72]
	ldr	x11, [sp, #600]                 // 8-byte Folded Reload
	add	x9, x9, x11
	add	x8, x8, x11
	ldr	x11, [x20]
	add	x12, x9, #2
	add	x13, x8, #2
	add	x9, x9, #3
	mul	x12, x12, x10
	mul	x13, x13, x10
	add	x5, x11, x12, lsl #2
	add	x6, x11, x13, lsl #2
	mul	x9, x9, x10
	add	x7, x11, x9, lsl #2
	add	x8, x8, #3
	mul	x8, x8, x10
	add	x8, x11, x8, lsl #2
	orr	w9, w19, #0x2
	str	w9, [sp, #8]
	str	x8, [sp]
	mov	x0, x20
	ldp	x3, x1, [sp, #488]              // 16-byte Folded Reload
	ldp	x4, x2, [sp, #144]              // 16-byte Folded Reload
	bl	mla_pv_row2x2
	movi	v31.4s, #67, lsl #24
	movi	v30.4s, #191, lsl #24
	movi	v28.4s, #63, lsl #24
	mvni	v27.4s, #127, msl #16
	ldr	q29, [sp, #736]                 // 16-byte Folded Reload
.LBB2_5:                                //   in Loop: Header=BB2_6 Depth=1
	ldr	x8, [sp, #272]                  // 8-byte Folded Reload
	ldr	x24, [sp, #336]                 // 8-byte Folded Reload
	add	w24, w24, w8
	ldr	w19, [sp, #364]                 // 4-byte Folded Reload
	ldr	w8, [sp, #196]                  // 4-byte Folded Reload
	add	w19, w19, w8
	ldr	w8, [sp, #228]                  // 4-byte Folded Reload
	cmp	w24, w8
	mov	w27, #1484783616
	mov	w28, #1
	movk	w28, #22656, lsl #16
	b.ge	.LBB2_713
.LBB2_6:                                // =>This Loop Header: Depth=1
                                        //     Child Loop BB2_106 Depth 2
                                        //     Child Loop BB2_112 Depth 2
                                        //     Child Loop BB2_118 Depth 2
                                        //     Child Loop BB2_124 Depth 2
                                        //     Child Loop BB2_132 Depth 2
                                        //     Child Loop BB2_139 Depth 2
                                        //     Child Loop BB2_145 Depth 2
                                        //     Child Loop BB2_160 Depth 2
                                        //     Child Loop BB2_155 Depth 2
                                        //     Child Loop BB2_167 Depth 2
                                        //     Child Loop BB2_173 Depth 2
                                        //     Child Loop BB2_179 Depth 2
                                        //     Child Loop BB2_186 Depth 2
                                        //     Child Loop BB2_193 Depth 2
                                        //     Child Loop BB2_199 Depth 2
                                        //     Child Loop BB2_463 Depth 2
                                        //     Child Loop BB2_208 Depth 2
                                        //       Child Loop BB2_210 Depth 3
                                        //       Child Loop BB2_214 Depth 3
                                        //       Child Loop BB2_220 Depth 3
                                        //       Child Loop BB2_248 Depth 3
                                        //       Child Loop BB2_276 Depth 3
                                        //       Child Loop BB2_304 Depth 3
                                        //     Child Loop BB2_333 Depth 2
                                        //     Child Loop BB2_336 Depth 2
                                        //     Child Loop BB2_340 Depth 2
                                        //     Child Loop BB2_346 Depth 2
                                        //     Child Loop BB2_349 Depth 2
                                        //     Child Loop BB2_353 Depth 2
                                        //     Child Loop BB2_359 Depth 2
                                        //     Child Loop BB2_362 Depth 2
                                        //     Child Loop BB2_366 Depth 2
                                        //     Child Loop BB2_372 Depth 2
                                        //     Child Loop BB2_375 Depth 2
                                        //     Child Loop BB2_379 Depth 2
                                        //     Child Loop BB2_385 Depth 2
                                        //     Child Loop BB2_388 Depth 2
                                        //     Child Loop BB2_392 Depth 2
                                        //     Child Loop BB2_398 Depth 2
                                        //     Child Loop BB2_401 Depth 2
                                        //     Child Loop BB2_405 Depth 2
                                        //     Child Loop BB2_411 Depth 2
                                        //     Child Loop BB2_414 Depth 2
                                        //     Child Loop BB2_418 Depth 2
                                        //     Child Loop BB2_424 Depth 2
                                        //     Child Loop BB2_427 Depth 2
                                        //     Child Loop BB2_431 Depth 2
                                        //     Child Loop BB2_434 Depth 2
                                        //       Child Loop BB2_436 Depth 3
                                        //         Child Loop BB2_441 Depth 4
                                        //         Child Loop BB2_444 Depth 4
                                        //         Child Loop BB2_448 Depth 4
                                        //         Child Loop BB2_451 Depth 4
                                        //         Child Loop BB2_457 Depth 4
                                        //         Child Loop BB2_461 Depth 4
                                        //     Child Loop BB2_11 Depth 2
                                        //       Child Loop BB2_78 Depth 3
                                        //       Child Loop BB2_81 Depth 3
                                        //       Child Loop BB2_19 Depth 3
                                        //       Child Loop BB2_22 Depth 3
                                        //       Child Loop BB2_84 Depth 3
                                        //       Child Loop BB2_87 Depth 3
                                        //       Child Loop BB2_35 Depth 3
                                        //       Child Loop BB2_38 Depth 3
                                        //       Child Loop BB2_90 Depth 3
                                        //       Child Loop BB2_93 Depth 3
                                        //       Child Loop BB2_50 Depth 3
                                        //       Child Loop BB2_53 Depth 3
                                        //       Child Loop BB2_96 Depth 3
                                        //       Child Loop BB2_99 Depth 3
                                        //       Child Loop BB2_65 Depth 3
                                        //       Child Loop BB2_68 Depth 3
	adrp	x10, mla_u8_calls
	ldr	w8, [x10, :lo12:mla_u8_calls]
	add	w9, w8, #1
	str	w9, [x10, :lo12:mla_u8_calls]
	cbz	w8, .LBB2_158
.LBB2_7:                                //   in Loop: Header=BB2_6 Depth=1
	ldr	w9, [sp, #268]                  // 4-byte Folded Reload
	sdiv	w7, w24, w9
	ldrsw	x11, [x20, #44]
	lsl	w8, w7, #1
	sxtw	x10, w8
	msub	w9, w7, w9, w24
	str	x10, [sp, #608]                 // 8-byte Folded Spill
	mul	x10, x11, x10
	orr	w8, w8, #0x1
	sxtw	x8, w8
	lsl	w6, w9, #2
	str	x11, [sp, #768]                 // 8-byte Folded Spill
	str	x8, [sp, #352]                  // 8-byte Folded Spill
	mul	x12, x11, x8
	sxtw	x15, w6
	add	x17, x10, x15
	ldpsw	x1, x9, [x20, #64]
	mul	x8, x17, x1
	ldr	x11, [x20, #8]
	lsl	x13, x1, #2
	add	x2, x11, x8, lsl #2
	add	x0, x2, x13
	add	x16, x0, x13
	add	x14, x16, x13
	str	x15, [sp, #600]                 // 8-byte Folded Spill
	add	x3, x12, x15
	str	x1, [sp, #776]                  // 8-byte Folded Spill
	mul	x8, x3, x1
	add	x1, x11, x8, lsl #2
	str	x17, [sp, #592]                 // 8-byte Folded Spill
	str	x3, [sp, #288]                  // 8-byte Folded Spill
	str	x14, [sp, #1088]                // 8-byte Folded Spill
	cbz	w9, .LBB2_101
// %bb.8:                               //   in Loop: Header=BB2_6 Depth=1
	mul	x8, x17, x9
	ldr	x15, [x20, #16]
	lsl	x17, x9, #2
	add	x8, x15, x8, lsl #2
	str	x8, [sp, #656]                  // 8-byte Folded Spill
	add	x8, x8, x17
	str	x8, [sp, #632]                  // 8-byte Folded Spill
	add	x8, x8, x17
	str	x8, [sp, #640]                  // 8-byte Folded Spill
	add	x8, x8, x17
	str	x8, [sp, #624]                  // 8-byte Folded Spill
	mul	x8, x3, x9
	add	x15, x15, x8, lsl #2
	mov	x8, x9
	b	.LBB2_102
.LBB2_9:                                //   in Loop: Header=BB2_6 Depth=1
	mov	x28, xzr
	ldrsw	x24, [x20, #76]
	add	x8, x19, #64
	str	x8, [sp, #904]                  // 8-byte Folded Spill
	add	x8, x19, #16
	str	x8, [sp, #912]                  // 8-byte Folded Spill
	add	x8, x19, #8
	str	x8, [sp, #1008]                 // 8-byte Folded Spill
	ldr	w8, [sp, #348]                  // 4-byte Folded Reload
	ldr	w9, [sp, #332]                  // 4-byte Folded Reload
	mul	w8, w8, w9
	ldr	w9, [sp, #364]                  // 4-byte Folded Reload
	sub	w8, w9, w8
	sub	w9, w24, #1
	str	w9, [sp, #1056]                 // 4-byte Folded Spill
	add	x9, x19, x26, lsl #2
	str	x9, [sp, #1024]                 // 8-byte Folded Spill
	lsl	x9, x24, #1
	sxtw	x8, w8
	str	x9, [sp, #928]                  // 8-byte Folded Spill
	add	x9, x9, x24
	str	x9, [sp, #920]                  // 8-byte Folded Spill
	add	x9, x8, #1
	str	x9, [sp, #976]                  // 8-byte Folded Spill
	add	x9, x8, #2
	str	x9, [sp, #960]                  // 8-byte Folded Spill
	str	x8, [sp, #992]                  // 8-byte Folded Spill
	add	x8, x8, #3
	str	x8, [sp, #944]                  // 8-byte Folded Spill
	mov	w8, #1
	b	.LBB2_11
.LBB2_10:                               //   in Loop: Header=BB2_11 Depth=2
	mov	w8, wzr
	mov	w28, #1
	ldr	w9, [sp, #1040]                 // 4-byte Folded Reload
	tbz	w9, #0, .LBB2_5
.LBB2_11:                               //   Parent Loop BB2_6 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB2_78 Depth 3
                                        //       Child Loop BB2_81 Depth 3
                                        //       Child Loop BB2_19 Depth 3
                                        //       Child Loop BB2_22 Depth 3
                                        //       Child Loop BB2_84 Depth 3
                                        //       Child Loop BB2_87 Depth 3
                                        //       Child Loop BB2_35 Depth 3
                                        //       Child Loop BB2_38 Depth 3
                                        //       Child Loop BB2_90 Depth 3
                                        //       Child Loop BB2_93 Depth 3
                                        //       Child Loop BB2_50 Depth 3
                                        //       Child Loop BB2_53 Depth 3
                                        //       Child Loop BB2_96 Depth 3
                                        //       Child Loop BB2_99 Depth 3
                                        //       Child Loop BB2_65 Depth 3
                                        //       Child Loop BB2_68 Depth 3
	mov	w10, w8
	ldr	x8, [sp, #608]                  // 8-byte Folded Reload
	orr	x8, x28, x8
	ldr	x9, [sp, #768]                  // 8-byte Folded Reload
	mul	x27, x8, x9
	ldr	x8, [sp, #600]                  // 8-byte Folded Reload
	add	x8, x27, x8
	str	x8, [sp, #1072]                 // 8-byte Folded Spill
	cmp	w26, #1
	str	w10, [sp, #1040]                // 4-byte Folded Spill
	b.lt	.LBB2_24
// %bb.12:                              //   in Loop: Header=BB2_11 Depth=2
	cmp	w26, #8
	b.lo	.LBB2_16
// %bb.13:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #1072]                 // 8-byte Folded Reload
	mul	x8, x8, x24
	add	x9, x19, x8, lsl #2
	ldr	x10, [sp, #1024]                // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	lsl	x10, x28, #14
	add	x11, sp, #1624
	add	x11, x11, x10
	ldr	x12, [sp, #416]                 // 8-byte Folded Reload
	add	x10, x12, x10
	cmp	x9, x10
	ccmp	x11, x8, #2, lo
	b.lo	.LBB2_16
// %bb.14:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #512]                  // 8-byte Folded Reload
	cmp	x8, #24
	b.hs	.LBB2_77
// %bb.15:                              //   in Loop: Header=BB2_11 Depth=2
	mov	x8, xzr
	b	.LBB2_79
.LBB2_16:                               //   in Loop: Header=BB2_11 Depth=2
	mov	x8, xzr
.LBB2_17:                               //   in Loop: Header=BB2_11 Depth=2
	mov	x9, x8
	cbz	x4, .LBB2_20
// %bb.18:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x9, [sp, #992]                  // 8-byte Folded Reload
	add	x9, x9, x27
	mul	x9, x24, x9
	add	x10, x19, x9, lsl #2
	add	x9, sp, #1624
	add	x11, x9, x28, lsl #14
	mov	x12, x4
	mov	x9, x8
.LBB2_19:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x13, x9, #2
	ldr	s0, [x11, x13]
	str	s0, [x10, x13]
	add	x9, x9, #1
	subs	x12, x12, #1
	b.ne	.LBB2_19
.LBB2_20:                               //   in Loop: Header=BB2_11 Depth=2
	mvn	x8, x8
	add	x8, x8, x26
	cmp	x8, #3
	mov	w10, w26
	b.lo	.LBB2_25
// %bb.21:                              //   in Loop: Header=BB2_11 Depth=2
	sub	x8, x26, x9
	ldr	x10, [sp, #992]                 // 8-byte Folded Reload
	add	x10, x10, x27
	madd	x10, x24, x10, x9
	ldr	x11, [sp, #1008]                // 8-byte Folded Reload
	add	x10, x11, x10, lsl #2
	add	x9, x9, x28, lsl #12
	ldr	x11, [sp, #480]                 // 8-byte Folded Reload
	add	x9, x11, x9, lsl #2
.LBB2_22:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldur	s0, [x9, #-8]
	stur	s0, [x10, #-8]
	ldur	s0, [x9, #-4]
	stur	s0, [x10, #-4]
	ldr	s0, [x9]
	str	s0, [x10]
	ldr	s0, [x9, #4]
	subs	x8, x8, #4
	str	s0, [x10, #4]
	add	x10, x10, #16
	add	x9, x9, #16
	b.ne	.LBB2_22
// %bb.23:                              //   in Loop: Header=BB2_11 Depth=2
	mov	w10, w26
	b	.LBB2_25
.LBB2_24:                               //   in Loop: Header=BB2_11 Depth=2
	mov	w10, wzr
.LBB2_25:                               //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #768]                  // 8-byte Folded Reload
	mul	x8, x28, x8
	ldr	x9, [sp, #592]                  // 8-byte Folded Reload
	add	x8, x8, x9
	mul	x8, x8, x24
	str	x8, [sp, #1088]                 // 8-byte Folded Spill
	cmp	w10, w24
	b.ge	.LBB2_27
// %bb.26:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #1088]                 // 8-byte Folded Reload
	add	x8, x19, x8, lsl #2
	add	x0, x8, w10, uxtw #2
	ldr	w8, [sp, #1056]                 // 4-byte Folded Reload
	sub	w8, w8, w10
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	bl	memset
	ldr	x4, [sp, #760]                  // 8-byte Folded Reload
	movi	v31.4s, #67, lsl #24
	movi	v30.4s, #191, lsl #24
	movi	v28.4s, #63, lsl #24
	mvni	v27.4s, #127, msl #16
	ldr	q29, [sp, #736]                 // 16-byte Folded Reload
.LBB2_27:                               //   in Loop: Header=BB2_11 Depth=2
	cmp	w26, #1
	b.lt	.LBB2_40
// %bb.28:                              //   in Loop: Header=BB2_11 Depth=2
	cmp	w26, #8
	b.lo	.LBB2_32
// %bb.29:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #1072]                 // 8-byte Folded Reload
	madd	x8, x24, x8, x24
	add	x9, x19, x8, lsl #2
	ldr	x10, [sp, #1024]                // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	lsl	x10, x28, #14
	add	x11, sp, #1624
	add	x11, x11, x10
	add	x11, x11, #1, lsl #12           // =4096
	ldr	x12, [sp, #432]                 // 8-byte Folded Reload
	add	x10, x12, x10
	cmp	x9, x10
	ccmp	x11, x8, #2, lo
	b.lo	.LBB2_32
// %bb.30:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #512]                  // 8-byte Folded Reload
	cmp	x8, #24
	b.hs	.LBB2_83
// %bb.31:                              //   in Loop: Header=BB2_11 Depth=2
	mov	x8, xzr
	b	.LBB2_85
.LBB2_32:                               //   in Loop: Header=BB2_11 Depth=2
	mov	x8, xzr
.LBB2_33:                               //   in Loop: Header=BB2_11 Depth=2
	mov	x9, x8
	cbz	x4, .LBB2_36
// %bb.34:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x9, [sp, #976]                  // 8-byte Folded Reload
	add	x9, x9, x27
	mul	x9, x24, x9
	add	x10, x19, x9, lsl #2
	ldr	x9, [sp, #504]                  // 8-byte Folded Reload
	add	x11, x9, x28, lsl #14
	mov	x12, x4
	mov	x9, x8
.LBB2_35:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x13, x9, #2
	ldr	s0, [x11, x13]
	str	s0, [x10, x13]
	add	x9, x9, #1
	subs	x12, x12, #1
	b.ne	.LBB2_35
.LBB2_36:                               //   in Loop: Header=BB2_11 Depth=2
	mvn	x8, x8
	add	x8, x8, x26
	cmp	x8, #3
	mov	w10, w26
	b.lo	.LBB2_41
// %bb.37:                              //   in Loop: Header=BB2_11 Depth=2
	sub	x8, x26, x9
	ldr	x10, [sp, #976]                 // 8-byte Folded Reload
	add	x10, x10, x27
	madd	x10, x24, x10, x9
	ldr	x11, [sp, #1008]                // 8-byte Folded Reload
	add	x10, x11, x10, lsl #2
	add	x9, x9, x28, lsl #12
	ldr	x11, [sp, #384]                 // 8-byte Folded Reload
	add	x9, x11, x9, lsl #2
.LBB2_38:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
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
	b.ne	.LBB2_38
// %bb.39:                              //   in Loop: Header=BB2_11 Depth=2
	mov	w10, w26
	b	.LBB2_41
.LBB2_40:                               //   in Loop: Header=BB2_11 Depth=2
	mov	w10, wzr
.LBB2_41:                               //   in Loop: Header=BB2_11 Depth=2
	cmp	w10, w24
	b.ge	.LBB2_43
// %bb.42:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #1088]                 // 8-byte Folded Reload
	add	x8, x8, x24
	add	x8, x19, x8, lsl #2
	add	x0, x8, w10, uxtw #2
	ldr	w8, [sp, #1056]                 // 4-byte Folded Reload
	sub	w8, w8, w10
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	bl	memset
	ldr	x4, [sp, #760]                  // 8-byte Folded Reload
	movi	v31.4s, #67, lsl #24
	movi	v30.4s, #191, lsl #24
	movi	v28.4s, #63, lsl #24
	mvni	v27.4s, #127, msl #16
	ldr	q29, [sp, #736]                 // 16-byte Folded Reload
.LBB2_43:                               //   in Loop: Header=BB2_11 Depth=2
	cmp	w26, #1
	b.lt	.LBB2_55
// %bb.44:                              //   in Loop: Header=BB2_11 Depth=2
	cmp	w26, #8
	b.lo	.LBB2_47
// %bb.45:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #1072]                 // 8-byte Folded Reload
	add	x8, x8, #2
	mul	x8, x8, x24
	add	x10, x19, x8, lsl #2
	lsl	x9, x28, #14
	ldr	x11, [sp, #448]                 // 8-byte Folded Reload
	add	x11, x11, x9
	cmp	x10, x11
	b.hs	.LBB2_73
// %bb.46:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x10, [sp, #1024]                // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	add	x10, sp, #1624
	add	x9, x10, x9
	add	x9, x9, #2, lsl #12             // =8192
	cmp	x9, x8
	b.hs	.LBB2_73
.LBB2_47:                               //   in Loop: Header=BB2_11 Depth=2
	mov	x8, xzr
.LBB2_48:                               //   in Loop: Header=BB2_11 Depth=2
	mov	x9, x8
	cbz	x4, .LBB2_51
// %bb.49:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x9, [sp, #960]                  // 8-byte Folded Reload
	add	x9, x9, x27
	mul	x9, x24, x9
	add	x10, x19, x9, lsl #2
	ldr	x9, [sp, #496]                  // 8-byte Folded Reload
	add	x11, x9, x28, lsl #14
	mov	x12, x4
	mov	x9, x8
.LBB2_50:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x13, x9, #2
	ldr	s0, [x11, x13]
	str	s0, [x10, x13]
	add	x9, x9, #1
	subs	x12, x12, #1
	b.ne	.LBB2_50
.LBB2_51:                               //   in Loop: Header=BB2_11 Depth=2
	mvn	x8, x8
	add	x8, x8, x26
	cmp	x8, #3
	mov	w10, w26
	b.lo	.LBB2_56
// %bb.52:                              //   in Loop: Header=BB2_11 Depth=2
	sub	x8, x26, x9
	ldr	x10, [sp, #960]                 // 8-byte Folded Reload
	add	x10, x10, x27
	madd	x10, x24, x10, x9
	ldr	x11, [sp, #1008]                // 8-byte Folded Reload
	add	x10, x11, x10, lsl #2
	add	x9, x9, x28, lsl #12
	ldr	x11, [sp, #376]                 // 8-byte Folded Reload
	add	x9, x11, x9, lsl #2
.LBB2_53:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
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
	b.ne	.LBB2_53
// %bb.54:                              //   in Loop: Header=BB2_11 Depth=2
	mov	w10, w26
	b	.LBB2_56
.LBB2_55:                               //   in Loop: Header=BB2_11 Depth=2
	mov	w10, wzr
.LBB2_56:                               //   in Loop: Header=BB2_11 Depth=2
	cmp	w10, w24
	b.ge	.LBB2_58
// %bb.57:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #928]                  // 8-byte Folded Reload
	ldr	x9, [sp, #1088]                 // 8-byte Folded Reload
	add	x8, x9, x8
	add	x8, x19, x8, lsl #2
	add	x0, x8, w10, uxtw #2
	ldr	w8, [sp, #1056]                 // 4-byte Folded Reload
	sub	w8, w8, w10
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	bl	memset
	ldr	x4, [sp, #760]                  // 8-byte Folded Reload
	movi	v31.4s, #67, lsl #24
	movi	v30.4s, #191, lsl #24
	movi	v28.4s, #63, lsl #24
	mvni	v27.4s, #127, msl #16
	ldr	q29, [sp, #736]                 // 16-byte Folded Reload
.LBB2_58:                               //   in Loop: Header=BB2_11 Depth=2
	cmp	w26, #1
	b.lt	.LBB2_70
// %bb.59:                              //   in Loop: Header=BB2_11 Depth=2
	cmp	w26, #8
	b.lo	.LBB2_62
// %bb.60:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #1072]                 // 8-byte Folded Reload
	add	x8, x8, #3
	mul	x8, x8, x24
	add	x10, x19, x8, lsl #2
	lsl	x9, x28, #14
	ldr	x11, [sp, #456]                 // 8-byte Folded Reload
	add	x11, x11, x9
	cmp	x10, x11
	b.hs	.LBB2_75
// %bb.61:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x10, [sp, #1024]                // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	add	x10, sp, #1624
	add	x9, x10, x9
	add	x9, x9, #3, lsl #12             // =12288
	cmp	x9, x8
	b.hs	.LBB2_75
.LBB2_62:                               //   in Loop: Header=BB2_11 Depth=2
	mov	x8, xzr
.LBB2_63:                               //   in Loop: Header=BB2_11 Depth=2
	mov	x9, x8
	cbz	x4, .LBB2_66
// %bb.64:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x9, [sp, #944]                  // 8-byte Folded Reload
	add	x9, x9, x27
	mul	x9, x24, x9
	add	x10, x19, x9, lsl #2
	ldr	x9, [sp, #488]                  // 8-byte Folded Reload
	add	x11, x9, x28, lsl #14
	mov	x12, x4
	mov	x9, x8
.LBB2_65:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x13, x9, #2
	ldr	s0, [x11, x13]
	str	s0, [x10, x13]
	add	x9, x9, #1
	subs	x12, x12, #1
	b.ne	.LBB2_65
.LBB2_66:                               //   in Loop: Header=BB2_11 Depth=2
	mvn	x8, x8
	add	x8, x8, x26
	cmp	x8, #3
	mov	w10, w26
	b.lo	.LBB2_71
// %bb.67:                              //   in Loop: Header=BB2_11 Depth=2
	sub	x8, x26, x9
	ldr	x10, [sp, #944]                 // 8-byte Folded Reload
	add	x10, x10, x27
	madd	x10, x24, x10, x9
	ldr	x11, [sp, #1008]                // 8-byte Folded Reload
	add	x10, x11, x10, lsl #2
	add	x9, x9, x28, lsl #12
	ldr	x11, [sp, #368]                 // 8-byte Folded Reload
	add	x9, x11, x9, lsl #2
.LBB2_68:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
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
	b.ne	.LBB2_68
// %bb.69:                              //   in Loop: Header=BB2_11 Depth=2
	mov	w10, w26
	b	.LBB2_71
.LBB2_70:                               //   in Loop: Header=BB2_11 Depth=2
	mov	w10, wzr
.LBB2_71:                               //   in Loop: Header=BB2_11 Depth=2
	cmp	w10, w24
	b.ge	.LBB2_10
// %bb.72:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #920]                  // 8-byte Folded Reload
	ldr	x9, [sp, #1088]                 // 8-byte Folded Reload
	add	x8, x9, x8
	add	x8, x19, x8, lsl #2
	add	x0, x8, w10, uxtw #2
	ldr	w8, [sp, #1056]                 // 4-byte Folded Reload
	sub	w8, w8, w10
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	bl	memset
	ldr	x4, [sp, #760]                  // 8-byte Folded Reload
	movi	v31.4s, #67, lsl #24
	movi	v30.4s, #191, lsl #24
	movi	v28.4s, #63, lsl #24
	mvni	v27.4s, #127, msl #16
	ldr	q29, [sp, #736]                 // 16-byte Folded Reload
	b	.LBB2_10
.LBB2_73:                               //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #512]                  // 8-byte Folded Reload
	cmp	x8, #24
	b.hs	.LBB2_89
// %bb.74:                              //   in Loop: Header=BB2_11 Depth=2
	mov	x8, xzr
	b	.LBB2_91
.LBB2_75:                               //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #512]                  // 8-byte Folded Reload
	cmp	x8, #24
	b.hs	.LBB2_95
// %bb.76:                              //   in Loop: Header=BB2_11 Depth=2
	mov	x8, xzr
	b	.LBB2_97
.LBB2_77:                               //   in Loop: Header=BB2_11 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #232]                  // 8-byte Folded Reload
	add	x9, x9, x28, lsl #14
	ldr	x10, [sp, #992]                 // 8-byte Folded Reload
	add	x10, x10, x27
	mul	x10, x24, x10
	ldr	x11, [sp, #904]                 // 8-byte Folded Reload
	add	x10, x11, x10, lsl #2
	ldr	x11, [sp, #408]                 // 8-byte Folded Reload
.LBB2_78:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x9, #-64]
	stp	q0, q1, [x10, #-64]
	ldp	q0, q1, [x9, #-32]
	stp	q0, q1, [x10, #-32]
	ldp	q0, q1, [x9]
	stp	q0, q1, [x10]
	ldp	q0, q1, [x9, #32]
	add	x8, x8, #32
	stp	q0, q1, [x10, #32]
	subs	x11, x11, #4
	add	x9, x9, #128
	add	x10, x10, #128
	b.ne	.LBB2_78
.LBB2_79:                               //   in Loop: Header=BB2_11 Depth=2
	ldr	x9, [sp, #528]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_82
// %bb.80:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x9, [sp, #992]                  // 8-byte Folded Reload
	add	x9, x9, x27
	madd	x9, x24, x9, x8
	ldr	x10, [sp, #912]                 // 8-byte Folded Reload
	add	x9, x10, x9, lsl #2
	add	x8, x8, x28, lsl #12
	ldr	x10, [sp, #280]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	ldr	x10, [sp, #528]                 // 8-byte Folded Reload
.LBB2_81:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x8, #-16]
	stp	q0, q1, [x9, #-16]
	subs	x10, x10, #1
	add	x9, x9, #32
	add	x8, x8, #32
	b.ne	.LBB2_81
.LBB2_82:                               //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #520]                  // 8-byte Folded Reload
	cmp	x8, x26
	mov	w10, w26
	b.eq	.LBB2_25
	b	.LBB2_17
.LBB2_83:                               //   in Loop: Header=BB2_11 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #256]                  // 8-byte Folded Reload
	add	x9, x9, x28, lsl #14
	ldr	x10, [sp, #976]                 // 8-byte Folded Reload
	add	x10, x10, x27
	mul	x10, x24, x10
	ldr	x11, [sp, #904]                 // 8-byte Folded Reload
	add	x10, x11, x10, lsl #2
	ldr	x11, [sp, #408]                 // 8-byte Folded Reload
.LBB2_84:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x9, #-112]
	stp	q0, q1, [x10, #-64]
	ldp	q0, q1, [x9, #-80]
	stp	q0, q1, [x10, #-32]
	ldp	q0, q1, [x9, #-48]
	stp	q0, q1, [x10]
	ldp	q0, q1, [x9, #-16]
	add	x8, x8, #32
	stp	q0, q1, [x10, #32]
	subs	x11, x11, #4
	add	x9, x9, #128
	add	x10, x10, #128
	b.ne	.LBB2_84
.LBB2_85:                               //   in Loop: Header=BB2_11 Depth=2
	ldr	x9, [sp, #528]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_88
// %bb.86:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x9, [sp, #976]                  // 8-byte Folded Reload
	add	x9, x9, x27
	madd	x9, x24, x9, x8
	ldr	x10, [sp, #912]                 // 8-byte Folded Reload
	add	x9, x10, x9, lsl #2
	add	x8, x8, x28, lsl #12
	ldr	x10, [sp, #320]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	ldr	x10, [sp, #528]                 // 8-byte Folded Reload
.LBB2_87:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x8, #-16]
	stp	q0, q1, [x9, #-16]
	subs	x10, x10, #1
	add	x9, x9, #32
	add	x8, x8, #32
	b.ne	.LBB2_87
.LBB2_88:                               //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #520]                  // 8-byte Folded Reload
	cmp	x8, x26
	mov	w10, w26
	b.eq	.LBB2_41
	b	.LBB2_33
.LBB2_89:                               //   in Loop: Header=BB2_11 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #248]                  // 8-byte Folded Reload
	add	x9, x9, x28, lsl #14
	ldr	x10, [sp, #960]                 // 8-byte Folded Reload
	add	x10, x10, x27
	mul	x10, x24, x10
	ldr	x11, [sp, #904]                 // 8-byte Folded Reload
	add	x10, x11, x10, lsl #2
	ldr	x11, [sp, #408]                 // 8-byte Folded Reload
.LBB2_90:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x9, #-112]
	stp	q0, q1, [x10, #-64]
	ldp	q0, q1, [x9, #-80]
	stp	q0, q1, [x10, #-32]
	ldp	q0, q1, [x9, #-48]
	stp	q0, q1, [x10]
	ldp	q0, q1, [x9, #-16]
	add	x8, x8, #32
	stp	q0, q1, [x10, #32]
	subs	x11, x11, #4
	add	x9, x9, #128
	add	x10, x10, #128
	b.ne	.LBB2_90
.LBB2_91:                               //   in Loop: Header=BB2_11 Depth=2
	ldr	x9, [sp, #528]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_94
// %bb.92:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x9, [sp, #960]                  // 8-byte Folded Reload
	add	x9, x9, x27
	madd	x9, x24, x9, x8
	ldr	x10, [sp, #912]                 // 8-byte Folded Reload
	add	x9, x10, x9, lsl #2
	add	x8, x8, x28, lsl #12
	ldr	x10, [sp, #312]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	ldr	x10, [sp, #528]                 // 8-byte Folded Reload
.LBB2_93:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x8, #-16]
	stp	q0, q1, [x9, #-16]
	subs	x10, x10, #1
	add	x9, x9, #32
	add	x8, x8, #32
	b.ne	.LBB2_93
.LBB2_94:                               //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #520]                  // 8-byte Folded Reload
	cmp	x8, x26
	mov	w10, w26
	b.eq	.LBB2_56
	b	.LBB2_48
.LBB2_95:                               //   in Loop: Header=BB2_11 Depth=2
	mov	x8, xzr
	ldr	x9, [sp, #240]                  // 8-byte Folded Reload
	add	x9, x9, x28, lsl #14
	ldr	x10, [sp, #944]                 // 8-byte Folded Reload
	add	x10, x10, x27
	mul	x10, x24, x10
	ldr	x11, [sp, #904]                 // 8-byte Folded Reload
	add	x10, x11, x10, lsl #2
	ldr	x11, [sp, #408]                 // 8-byte Folded Reload
.LBB2_96:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x9, #-112]
	stp	q0, q1, [x10, #-64]
	ldp	q0, q1, [x9, #-80]
	stp	q0, q1, [x10, #-32]
	ldp	q0, q1, [x9, #-48]
	stp	q0, q1, [x10]
	ldp	q0, q1, [x9, #-16]
	add	x8, x8, #32
	stp	q0, q1, [x10, #32]
	subs	x11, x11, #4
	add	x9, x9, #128
	add	x10, x10, #128
	b.ne	.LBB2_96
.LBB2_97:                               //   in Loop: Header=BB2_11 Depth=2
	ldr	x9, [sp, #528]                  // 8-byte Folded Reload
	cbz	x9, .LBB2_100
// %bb.98:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x9, [sp, #944]                  // 8-byte Folded Reload
	add	x9, x9, x27
	madd	x9, x24, x9, x8
	ldr	x10, [sp, #912]                 // 8-byte Folded Reload
	add	x9, x10, x9, lsl #2
	add	x8, x8, x28, lsl #12
	ldr	x10, [sp, #304]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
	ldr	x10, [sp, #528]                 // 8-byte Folded Reload
.LBB2_99:                               //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_11 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q0, q1, [x8, #-16]
	stp	q0, q1, [x9, #-16]
	subs	x10, x10, #1
	add	x9, x9, #32
	add	x8, x8, #32
	b.ne	.LBB2_99
.LBB2_100:                              //   in Loop: Header=BB2_11 Depth=2
	ldr	x8, [sp, #520]                  // 8-byte Folded Reload
	cmp	x8, x26
	mov	w10, w26
	b.eq	.LBB2_71
	b	.LBB2_63
.LBB2_101:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x8, xzr
	str	x14, [sp, #624]                 // 8-byte Folded Spill
	str	x16, [sp, #640]                 // 8-byte Folded Spill
	str	x0, [sp, #632]                  // 8-byte Folded Spill
	str	x2, [sp, #656]                  // 8-byte Folded Spill
	mov	x15, x1
.LBB2_102:                              //   in Loop: Header=BB2_6 Depth=1
	lsl	x3, x8, #2
	add	x17, x1, x13
	cmp	w9, #0
	str	x15, [sp, #616]                 // 8-byte Folded Spill
	add	x15, x15, x3
	ldr	w4, [x20, #100]
	csel	x14, x17, x15, eq
	add	x15, x17, x13
	str	x14, [sp, #584]                 // 8-byte Folded Spill
	add	x5, x14, x3
	and	x14, x9, #0xffffffff
	str	x14, [sp, #728]                 // 8-byte Folded Spill
	mov	w30, w26
	csel	x14, x15, x5, eq
	add	x13, x15, x13
	str	x14, [sp, #576]                 // 8-byte Folded Spill
	add	x3, x14, x3
	csel	x14, x13, x3, eq
	str	x14, [sp, #568]                 // 8-byte Folded Spill
	mov	w5, w26
	mov	w3, w26
	mov	w14, w26
	cbz	w4, .LBB2_205
// %bb.103:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x3, [sp, #776]                  // 8-byte Folded Reload
	ldr	x14, [sp, #728]                 // 8-byte Folded Reload
	cbz	w3, .LBB2_109
// %bb.104:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	w2, [x2]
	and	w2, w2, #0x7fffffff
	cmp	w2, w27
	mov	w5, w26
	b.hi	.LBB2_129
// %bb.105:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x2, xzr
	ldr	w3, [sp, #348]                  // 4-byte Folded Reload
	msub	w3, w3, w7, w19
	add	x3, x10, w3, sxtw
	ldr	x4, [sp, #776]                  // 8-byte Folded Reload
	mul	x3, x3, x4
	add	x3, x11, x3, lsl #2
	add	x3, x3, #4
	sub	x4, x4, #1
.LBB2_106:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x4, x2
	b.eq	.LBB2_109
// %bb.107:                             //   in Loop: Header=BB2_106 Depth=2
	ldr	w5, [x3, x2, lsl #2]
	and	w5, w5, #0x7fffffff
	add	x2, x2, #1
	cmp	w5, w28
	b.lo	.LBB2_106
// %bb.108:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x3, [sp, #776]                  // 8-byte Folded Reload
	cmp	x2, x3
	mov	w5, w26
	b.lo	.LBB2_128
.LBB2_109:                              //   in Loop: Header=BB2_6 Depth=1
	cbz	w14, .LBB2_115
// %bb.110:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x2, [sp, #656]                  // 8-byte Folded Reload
	ldr	w2, [x2]
	and	w2, w2, #0x7fffffff
	cmp	w2, w27
	mov	w5, w26
	b.hi	.LBB2_128
// %bb.111:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x2, xzr
	ldr	x3, [sp, #656]                  // 8-byte Folded Reload
	add	x3, x3, #4
	sub	x4, x8, #1
.LBB2_112:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x4, x2
	b.eq	.LBB2_115
// %bb.113:                             //   in Loop: Header=BB2_112 Depth=2
	ldr	w5, [x3, x2, lsl #2]
	and	w5, w5, #0x7fffffff
	add	x2, x2, #1
	cmp	w5, w28
	b.lo	.LBB2_112
// %bb.114:                             //   in Loop: Header=BB2_6 Depth=1
	cmp	x2, x8
	mov	w5, w26
	b.lo	.LBB2_128
.LBB2_115:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x2, [sp, #776]                  // 8-byte Folded Reload
	cbz	w2, .LBB2_121
// %bb.116:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	w1, [x1]
	and	w1, w1, #0x7fffffff
	cmp	w1, w27
	mov	w5, w26
	b.hi	.LBB2_129
// %bb.117:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x1, xzr
	ldr	w2, [sp, #348]                  // 4-byte Folded Reload
	mul	w2, w2, w7
	sub	w2, w19, w2
	add	x2, x12, w2, sxtw
	ldr	x3, [sp, #776]                  // 8-byte Folded Reload
	mul	x2, x2, x3
	add	x2, x11, x2, lsl #2
	add	x2, x2, #4
	sub	x3, x3, #1
.LBB2_118:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x3, x1
	b.eq	.LBB2_121
// %bb.119:                             //   in Loop: Header=BB2_118 Depth=2
	ldr	w4, [x2, x1, lsl #2]
	and	w4, w4, #0x7fffffff
	add	x1, x1, #1
	cmp	w4, w28
	b.lo	.LBB2_118
// %bb.120:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x2, [sp, #776]                  // 8-byte Folded Reload
	cmp	x1, x2
	mov	w5, w26
	b.lo	.LBB2_128
.LBB2_121:                              //   in Loop: Header=BB2_6 Depth=1
	cbz	w9, .LBB2_127
// %bb.122:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x1, [sp, #616]                  // 8-byte Folded Reload
	ldr	w1, [x1]
	and	w1, w1, #0x7fffffff
	cmp	w1, w27
	mov	w5, w26
	b.hi	.LBB2_128
// %bb.123:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x1, xzr
	ldr	x2, [sp, #616]                  // 8-byte Folded Reload
	add	x2, x2, #4
	sub	x3, x8, #1
.LBB2_124:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x3, x1
	b.eq	.LBB2_127
// %bb.125:                             //   in Loop: Header=BB2_124 Depth=2
	ldr	w4, [x2, x1, lsl #2]
	and	w4, w4, #0x7fffffff
	add	x1, x1, #1
	cmp	w4, w28
	b.lo	.LBB2_124
// %bb.126:                             //   in Loop: Header=BB2_6 Depth=1
	cmp	x1, x8
	mov	w5, w26
	b.lo	.LBB2_128
.LBB2_127:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	w1, [x20, #52]
	orr	w2, w6, #0x1
	add	w5, w2, w1
.LBB2_128:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x1, [sp, #776]                  // 8-byte Folded Reload
	cbz	w1, .LBB2_135
.LBB2_129:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	w0, [x0]
	and	w0, w0, #0x7fffffff
	cmp	w0, w27
	b.ls	.LBB2_131
.LBB2_130:                              //   in Loop: Header=BB2_6 Depth=1
	mov	w3, w26
	b	.LBB2_152
.LBB2_131:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x0, xzr
	ldr	w1, [sp, #348]                  // 4-byte Folded Reload
	mul	w1, w1, w7
	sub	w1, w19, w1
	add	x1, x10, w1, sxtw
	lsl	x1, x1, #2
	add	x1, x1, #4
	ldr	x2, [sp, #776]                  // 8-byte Folded Reload
	madd	x1, x1, x2, x11
	add	x1, x1, #4
	sub	x2, x2, #1
.LBB2_132:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x2, x0
	b.eq	.LBB2_135
// %bb.133:                             //   in Loop: Header=BB2_132 Depth=2
	ldr	w3, [x1, x0, lsl #2]
	and	w3, w3, #0x7fffffff
	add	x0, x0, #1
	cmp	w3, w28
	b.lo	.LBB2_132
// %bb.134:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x1, [sp, #776]                  // 8-byte Folded Reload
	cmp	x0, x1
	mov	w3, w26
	b.lo	.LBB2_151
.LBB2_135:                              //   in Loop: Header=BB2_6 Depth=1
	cbz	w14, .LBB2_142
// %bb.136:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x1, [sp, #632]                  // 8-byte Folded Reload
	ldr	w0, [x1]
	and	w0, w0, #0x7fffffff
	cmp	w0, w27
	b.ls	.LBB2_138
.LBB2_137:                              //   in Loop: Header=BB2_6 Depth=1
	mov	w3, w26
	ldr	x17, [sp, #776]                 // 8-byte Folded Reload
	cbnz	w17, .LBB2_152
	b	.LBB2_164
.LBB2_138:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x0, xzr
	add	x1, x1, #4
	sub	x2, x8, #1
.LBB2_139:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x2, x0
	b.eq	.LBB2_142
// %bb.140:                             //   in Loop: Header=BB2_139 Depth=2
	ldr	w3, [x1, x0, lsl #2]
	and	w3, w3, #0x7fffffff
	add	x0, x0, #1
	cmp	w3, w28
	b.lo	.LBB2_139
// %bb.141:                             //   in Loop: Header=BB2_6 Depth=1
	cmp	x0, x8
	b.lo	.LBB2_137
.LBB2_142:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x0, [sp, #776]                  // 8-byte Folded Reload
	cbz	w0, .LBB2_148
// %bb.143:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	w17, [x17]
	and	w17, w17, #0x7fffffff
	cmp	w17, w27
	b.hi	.LBB2_130
// %bb.144:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x17, xzr
	ldr	x0, [sp, #768]                  // 8-byte Folded Reload
	ldr	x1, [sp, #352]                  // 8-byte Folded Reload
	mul	x0, x1, x0
	lsl	x0, x0, #2
	ldr	w1, [sp, #348]                  // 4-byte Folded Reload
	mul	w1, w1, w7
	sub	w1, w19, w1
	add	x0, x0, w1, sxtw #2
	add	x0, x0, #4
	ldr	x1, [sp, #776]                  // 8-byte Folded Reload
	madd	x0, x0, x1, x11
	add	x0, x0, #4
	sub	x1, x1, #1
.LBB2_145:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x1, x17
	b.eq	.LBB2_148
// %bb.146:                             //   in Loop: Header=BB2_145 Depth=2
	ldr	w2, [x0, x17, lsl #2]
	and	w2, w2, #0x7fffffff
	add	x17, x17, #1
	cmp	w2, w28
	b.lo	.LBB2_145
// %bb.147:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x0, [sp, #776]                  // 8-byte Folded Reload
	cmp	x17, x0
	b.lo	.LBB2_137
.LBB2_148:                              //   in Loop: Header=BB2_6 Depth=1
	cbz	w9, .LBB2_163
// %bb.149:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x14, [sp, #584]                 // 8-byte Folded Reload
	ldr	w17, [x14]
	and	w17, w17, #0x7fffffff
	cmp	w17, w27
	b.ls	.LBB2_159
// %bb.150:                             //   in Loop: Header=BB2_6 Depth=1
	mov	w3, w26
	ldr	x14, [sp, #728]                 // 8-byte Folded Reload
.LBB2_151:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x17, [sp, #776]                 // 8-byte Folded Reload
	cbz	w17, .LBB2_164
.LBB2_152:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	w16, [x16]
	and	w16, w16, #0x7fffffff
	cmp	w16, w27
	b.ls	.LBB2_154
.LBB2_153:                              //   in Loop: Header=BB2_6 Depth=1
	mov	w30, w26
	b	.LBB2_184
.LBB2_154:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x16, xzr
	ldr	w17, [sp, #348]                 // 4-byte Folded Reload
	mul	w17, w17, w7
	sub	w17, w19, w17
	add	x17, x10, w17, sxtw
	lsl	x17, x17, #2
	add	x17, x17, #8
	ldr	x0, [sp, #776]                  // 8-byte Folded Reload
	madd	x17, x17, x0, x11
	add	x17, x17, #4
	sub	x0, x0, #1
.LBB2_155:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x0, x16
	b.eq	.LBB2_164
// %bb.156:                             //   in Loop: Header=BB2_155 Depth=2
	ldr	w1, [x17, x16, lsl #2]
	and	w1, w1, #0x7fffffff
	add	x16, x16, #1
	cmp	w1, w28
	b.lo	.LBB2_155
// %bb.157:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x17, [sp, #776]                 // 8-byte Folded Reload
	cmp	x16, x17
	mov	w30, w26
	b.lo	.LBB2_183
	b	.LBB2_164
.LBB2_158:                              //   in Loop: Header=BB2_6 Depth=1
	adrp	x8, :got:stderr
	ldr	x8, [x8, :got_lo12:stderr]
	ldr	x3, [x8]
	adrp	x0, .L.str.6
	add	x0, x0, :lo12:.L.str.6
	mov	w1, #26
	mov	w2, #1
	bl	fwrite
	movi	v31.4s, #67, lsl #24
	movi	v30.4s, #191, lsl #24
	movi	v28.4s, #63, lsl #24
	mvni	v27.4s, #127, msl #16
	ldr	q29, [sp, #736]                 // 16-byte Folded Reload
	b	.LBB2_7
.LBB2_159:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x17, xzr
	add	x0, x14, #4
	sub	x1, x8, #1
	ldr	x14, [sp, #728]                 // 8-byte Folded Reload
.LBB2_160:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x1, x17
	b.eq	.LBB2_163
// %bb.161:                             //   in Loop: Header=BB2_160 Depth=2
	ldr	w2, [x0, x17, lsl #2]
	and	w2, w2, #0x7fffffff
	add	x17, x17, #1
	cmp	w2, w28
	b.lo	.LBB2_160
// %bb.162:                             //   in Loop: Header=BB2_6 Depth=1
	cmp	x17, x8
	b.lo	.LBB2_137
.LBB2_163:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	w17, [x20, #52]
	orr	w0, w6, #0x2
	add	w3, w0, w17
	ldr	x17, [sp, #776]                 // 8-byte Folded Reload
	cbnz	w17, .LBB2_152
.LBB2_164:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x17, [sp, #640]                 // 8-byte Folded Reload
	cbz	w14, .LBB2_170
// %bb.165:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	w16, [x17]
	and	w16, w16, #0x7fffffff
	cmp	w16, w27
	b.hi	.LBB2_182
// %bb.166:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x16, xzr
	add	x17, x17, #4
	sub	x0, x8, #1
.LBB2_167:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x0, x16
	b.eq	.LBB2_170
// %bb.168:                             //   in Loop: Header=BB2_167 Depth=2
	ldr	w1, [x17, x16, lsl #2]
	and	w1, w1, #0x7fffffff
	add	x16, x16, #1
	cmp	w1, w28
	b.lo	.LBB2_167
// %bb.169:                             //   in Loop: Header=BB2_6 Depth=1
	cmp	x16, x8
	b.lo	.LBB2_182
.LBB2_170:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x16, [sp, #776]                 // 8-byte Folded Reload
	cbz	w16, .LBB2_176
// %bb.171:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	w15, [x15]
	and	w15, w15, #0x7fffffff
	cmp	w15, w27
	b.hi	.LBB2_153
// %bb.172:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x15, xzr
	ldr	x16, [sp, #768]                 // 8-byte Folded Reload
	ldr	x17, [sp, #352]                 // 8-byte Folded Reload
	mul	x16, x17, x16
	lsl	x16, x16, #2
	ldr	w17, [sp, #348]                 // 4-byte Folded Reload
	mul	w17, w17, w7
	sub	w17, w19, w17
	add	x16, x16, w17, sxtw #2
	add	x16, x16, #8
	ldr	x17, [sp, #776]                 // 8-byte Folded Reload
	madd	x16, x16, x17, x11
	add	x16, x16, #4
	sub	x17, x17, #1
.LBB2_173:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x17, x15
	b.eq	.LBB2_176
// %bb.174:                             //   in Loop: Header=BB2_173 Depth=2
	ldr	w0, [x16, x15, lsl #2]
	and	w0, w0, #0x7fffffff
	add	x15, x15, #1
	cmp	w0, w28
	b.lo	.LBB2_173
// %bb.175:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x16, [sp, #776]                 // 8-byte Folded Reload
	cmp	x15, x16
	b.lo	.LBB2_182
.LBB2_176:                              //   in Loop: Header=BB2_6 Depth=1
	cbz	w9, .LBB2_189
// %bb.177:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x14, [sp, #576]                 // 8-byte Folded Reload
	ldr	w15, [x14]
	and	w15, w15, #0x7fffffff
	cmp	w15, w27
	b.hi	.LBB2_182
// %bb.178:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x15, xzr
	add	x16, x14, #4
	sub	x17, x8, #1
.LBB2_179:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x17, x15
	b.eq	.LBB2_189
// %bb.180:                             //   in Loop: Header=BB2_179 Depth=2
	ldr	w0, [x16, x15, lsl #2]
	and	w0, w0, #0x7fffffff
	add	x15, x15, #1
	cmp	w0, w28
	b.lo	.LBB2_179
// %bb.181:                             //   in Loop: Header=BB2_6 Depth=1
	cmp	x15, x8
	b.hs	.LBB2_189
.LBB2_182:                              //   in Loop: Header=BB2_6 Depth=1
	mov	w30, w26
.LBB2_183:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x15, [sp, #776]                 // 8-byte Folded Reload
	cbz	w15, .LBB2_190
.LBB2_184:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x14, [sp, #1088]                // 8-byte Folded Reload
	ldr	w14, [x14]
	and	w14, w14, #0x7fffffff
	cmp	w14, w27
	b.hi	.LBB2_204
// %bb.185:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x14, xzr
	ldr	w15, [sp, #348]                 // 4-byte Folded Reload
	mul	w15, w15, w7
	sub	w15, w19, w15
	add	x15, x10, w15, sxtw
	lsl	x15, x15, #2
	add	x15, x15, #12
	ldr	x16, [sp, #776]                 // 8-byte Folded Reload
	madd	x15, x15, x16, x11
	add	x15, x15, #4
	sub	x16, x16, #1
.LBB2_186:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x16, x14
	b.eq	.LBB2_190
// %bb.187:                             //   in Loop: Header=BB2_186 Depth=2
	ldr	w17, [x15, x14, lsl #2]
	and	w17, w17, #0x7fffffff
	add	x14, x14, #1
	cmp	w17, w28
	b.lo	.LBB2_186
// %bb.188:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x15, [sp, #776]                 // 8-byte Folded Reload
	cmp	x14, x15
	mov	w14, w26
	b.lo	.LBB2_205
	b	.LBB2_190
.LBB2_189:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	w15, [x20, #52]
	orr	w16, w6, #0x3
	add	w30, w16, w15
	ldr	x15, [sp, #776]                 // 8-byte Folded Reload
	cbnz	w15, .LBB2_184
.LBB2_190:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x14, [sp, #728]                 // 8-byte Folded Reload
	cbz	w14, .LBB2_196
// %bb.191:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x15, [sp, #624]                 // 8-byte Folded Reload
	ldr	w14, [x15]
	and	w14, w14, #0x7fffffff
	cmp	w14, w27
	b.hi	.LBB2_204
// %bb.192:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x14, xzr
	add	x15, x15, #4
	sub	x16, x8, #1
.LBB2_193:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x16, x14
	b.eq	.LBB2_196
// %bb.194:                             //   in Loop: Header=BB2_193 Depth=2
	ldr	w17, [x15, x14, lsl #2]
	and	w17, w17, #0x7fffffff
	add	x14, x14, #1
	cmp	w17, w28
	b.lo	.LBB2_193
// %bb.195:                             //   in Loop: Header=BB2_6 Depth=1
	cmp	x14, x8
	b.lo	.LBB2_204
.LBB2_196:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x14, [sp, #776]                 // 8-byte Folded Reload
	cbz	w14, .LBB2_202
// %bb.197:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	w13, [x13]
	and	w13, w13, #0x7fffffff
	cmp	w13, w27
	b.hi	.LBB2_204
// %bb.198:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x13, xzr
	ldr	x14, [sp, #768]                 // 8-byte Folded Reload
	ldr	x15, [sp, #352]                 // 8-byte Folded Reload
	mul	x14, x15, x14
	lsl	x14, x14, #2
	ldr	w15, [sp, #348]                 // 4-byte Folded Reload
	mul	w15, w15, w7
	sub	w15, w19, w15
	add	x14, x14, w15, sxtw #2
	add	x14, x14, #12
	ldr	x15, [sp, #776]                 // 8-byte Folded Reload
	madd	x14, x14, x15, x11
	add	x14, x14, #4
	sub	x15, x15, #1
.LBB2_199:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x15, x13
	b.eq	.LBB2_202
// %bb.200:                             //   in Loop: Header=BB2_199 Depth=2
	ldr	w16, [x14, x13, lsl #2]
	and	w16, w16, #0x7fffffff
	add	x13, x13, #1
	cmp	w16, w28
	b.lo	.LBB2_199
// %bb.201:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x14, [sp, #776]                 // 8-byte Folded Reload
	cmp	x13, x14
	b.lo	.LBB2_204
.LBB2_202:                              //   in Loop: Header=BB2_6 Depth=1
	cbz	w9, .LBB2_466
// %bb.203:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x13, [sp, #568]                 // 8-byte Folded Reload
	ldr	w9, [x13]
	and	w9, w9, #0x7fffffff
	cmp	w9, w27
	b.ls	.LBB2_462
.LBB2_204:                              //   in Loop: Header=BB2_6 Depth=1
	mov	w14, w26
.LBB2_205:                              //   in Loop: Header=BB2_6 Depth=1
	str	w7, [sp, #332]                  // 4-byte Folded Spill
	str	x6, [sp, #296]                  // 8-byte Folded Spill
	str	w19, [sp, #364]                 // 4-byte Folded Spill
	str	x24, [sp, #336]                 // 8-byte Folded Spill
	cmp	w5, w3
	stp	x3, x5, [sp, #392]              // 16-byte Folded Spill
	csel	w8, w5, w3, gt
	cmp	w30, w8
	stp	x14, x30, [sp, #464]            // 16-byte Folded Spill
	csel	w8, w30, w8, gt
	cmp	w14, w8
	csel	w8, w14, w8, gt
	str	x8, [sp, #720]                  // 8-byte Folded Spill
	cmp	w8, #1
	ldr	x2, [sp, #184]                  // 8-byte Folded Reload
	b.lt	.LBB2_328
// %bb.206:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x7, xzr
	ldp	x8, x9, [sp, #464]              // 16-byte Folded Reload
                                        // kill: def $w8 killed $w8 killed $x8 def $x8
                                        // kill: def $w9 killed $w9 killed $x9 def $x9
	ldp	x13, x14, [sp, #392]            // 16-byte Folded Reload
                                        // kill: def $w13 killed $w13 killed $x13 def $x13
                                        // kill: def $w14 killed $w14 killed $x14 def $x14
	ldr	x1, [sp, #776]                  // 8-byte Folded Reload
	and	x15, x1, #0xffffffff
	ldr	x16, [sp, #768]                 // 8-byte Folded Reload
	ldr	x17, [sp, #352]                 // 8-byte Folded Reload
	mul	x16, x17, x16
	ldr	w17, [sp, #348]                 // 4-byte Folded Reload
	ldr	w0, [sp, #332]                  // 4-byte Folded Reload
	mul	w17, w17, w0
	sxtw	x30, w8
	sxtw	x9, w9
	sxtw	x8, w13
	ldr	w13, [sp, #364]                 // 4-byte Folded Reload
	sub	w13, w13, w17
	sxtw	x17, w13
	lsl	x16, x16, #2
	add	x13, x16, w13, sxtw #2
	add	x12, x12, x17
	add	x16, x10, x17
	mul	x12, x12, x1
	lsl	x17, x16, #2
	add	x10, x17, #12
	madd	x3, x10, x1, x11
	sxtw	x10, w14
	add	x14, x17, #8
	madd	x4, x14, x1, x11
	lsl	x5, x15, #2
	add	x14, x13, #12
	madd	x6, x14, x1, x11
	add	x14, x17, #4
	madd	x14, x14, x1, x11
	str	x14, [sp, #560]                 // 8-byte Folded Spill
	add	x15, x13, #8
	add	x13, x13, #4
	mul	x16, x16, x1
	add	x14, sp, #1624
	madd	x15, x15, x1, x11
	str	x15, [sp, #552]                 // 8-byte Folded Spill
	madd	x13, x13, x1, x11
	str	x13, [sp, #544]                 // 8-byte Folded Spill
	add	x12, x11, x12, lsl #2
	str	x12, [sp, #536]                 // 8-byte Folded Spill
	ldr	x12, [sp, #88]                  // 8-byte Folded Reload
	str	x12, [sp, #928]                 // 8-byte Folded Spill
	add	x27, x11, x16, lsl #2
	ldr	x11, [sp, #96]                  // 8-byte Folded Reload
	str	x11, [sp, #848]                 // 8-byte Folded Spill
	ldr	x11, [sp, #104]                 // 8-byte Folded Reload
	str	x11, [sp, #920]                 // 8-byte Folded Spill
	ldr	x11, [sp, #112]                 // 8-byte Folded Reload
	str	x11, [sp, #912]                 // 8-byte Folded Spill
	ldp	x28, x11, [sp, #128]            // 16-byte Folded Reload
	orr	x12, xzr, #0x8
	madd	x11, x11, x1, x12
	str	x11, [sp, #856]                 // 8-byte Folded Spill
	ldr	x11, [sp, #120]                 // 8-byte Folded Reload
	str	x11, [sp, #904]                 // 8-byte Folded Spill
	ldp	x24, x19, [sp, #304]            // 16-byte Folded Reload
	ldr	x11, [sp, #320]                 // 8-byte Folded Reload
	mov	w12, #8
	str	x3, [sp, #712]                  // 8-byte Folded Spill
	str	x4, [sp, #704]                  // 8-byte Folded Spill
	str	x5, [sp, #696]                  // 8-byte Folded Spill
	str	x6, [sp, #688]                  // 8-byte Folded Spill
	str	x27, [sp, #680]                 // 8-byte Folded Spill
	b	.LBB2_208
.LBB2_207:                              //   in Loop: Header=BB2_208 Depth=2
	add	x7, x7, #16
	add	x12, x12, #16
	ldr	x13, [sp, #856]                 // 8-byte Folded Reload
	add	x13, x13, #16
	str	x13, [sp, #856]                 // 8-byte Folded Spill
	add	x14, x14, #64
	add	x11, x11, #64
	add	x19, x19, #64
	add	x24, x24, #64
	add	x28, x28, #64
	ldr	x13, [sp, #904]                 // 8-byte Folded Reload
	add	x13, x13, #64
	str	x13, [sp, #904]                 // 8-byte Folded Spill
	ldr	x13, [sp, #912]                 // 8-byte Folded Reload
	add	x13, x13, #64
	str	x13, [sp, #912]                 // 8-byte Folded Spill
	ldr	x13, [sp, #920]                 // 8-byte Folded Reload
	add	x13, x13, #64
	str	x13, [sp, #920]                 // 8-byte Folded Spill
	add	x27, x27, #64
	str	x27, [sp, #848]                 // 8-byte Folded Spill
	ldr	x13, [sp, #928]                 // 8-byte Folded Reload
	add	x13, x13, #64
	str	x13, [sp, #928]                 // 8-byte Folded Spill
	ldr	x13, [sp, #720]                 // 8-byte Folded Reload
	cmp	x7, x13
	ldr	x27, [sp, #680]                 // 8-byte Folded Reload
	b.hs	.LBB2_328
.LBB2_208:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB2_210 Depth 3
                                        //       Child Loop BB2_214 Depth 3
                                        //       Child Loop BB2_220 Depth 3
                                        //       Child Loop BB2_248 Depth 3
                                        //       Child Loop BB2_276 Depth 3
                                        //       Child Loop BB2_304 Depth 3
	ldr	x13, [sp, #776]                 // 8-byte Folded Reload
	cmp	w13, #1
	b.lt	.LBB2_211
// %bb.209:                             //   in Loop: Header=BB2_208 Depth=2
	mov	x13, xzr
	movi	v29.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	ldr	x15, [x20, #32]
	movi	v17.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	add	x15, x15, x12, lsl #2
	movi	v31.2d, #0000000000000000
	movi	v24.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #1056]                 // 16-byte Folded Spill
	movi	v0.2d, #0000000000000000
	stp	q1, q0, [sp, #944]              // 32-byte Folded Spill
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #976]                  // 16-byte Folded Spill
	movi	v22.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #1072]                 // 16-byte Folded Spill
	movi	v13.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #1088]                 // 16-byte Folded Spill
	ldr	x16, [sp, #560]                 // 8-byte Folded Reload
	ldr	x17, [sp, #552]                 // 8-byte Folded Reload
	ldr	x0, [sp, #544]                  // 8-byte Folded Reload
	ldr	x1, [sp, #536]                  // 8-byte Folded Reload
.LBB2_210:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_208 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q1, q0, [x15, #-32]
	ldr	s4, [x27, x13]
	fmla	v29.4s, v1.4s, v4.s[0]
	fmla	v27.4s, v0.4s, v4.s[0]
	ldp	q3, q2, [x15]
	fmla	v5.4s, v3.4s, v4.s[0]
	fmla	v19.4s, v2.4s, v4.s[0]
	ldr	s4, [x16, x13]
	fmla	v17.4s, v1.4s, v4.s[0]
	fmla	v7.4s, v0.4s, v4.s[0]
	fmla	v8.4s, v3.4s, v4.s[0]
	fmla	v18.4s, v2.4s, v4.s[0]
	ldr	s4, [x4, x13]
	fmla	v16.4s, v1.4s, v4.s[0]
	fmla	v12.4s, v0.4s, v4.s[0]
	fmla	v31.4s, v3.4s, v4.s[0]
	fmla	v24.4s, v2.4s, v4.s[0]
	ldr	s4, [x3, x13]
	mov	v9.16b, v8.16b
	mov	v8.16b, v29.16b
	mov	v29.16b, v26.16b
	mov	v26.16b, v24.16b
	mov	v24.16b, v19.16b
	ldr	q19, [sp, #944]                 // 16-byte Folded Reload
	fmla	v19.4s, v1.4s, v4.s[0]
	str	q19, [sp, #944]                 // 16-byte Folded Spill
	fmla	v11.4s, v0.4s, v4.s[0]
	fmla	v30.4s, v3.4s, v4.s[0]
	fmla	v23.4s, v2.4s, v4.s[0]
	ldr	s4, [x1, x13]
	ldr	q19, [sp, #1056]                // 16-byte Folded Reload
	fmla	v19.4s, v1.4s, v4.s[0]
	str	q19, [sp, #1056]                // 16-byte Folded Spill
	ldr	q19, [sp, #960]                 // 16-byte Folded Reload
	fmla	v19.4s, v0.4s, v4.s[0]
	str	q19, [sp, #960]                 // 16-byte Folded Spill
	ldr	q19, [sp, #976]                 // 16-byte Folded Reload
	fmla	v19.4s, v3.4s, v4.s[0]
	str	q19, [sp, #976]                 // 16-byte Folded Spill
	fmla	v22.4s, v2.4s, v4.s[0]
	ldr	s4, [x0, x13]
	mov	v19.16b, v17.16b
	ldr	q17, [sp, #1072]                // 16-byte Folded Reload
	fmla	v17.4s, v1.4s, v4.s[0]
	str	q17, [sp, #1072]                // 16-byte Folded Spill
	mov	v17.16b, v19.16b
	mov	v19.16b, v24.16b
	mov	v24.16b, v26.16b
	mov	v26.16b, v29.16b
	mov	v29.16b, v8.16b
	mov	v8.16b, v9.16b
	fmla	v13.4s, v0.4s, v4.s[0]
	fmla	v26.4s, v3.4s, v4.s[0]
	fmla	v21.4s, v2.4s, v4.s[0]
	ldr	s4, [x17, x13]
	fmla	v14.4s, v1.4s, v4.s[0]
	fmla	v10.4s, v0.4s, v4.s[0]
	fmla	v25.4s, v3.4s, v4.s[0]
	fmla	v20.4s, v2.4s, v4.s[0]
	ldr	s4, [x6, x13]
	fmla	v15.4s, v1.4s, v4.s[0]
	fmla	v28.4s, v0.4s, v4.s[0]
	fmla	v6.4s, v3.4s, v4.s[0]
	ldr	q0, [sp, #1088]                 // 16-byte Folded Reload
	fmla	v0.4s, v2.4s, v4.s[0]
	str	q0, [sp, #1088]                 // 16-byte Folded Spill
	add	x13, x13, #4
	add	x15, x15, x2
	cmp	x5, x13
	b.ne	.LBB2_210
	b	.LBB2_212
.LBB2_211:                              //   in Loop: Header=BB2_208 Depth=2
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #1088]                 // 16-byte Folded Spill
	movi	v6.2d, #0000000000000000
	movi	v28.2d, #0000000000000000
	movi	v15.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v25.2d, #0000000000000000
	movi	v10.2d, #0000000000000000
	movi	v14.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v26.2d, #0000000000000000
	movi	v13.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #1072]                 // 16-byte Folded Spill
	movi	v22.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	stp	q0, q1, [sp, #960]              // 32-byte Folded Spill
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #1056]                 // 16-byte Folded Spill
	movi	v23.2d, #0000000000000000
	movi	v30.2d, #0000000000000000
	movi	v11.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	str	q0, [sp, #944]                  // 16-byte Folded Spill
	movi	v24.2d, #0000000000000000
	movi	v31.2d, #0000000000000000
	movi	v12.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v8.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v27.2d, #0000000000000000
	movi	v29.2d, #0000000000000000
.LBB2_212:                              //   in Loop: Header=BB2_208 Depth=2
	stp	q25, q24, [sp, #784]            // 32-byte Folded Spill
	mov	v4.16b, v28.16b
	mov	v3.16b, v27.16b
	stp	q18, q22, [sp, #864]            // 32-byte Folded Spill
	mov	v25.16b, v29.16b
	mov	v29.16b, v11.16b
	mov	v11.16b, v13.16b
	mov	v1.16b, v10.16b
	stp	q23, q19, [sp, #816]            // 32-byte Folded Spill
	mov	v23.16b, v8.16b
	mov	v24.16b, v31.16b
	mov	v22.16b, v30.16b
	ldp	q0, q19, [sp, #960]             // 32-byte Folded Reload
	mov	v18.16b, v26.16b
	stp	q14, q16, [sp, #1008]           // 32-byte Folded Spill
	mov	v16.16b, v21.16b
	str	q17, [sp, #1040]                // 16-byte Folded Spill
	mov	v17.16b, v20.16b
	ldr	x13, [sp, #728]                 // 8-byte Folded Reload
	cmp	w13, #1
	str	q21, [sp, #992]                 // 16-byte Folded Spill
	b.lt	.LBB2_215
// %bb.213:                             //   in Loop: Header=BB2_208 Depth=2
	ldr	x1, [sp, #656]                  // 8-byte Folded Reload
	ldr	x17, [sp, #632]                 // 8-byte Folded Reload
	ldr	x16, [x20, #32]
	ldr	x5, [sp, #640]                  // 8-byte Folded Reload
	ldr	x15, [sp, #624]                 // 8-byte Folded Reload
	ldr	x0, [sp, #856]                  // 8-byte Folded Reload
	add	x16, x16, x0, lsl #2
	ldr	x0, [sp, #616]                  // 8-byte Folded Reload
	mov	x3, x2
	ldr	x4, [sp, #584]                  // 8-byte Folded Reload
	ldr	x2, [sp, #576]                  // 8-byte Folded Reload
	ldr	x6, [sp, #568]                  // 8-byte Folded Reload
	ldr	x27, [sp, #848]                 // 8-byte Folded Reload
	mov	v27.16b, v5.16b
	mov	v28.16b, v6.16b
	mov	v13.16b, v15.16b
	mov	v10.16b, v25.16b
	mov	v8.16b, v4.16b
	mov	v9.16b, v3.16b
	mov	v31.16b, v7.16b
	mov	v30.16b, v12.16b
	mov	v26.16b, v0.16b
	mov	v25.16b, v11.16b
	mov	v0.16b, v24.16b
	mov	v24.16b, v1.16b
	mov	v21.16b, v22.16b
	mov	v22.16b, v0.16b
	mov	v20.16b, v19.16b
	mov	v19.16b, v18.16b
	ldp	q18, q0, [sp, #784]             // 32-byte Folded Reload
	ldp	q16, q7, [sp, #816]             // 32-byte Folded Reload
	ldp	q15, q12, [sp, #864]            // 32-byte Folded Reload
	mov	v14.16b, v17.16b
	mov	v17.16b, v0.16b
	ldr	q6, [sp, #1056]                 // 16-byte Folded Reload
	ldr	q11, [sp, #944]                 // 16-byte Folded Reload
.LBB2_214:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_208 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldp	q3, q2, [x16, #-32]
	ldp	q1, q0, [x16]
	ld1r	{ v4.4s }, [x1], #4
	fmla	v10.4s, v3.4s, v4.4s
	fmla	v9.4s, v2.4s, v4.4s
	fmla	v27.4s, v1.4s, v4.4s
	fmla	v7.4s, v0.4s, v4.4s
	ld1r	{ v4.4s }, [x17], #4
	ldr	q5, [sp, #1040]                 // 16-byte Folded Reload
	fmla	v5.4s, v3.4s, v4.4s
	str	q5, [sp, #1040]                 // 16-byte Folded Spill
	fmla	v31.4s, v2.4s, v4.4s
	fmla	v23.4s, v1.4s, v4.4s
	ld1r	{ v5.4s }, [x5], #4
	fmla	v15.4s, v0.4s, v4.4s
	ldr	q4, [sp, #1024]                 // 16-byte Folded Reload
	fmla	v4.4s, v3.4s, v5.4s
	str	q4, [sp, #1024]                 // 16-byte Folded Spill
	fmla	v30.4s, v2.4s, v5.4s
	ld1r	{ v4.4s }, [x15], #4
	fmla	v22.4s, v1.4s, v5.4s
	fmla	v17.4s, v0.4s, v5.4s
	fmla	v11.4s, v3.4s, v4.4s
	fmla	v29.4s, v2.4s, v4.4s
	fmla	v21.4s, v1.4s, v4.4s
	fmla	v16.4s, v0.4s, v4.4s
	ld1r	{ v4.4s }, [x0], #4
	fmla	v6.4s, v3.4s, v4.4s
	str	q6, [sp, #1056]                 // 16-byte Folded Spill
	fmla	v26.4s, v2.4s, v4.4s
	fmla	v20.4s, v1.4s, v4.4s
	ld1r	{ v5.4s }, [x4], #4
	fmla	v12.4s, v0.4s, v4.4s
	ldr	q4, [sp, #1072]                 // 16-byte Folded Reload
	fmla	v4.4s, v3.4s, v5.4s
	str	q4, [sp, #1072]                 // 16-byte Folded Spill
	fmla	v25.4s, v2.4s, v5.4s
	ld1r	{ v4.4s }, [x2], #4
	fmla	v19.4s, v1.4s, v5.4s
	mov	v6.16b, v27.16b
	mov	v27.16b, v28.16b
	mov	v28.16b, v13.16b
	mov	v13.16b, v11.16b
	mov	v11.16b, v15.16b
	mov	v15.16b, v14.16b
	mov	v14.16b, v12.16b
	mov	v12.16b, v7.16b
	ldr	q7, [sp, #992]                  // 16-byte Folded Reload
	fmla	v7.4s, v0.4s, v5.4s
	str	q7, [sp, #992]                  // 16-byte Folded Spill
	ldr	q5, [sp, #1088]                 // 16-byte Folded Reload
	mov	v7.16b, v16.16b
	mov	v16.16b, v17.16b
	mov	v17.16b, v18.16b
	mov	v18.16b, v19.16b
	mov	v19.16b, v20.16b
	mov	v20.16b, v21.16b
	mov	v21.16b, v22.16b
	mov	v22.16b, v23.16b
	mov	v23.16b, v24.16b
	mov	v24.16b, v25.16b
	mov	v25.16b, v26.16b
	mov	v26.16b, v29.16b
	mov	v29.16b, v30.16b
	mov	v30.16b, v31.16b
	mov	v31.16b, v8.16b
	mov	v8.16b, v9.16b
	mov	v9.16b, v10.16b
	ldr	q10, [sp, #1008]                // 16-byte Folded Reload
	fmla	v10.4s, v3.4s, v4.4s
	str	q10, [sp, #1008]                // 16-byte Folded Spill
	mov	v10.16b, v9.16b
	mov	v9.16b, v8.16b
	mov	v8.16b, v31.16b
	mov	v31.16b, v30.16b
	mov	v30.16b, v29.16b
	mov	v29.16b, v26.16b
	mov	v26.16b, v25.16b
	mov	v25.16b, v24.16b
	mov	v24.16b, v23.16b
	mov	v23.16b, v22.16b
	mov	v22.16b, v21.16b
	mov	v21.16b, v20.16b
	mov	v20.16b, v19.16b
	mov	v19.16b, v18.16b
	mov	v18.16b, v17.16b
	mov	v17.16b, v16.16b
	mov	v16.16b, v7.16b
	mov	v7.16b, v12.16b
	mov	v12.16b, v14.16b
	mov	v14.16b, v15.16b
	mov	v15.16b, v11.16b
	mov	v11.16b, v13.16b
	mov	v13.16b, v28.16b
	mov	v28.16b, v27.16b
	mov	v27.16b, v6.16b
	ldr	q6, [sp, #1056]                 // 16-byte Folded Reload
	fmla	v24.4s, v2.4s, v4.4s
	fmla	v18.4s, v1.4s, v4.4s
	fmla	v14.4s, v0.4s, v4.4s
	ld1r	{ v4.4s }, [x6], #4
	fmla	v13.4s, v3.4s, v4.4s
	fmla	v8.4s, v2.4s, v4.4s
	fmla	v28.4s, v1.4s, v4.4s
	fmla	v5.4s, v0.4s, v4.4s
	str	q5, [sp, #1088]                 // 16-byte Folded Spill
	subs	x13, x13, #1
	add	x16, x16, x3
	b.ne	.LBB2_214
	b	.LBB2_216
.LBB2_215:                              //   in Loop: Header=BB2_208 Depth=2
	mov	x3, x2
	ldr	x27, [sp, #848]                 // 8-byte Folded Reload
	mov	v27.16b, v5.16b
	mov	v28.16b, v6.16b
	mov	v13.16b, v15.16b
	mov	v10.16b, v25.16b
	mov	v8.16b, v4.16b
	mov	v9.16b, v3.16b
	mov	v31.16b, v7.16b
	mov	v30.16b, v12.16b
	mov	v26.16b, v0.16b
	mov	v25.16b, v11.16b
	mov	v0.16b, v24.16b
	mov	v24.16b, v1.16b
	mov	v21.16b, v22.16b
	mov	v22.16b, v0.16b
	mov	v20.16b, v19.16b
	mov	v19.16b, v18.16b
	ldp	q18, q0, [sp, #784]             // 32-byte Folded Reload
	ldp	q16, q7, [sp, #816]             // 32-byte Folded Reload
	ldp	q15, q12, [sp, #864]            // 32-byte Folded Reload
	mov	v14.16b, v17.16b
	mov	v17.16b, v0.16b
	ldr	q6, [sp, #1056]                 // 16-byte Folded Reload
	ldr	q11, [sp, #944]                 // 16-byte Folded Reload
.LBB2_216:                              //   in Loop: Header=BB2_208 Depth=2
	str	q14, [sp, #1056]                // 16-byte Folded Spill
	stp	q15, q12, [sp, #864]            // 32-byte Folded Spill
	mov	v5.16b, v6.16b
	mov	v3.16b, v13.16b
	mov	v4.16b, v28.16b
	mov	v2.16b, v27.16b
	mov	x13, xzr
	mov	x15, x14
	mov	x2, x3
	mov	w1, #16384
	mov	w3, #20480
	mov	w4, #24576
	mov	w5, #28672
	ldr	x6, [sp, #688]                  // 8-byte Folded Reload
	mov	v27.16b, v29.16b
	mov	v28.16b, v30.16b
	mov	v29.16b, v31.16b
	mov	v30.16b, v9.16b
	mov	v31.16b, v8.16b
	mov	v14.16b, v10.16b
	ldp	q6, q8, [sp, #992]              // 32-byte Folded Reload
	ldr	q15, [sp, #1072]                // 16-byte Folded Reload
	mov	v13.16b, v11.16b
	ldr	q12, [sp, #1024]                // 16-byte Folded Reload
	ldr	q11, [sp, #1040]                // 16-byte Folded Reload
	b	.LBB2_220
.LBB2_217:                              //   in Loop: Header=BB2_220 Depth=3
	str	q3, [sp, #1488]
	and	x16, x13, #0x3
	add	x17, sp, #1488
	bfi	x17, x16, #2, #2
	ldr	s0, [x17]
	ldr	s1, [x22]
	fmul	s0, s0, s1
.LBB2_218:                              //   in Loop: Header=BB2_220 Depth=3
	str	s0, [x15, x5]
.LBB2_219:                              //   in Loop: Header=BB2_220 Depth=3
	add	x13, x13, #1
	add	x15, x15, #4
	cmp	x13, #4
	b.eq	.LBB2_244
.LBB2_220:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_208 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	add	x16, x7, x13
	cmp	x16, x21
	b.ge	.LBB2_219
// %bb.221:                             //   in Loop: Header=BB2_220 Depth=3
	cmp	x16, x10
	b.ge	.LBB2_223
// %bb.222:                             //   in Loop: Header=BB2_220 Depth=3
	str	q14, [sp, #1600]
	and	x17, x13, #0x3
	add	x0, sp, #1600
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_224
.LBB2_223:                              //   in Loop: Header=BB2_220 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_224:                              //   in Loop: Header=BB2_220 Depth=3
	str	s0, [x15]
	cmp	x16, x8
	b.ge	.LBB2_226
// %bb.225:                             //   in Loop: Header=BB2_220 Depth=3
	str	q11, [sp, #1584]
	and	x17, x13, #0x3
	add	x0, sp, #1584
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_227
.LBB2_226:                              //   in Loop: Header=BB2_220 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_227:                              //   in Loop: Header=BB2_220 Depth=3
	str	s0, [x15, #4096]
	cmp	x16, x9
	b.ge	.LBB2_229
// %bb.228:                             //   in Loop: Header=BB2_220 Depth=3
	str	q12, [sp, #1568]
	and	x17, x13, #0x3
	add	x0, sp, #1568
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_230
.LBB2_229:                              //   in Loop: Header=BB2_220 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_230:                              //   in Loop: Header=BB2_220 Depth=3
	str	s0, [x15, #8192]
	cmp	x16, x30
	b.ge	.LBB2_232
// %bb.231:                             //   in Loop: Header=BB2_220 Depth=3
	str	q13, [sp, #1552]
	and	x17, x13, #0x3
	add	x0, sp, #1552
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_233
.LBB2_232:                              //   in Loop: Header=BB2_220 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_233:                              //   in Loop: Header=BB2_220 Depth=3
	str	s0, [x15, #12288]
	cmp	x16, x10
	b.ge	.LBB2_235
// %bb.234:                             //   in Loop: Header=BB2_220 Depth=3
	str	q5, [sp, #1536]
	and	x17, x13, #0x3
	add	x0, sp, #1536
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_236
.LBB2_235:                              //   in Loop: Header=BB2_220 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_236:                              //   in Loop: Header=BB2_220 Depth=3
	str	s0, [x15, x1]
	cmp	x16, x8
	b.ge	.LBB2_238
// %bb.237:                             //   in Loop: Header=BB2_220 Depth=3
	str	q15, [sp, #1520]
	and	x17, x13, #0x3
	add	x0, sp, #1520
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_239
.LBB2_238:                              //   in Loop: Header=BB2_220 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_239:                              //   in Loop: Header=BB2_220 Depth=3
	str	s0, [x15, x3]
	cmp	x16, x9
	b.ge	.LBB2_241
// %bb.240:                             //   in Loop: Header=BB2_220 Depth=3
	str	q8, [sp, #1504]
	and	x17, x13, #0x3
	add	x0, sp, #1504
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_242
.LBB2_241:                              //   in Loop: Header=BB2_220 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_242:                              //   in Loop: Header=BB2_220 Depth=3
	str	s0, [x15, x4]
	cmp	x16, x30
	b.lt	.LBB2_217
// %bb.243:                             //   in Loop: Header=BB2_220 Depth=3
	mov	w16, #-8388608
	fmov	s0, w16
	b	.LBB2_218
.LBB2_244:                              //   in Loop: Header=BB2_208 Depth=2
	mov	x13, xzr
	mov	w15, #16400
	ldr	x3, [sp, #712]                  // 8-byte Folded Reload
	ldr	x4, [sp, #704]                  // 8-byte Folded Reload
	ldr	x5, [sp, #696]                  // 8-byte Folded Reload
	ldr	q3, [sp, #864]                  // 16-byte Folded Reload
	b	.LBB2_248
.LBB2_245:                              //   in Loop: Header=BB2_248 Depth=3
	str	q31, [sp, #1360]
	and	x16, x13, #0x3
	add	x17, sp, #1360
	bfi	x17, x16, #2, #2
	ldr	s0, [x17]
	ldr	s1, [x22]
	fmul	s0, s0, s1
.LBB2_246:                              //   in Loop: Header=BB2_248 Depth=3
	add	x16, x14, x15
	str	s0, [x16, #12288]
.LBB2_247:                              //   in Loop: Header=BB2_248 Depth=3
	add	x13, x13, #1
	add	x15, x15, #4
	cmp	x13, #4
	b.eq	.LBB2_272
.LBB2_248:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_208 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	add	x16, x7, x13
	add	x16, x16, #4
	cmp	x16, x21
	b.ge	.LBB2_247
// %bb.249:                             //   in Loop: Header=BB2_248 Depth=3
	cmp	x16, x10
	b.ge	.LBB2_251
// %bb.250:                             //   in Loop: Header=BB2_248 Depth=3
	str	q30, [sp, #1472]
	and	x17, x13, #0x3
	add	x0, sp, #1472
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_252
.LBB2_251:                              //   in Loop: Header=BB2_248 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_252:                              //   in Loop: Header=BB2_248 Depth=3
	add	x17, x14, x13, lsl #2
	str	s0, [x17, #16]
	cmp	x16, x8
	b.ge	.LBB2_254
// %bb.253:                             //   in Loop: Header=BB2_248 Depth=3
	str	q29, [sp, #1456]
	and	x17, x13, #0x3
	add	x0, sp, #1456
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_255
.LBB2_254:                              //   in Loop: Header=BB2_248 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_255:                              //   in Loop: Header=BB2_248 Depth=3
	str	s0, [x11, x13, lsl #2]
	cmp	x16, x9
	b.ge	.LBB2_257
// %bb.256:                             //   in Loop: Header=BB2_248 Depth=3
	str	q28, [sp, #1440]
	and	x17, x13, #0x3
	add	x0, sp, #1440
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_258
.LBB2_257:                              //   in Loop: Header=BB2_248 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_258:                              //   in Loop: Header=BB2_248 Depth=3
	str	s0, [x19, x13, lsl #2]
	cmp	x16, x30
	b.ge	.LBB2_260
// %bb.259:                             //   in Loop: Header=BB2_248 Depth=3
	str	q27, [sp, #1424]
	and	x17, x13, #0x3
	add	x0, sp, #1424
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_261
.LBB2_260:                              //   in Loop: Header=BB2_248 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_261:                              //   in Loop: Header=BB2_248 Depth=3
	str	s0, [x24, x13, lsl #2]
	cmp	x16, x10
	b.ge	.LBB2_263
// %bb.262:                             //   in Loop: Header=BB2_248 Depth=3
	str	q26, [sp, #1408]
	and	x17, x13, #0x3
	add	x0, sp, #1408
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_264
.LBB2_263:                              //   in Loop: Header=BB2_248 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_264:                              //   in Loop: Header=BB2_248 Depth=3
	str	s0, [x14, x15]
	cmp	x16, x8
	b.ge	.LBB2_266
// %bb.265:                             //   in Loop: Header=BB2_248 Depth=3
	str	q25, [sp, #1392]
	and	x17, x13, #0x3
	add	x0, sp, #1392
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_267
.LBB2_266:                              //   in Loop: Header=BB2_248 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_267:                              //   in Loop: Header=BB2_248 Depth=3
	add	x17, x14, x15
	str	s0, [x17, #4096]
	cmp	x16, x9
	b.ge	.LBB2_269
// %bb.268:                             //   in Loop: Header=BB2_248 Depth=3
	str	q24, [sp, #1376]
	and	x0, x13, #0x3
	add	x1, sp, #1376
	bfi	x1, x0, #2, #2
	ldr	s0, [x1]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_270
.LBB2_269:                              //   in Loop: Header=BB2_248 Depth=3
	mov	w0, #-8388608
	fmov	s0, w0
.LBB2_270:                              //   in Loop: Header=BB2_248 Depth=3
	str	s0, [x17, #8192]
	cmp	x16, x30
	b.lt	.LBB2_245
// %bb.271:                             //   in Loop: Header=BB2_248 Depth=3
	mov	w16, #-8388608
	fmov	s0, w16
	b	.LBB2_246
.LBB2_272:                              //   in Loop: Header=BB2_208 Depth=2
	mov	x13, xzr
	mov	w15, #16416
	ldr	q29, [sp, #736]                 // 16-byte Folded Reload
	mvni	v27.4s, #127, msl #16
	movi	v28.4s, #63, lsl #24
	movi	v30.4s, #191, lsl #24
	movi	v31.4s, #67, lsl #24
	b	.LBB2_276
.LBB2_273:                              //   in Loop: Header=BB2_276 Depth=3
	str	q4, [sp, #1232]
	and	x16, x13, #0x3
	add	x17, sp, #1232
	bfi	x17, x16, #2, #2
	ldr	s0, [x17]
	ldr	s1, [x22]
	fmul	s0, s0, s1
.LBB2_274:                              //   in Loop: Header=BB2_276 Depth=3
	add	x16, x14, x15
	str	s0, [x16, #12288]
.LBB2_275:                              //   in Loop: Header=BB2_276 Depth=3
	add	x13, x13, #1
	add	x15, x15, #4
	cmp	x13, #4
	b.eq	.LBB2_300
.LBB2_276:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_208 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	add	x16, x12, x13
	cmp	x16, x21
	b.ge	.LBB2_275
// %bb.277:                             //   in Loop: Header=BB2_276 Depth=3
	cmp	x16, x10
	b.ge	.LBB2_279
// %bb.278:                             //   in Loop: Header=BB2_276 Depth=3
	str	q2, [sp, #1344]
	and	x17, x13, #0x3
	add	x0, sp, #1344
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_280
.LBB2_279:                              //   in Loop: Header=BB2_276 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_280:                              //   in Loop: Header=BB2_276 Depth=3
	add	x17, x14, x13, lsl #2
	str	s0, [x17, #32]
	cmp	x16, x8
	b.ge	.LBB2_282
// %bb.281:                             //   in Loop: Header=BB2_276 Depth=3
	str	q23, [sp, #1328]
	and	x17, x13, #0x3
	add	x0, sp, #1328
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_283
.LBB2_282:                              //   in Loop: Header=BB2_276 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_283:                              //   in Loop: Header=BB2_276 Depth=3
	str	s0, [x28, x13, lsl #2]
	cmp	x16, x9
	b.ge	.LBB2_285
// %bb.284:                             //   in Loop: Header=BB2_276 Depth=3
	str	q22, [sp, #1312]
	and	x17, x13, #0x3
	add	x0, sp, #1312
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_286
.LBB2_285:                              //   in Loop: Header=BB2_276 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_286:                              //   in Loop: Header=BB2_276 Depth=3
	ldr	x17, [sp, #904]                 // 8-byte Folded Reload
	str	s0, [x17, x13, lsl #2]
	cmp	x16, x30
	b.ge	.LBB2_288
// %bb.287:                             //   in Loop: Header=BB2_276 Depth=3
	str	q21, [sp, #1296]
	and	x17, x13, #0x3
	add	x0, sp, #1296
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_289
.LBB2_288:                              //   in Loop: Header=BB2_276 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_289:                              //   in Loop: Header=BB2_276 Depth=3
	ldr	x17, [sp, #912]                 // 8-byte Folded Reload
	str	s0, [x17, x13, lsl #2]
	cmp	x16, x10
	b.ge	.LBB2_291
// %bb.290:                             //   in Loop: Header=BB2_276 Depth=3
	str	q20, [sp, #1280]
	and	x17, x13, #0x3
	add	x0, sp, #1280
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_292
.LBB2_291:                              //   in Loop: Header=BB2_276 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_292:                              //   in Loop: Header=BB2_276 Depth=3
	str	s0, [x14, x15]
	cmp	x16, x8
	b.ge	.LBB2_294
// %bb.293:                             //   in Loop: Header=BB2_276 Depth=3
	str	q19, [sp, #1264]
	and	x17, x13, #0x3
	add	x0, sp, #1264
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_295
.LBB2_294:                              //   in Loop: Header=BB2_276 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_295:                              //   in Loop: Header=BB2_276 Depth=3
	add	x17, x14, x15
	str	s0, [x17, #4096]
	cmp	x16, x9
	b.ge	.LBB2_297
// %bb.296:                             //   in Loop: Header=BB2_276 Depth=3
	str	q18, [sp, #1248]
	and	x0, x13, #0x3
	add	x1, sp, #1248
	bfi	x1, x0, #2, #2
	ldr	s0, [x1]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_298
.LBB2_297:                              //   in Loop: Header=BB2_276 Depth=3
	mov	w0, #-8388608
	fmov	s0, w0
.LBB2_298:                              //   in Loop: Header=BB2_276 Depth=3
	str	s0, [x17, #8192]
	cmp	x16, x30
	b.lt	.LBB2_273
// %bb.299:                             //   in Loop: Header=BB2_276 Depth=3
	mov	w16, #-8388608
	fmov	s0, w16
	b	.LBB2_274
.LBB2_300:                              //   in Loop: Header=BB2_208 Depth=2
	mov	x13, xzr
	mov	w15, #16432
	ldr	q2, [sp, #880]                  // 16-byte Folded Reload
	ldr	q4, [sp, #1056]                 // 16-byte Folded Reload
	b	.LBB2_304
.LBB2_301:                              //   in Loop: Header=BB2_304 Depth=3
	ldr	q0, [sp, #1088]                 // 16-byte Folded Reload
	str	q0, [sp, #1104]
	and	x16, x13, #0x3
	add	x17, sp, #1104
	bfi	x17, x16, #2, #2
	ldr	s0, [x17]
	ldr	s1, [x22]
	fmul	s0, s0, s1
.LBB2_302:                              //   in Loop: Header=BB2_304 Depth=3
	add	x16, x14, x15
	str	s0, [x16, #12288]
.LBB2_303:                              //   in Loop: Header=BB2_304 Depth=3
	add	x13, x13, #1
	add	x15, x15, #4
	cmp	x13, #4
	b.eq	.LBB2_207
.LBB2_304:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_208 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	add	x16, x7, x13
	add	x16, x16, #12
	cmp	x16, x21
	b.ge	.LBB2_303
// %bb.305:                             //   in Loop: Header=BB2_304 Depth=3
	cmp	x16, x10
	b.ge	.LBB2_307
// %bb.306:                             //   in Loop: Header=BB2_304 Depth=3
	str	q7, [sp, #1216]
	and	x17, x13, #0x3
	add	x0, sp, #1216
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_308
.LBB2_307:                              //   in Loop: Header=BB2_304 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_308:                              //   in Loop: Header=BB2_304 Depth=3
	add	x17, x14, x13, lsl #2
	str	s0, [x17, #48]
	cmp	x16, x8
	b.ge	.LBB2_310
// %bb.309:                             //   in Loop: Header=BB2_304 Depth=3
	str	q3, [sp, #1200]
	and	x17, x13, #0x3
	add	x0, sp, #1200
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_311
.LBB2_310:                              //   in Loop: Header=BB2_304 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_311:                              //   in Loop: Header=BB2_304 Depth=3
	ldr	x17, [sp, #920]                 // 8-byte Folded Reload
	str	s0, [x17, x13, lsl #2]
	cmp	x16, x9
	b.ge	.LBB2_313
// %bb.312:                             //   in Loop: Header=BB2_304 Depth=3
	str	q17, [sp, #1184]
	and	x17, x13, #0x3
	add	x0, sp, #1184
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_314
.LBB2_313:                              //   in Loop: Header=BB2_304 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_314:                              //   in Loop: Header=BB2_304 Depth=3
	str	s0, [x27, x13, lsl #2]
	cmp	x16, x30
	b.ge	.LBB2_316
// %bb.315:                             //   in Loop: Header=BB2_304 Depth=3
	str	q16, [sp, #1168]
	and	x17, x13, #0x3
	add	x0, sp, #1168
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_317
.LBB2_316:                              //   in Loop: Header=BB2_304 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_317:                              //   in Loop: Header=BB2_304 Depth=3
	ldr	x17, [sp, #928]                 // 8-byte Folded Reload
	str	s0, [x17, x13, lsl #2]
	cmp	x16, x10
	b.ge	.LBB2_319
// %bb.318:                             //   in Loop: Header=BB2_304 Depth=3
	str	q2, [sp, #1152]
	and	x17, x13, #0x3
	add	x0, sp, #1152
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_320
.LBB2_319:                              //   in Loop: Header=BB2_304 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_320:                              //   in Loop: Header=BB2_304 Depth=3
	str	s0, [x14, x15]
	cmp	x16, x8
	b.ge	.LBB2_322
// %bb.321:                             //   in Loop: Header=BB2_304 Depth=3
	str	q6, [sp, #1136]
	and	x17, x13, #0x3
	add	x0, sp, #1136
	bfi	x0, x17, #2, #2
	ldr	s0, [x0]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_323
.LBB2_322:                              //   in Loop: Header=BB2_304 Depth=3
	mov	w17, #-8388608
	fmov	s0, w17
.LBB2_323:                              //   in Loop: Header=BB2_304 Depth=3
	add	x17, x14, x15
	str	s0, [x17, #4096]
	cmp	x16, x9
	b.ge	.LBB2_325
// %bb.324:                             //   in Loop: Header=BB2_304 Depth=3
	str	q4, [sp, #1120]
	and	x0, x13, #0x3
	add	x1, sp, #1120
	bfi	x1, x0, #2, #2
	ldr	s0, [x1]
	ldr	s1, [x22]
	fmul	s0, s0, s1
	b	.LBB2_326
.LBB2_325:                              //   in Loop: Header=BB2_304 Depth=3
	mov	w0, #-8388608
	fmov	s0, w0
.LBB2_326:                              //   in Loop: Header=BB2_304 Depth=3
	str	s0, [x17, #8192]
	cmp	x16, x30
	b.lt	.LBB2_301
// %bb.327:                             //   in Loop: Header=BB2_304 Depth=3
	mov	w16, #-8388608
	fmov	s0, w16
	b	.LBB2_302
.LBB2_328:                              //   in Loop: Header=BB2_6 Depth=1
	ldp	x16, x8, [sp, #392]             // 16-byte Folded Reload
	cmp	w8, w26
	add	x17, sp, #1624
	ldr	x0, [sp, #520]                  // 8-byte Folded Reload
	ldr	x1, [sp, #512]                  // 8-byte Folded Reload
	ldp	x3, x2, [sp, #208]              // 16-byte Folded Reload
	ldr	x5, [sp, #200]                  // 8-byte Folded Reload
	ldp	x4, x6, [sp, #472]              // 16-byte Folded Reload
	ldr	x7, [sp, #176]                  // 8-byte Folded Reload
	mov	w15, #-8388608
	mov	w19, #2139095040
	mov	w24, #3472
	movk	w24, #14625, lsl #16
	b.ge	.LBB2_341
// %bb.329:                             //   in Loop: Header=BB2_6 Depth=1
	sxtw	x8, w8
	sub	x9, x21, x8
	cmp	x9, #8
	b.lo	.LBB2_339
// %bb.330:                             //   in Loop: Header=BB2_6 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_332
// %bb.331:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	b	.LBB2_334
.LBB2_332:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #232]                 // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_333:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14]
	stp	q27, q27, [x14, #32]
	stp	q27, q27, [x14, #-64]
	add	x12, x12, #32
	subs	x13, x13, #4
	stp	q27, q27, [x14, #-32]
	add	x14, x14, #128
	b.ne	.LBB2_333
.LBB2_334:                              //   in Loop: Header=BB2_6 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_337
// %bb.335:                             //   in Loop: Header=BB2_6 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #280]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_336:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_336
.LBB2_337:                              //   in Loop: Header=BB2_6 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_341
// %bb.338:                             //   in Loop: Header=BB2_6 Depth=1
	add	x8, x10, x8
.LBB2_339:                              //   in Loop: Header=BB2_6 Depth=1
	sub	x9, x21, x8
	add	x8, x17, x8, lsl #2
.LBB2_340:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_340
.LBB2_341:                              //   in Loop: Header=BB2_6 Depth=1
	cmp	w16, w26
	b.ge	.LBB2_354
// %bb.342:                             //   in Loop: Header=BB2_6 Depth=1
	sxtw	x8, w16
	sub	x9, x21, x8
	cmp	x9, #8
	b.lo	.LBB2_352
// %bb.343:                             //   in Loop: Header=BB2_6 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_345
// %bb.344:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	b	.LBB2_347
.LBB2_345:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #256]                 // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_346:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_346
.LBB2_347:                              //   in Loop: Header=BB2_6 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_350
// %bb.348:                             //   in Loop: Header=BB2_6 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #320]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_349:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_349
.LBB2_350:                              //   in Loop: Header=BB2_6 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_354
// %bb.351:                             //   in Loop: Header=BB2_6 Depth=1
	add	x8, x10, x8
.LBB2_352:                              //   in Loop: Header=BB2_6 Depth=1
	sub	x9, x21, x8
	ldr	x10, [sp, #504]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_353:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_353
.LBB2_354:                              //   in Loop: Header=BB2_6 Depth=1
	cmp	w4, w26
	ldr	x4, [sp, #760]                  // 8-byte Folded Reload
	mov	w27, #35379
	movk	w27, #15023, lsl #16
	mov	w28, #38510
	movk	w28, #15389, lsl #16
	mov	w30, #22428
	movk	w30, #15715, lsl #16
	b.ge	.LBB2_367
// %bb.355:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x8, [sp, #472]                  // 8-byte Folded Reload
	sxtw	x8, w8
	sub	x9, x21, x8
	cmp	x9, #8
	b.lo	.LBB2_365
// %bb.356:                             //   in Loop: Header=BB2_6 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_358
// %bb.357:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	b	.LBB2_360
.LBB2_358:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #248]                 // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_359:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_359
.LBB2_360:                              //   in Loop: Header=BB2_6 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_363
// %bb.361:                             //   in Loop: Header=BB2_6 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #312]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_362:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_362
.LBB2_363:                              //   in Loop: Header=BB2_6 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_367
// %bb.364:                             //   in Loop: Header=BB2_6 Depth=1
	add	x8, x10, x8
.LBB2_365:                              //   in Loop: Header=BB2_6 Depth=1
	sub	x9, x21, x8
	ldr	x10, [sp, #496]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_366:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_366
.LBB2_367:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x8, [sp, #464]                  // 8-byte Folded Reload
	cmp	w8, w26
	b.ge	.LBB2_380
// %bb.368:                             //   in Loop: Header=BB2_6 Depth=1
	ldr	x8, [sp, #464]                  // 8-byte Folded Reload
	sxtw	x8, w8
	sub	x9, x21, x8
	cmp	x9, #8
	b.lo	.LBB2_378
// %bb.369:                             //   in Loop: Header=BB2_6 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_371
// %bb.370:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	b	.LBB2_373
.LBB2_371:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #240]                 // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_372:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_372
.LBB2_373:                              //   in Loop: Header=BB2_6 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_376
// %bb.374:                             //   in Loop: Header=BB2_6 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #304]                 // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_375:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_375
.LBB2_376:                              //   in Loop: Header=BB2_6 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_380
// %bb.377:                             //   in Loop: Header=BB2_6 Depth=1
	add	x8, x10, x8
.LBB2_378:                              //   in Loop: Header=BB2_6 Depth=1
	sub	x9, x21, x8
	ldr	x10, [sp, #488]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_379:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_379
.LBB2_380:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x8, [sp, #400]                  // 8-byte Folded Reload
	cmp	w8, w26
	b.ge	.LBB2_393
// %bb.381:                             //   in Loop: Header=BB2_6 Depth=1
                                        // kill: def $w8 killed $w8 killed $x8 def $x8
	sxtw	x8, w8
	sub	x9, x21, x8
	cmp	x9, #8
	b.lo	.LBB2_391
// %bb.382:                             //   in Loop: Header=BB2_6 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_384
// %bb.383:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	b	.LBB2_386
.LBB2_384:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #48]                  // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_385:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_385
.LBB2_386:                              //   in Loop: Header=BB2_6 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_389
// %bb.387:                             //   in Loop: Header=BB2_6 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #80]                  // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_388:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_388
.LBB2_389:                              //   in Loop: Header=BB2_6 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_393
// %bb.390:                             //   in Loop: Header=BB2_6 Depth=1
	add	x8, x10, x8
.LBB2_391:                              //   in Loop: Header=BB2_6 Depth=1
	sub	x9, x21, x8
	ldr	x10, [sp, #168]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_392:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_392
.LBB2_393:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x8, [sp, #392]                  // 8-byte Folded Reload
	cmp	w8, w26
	b.ge	.LBB2_406
// %bb.394:                             //   in Loop: Header=BB2_6 Depth=1
                                        // kill: def $w8 killed $w8 killed $x8 def $x8
	sxtw	x8, w8
	sub	x9, x21, x8
	cmp	x9, #8
	b.lo	.LBB2_404
// %bb.395:                             //   in Loop: Header=BB2_6 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_397
// %bb.396:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	b	.LBB2_399
.LBB2_397:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #40]                  // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_398:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_398
.LBB2_399:                              //   in Loop: Header=BB2_6 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_402
// %bb.400:                             //   in Loop: Header=BB2_6 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #72]                  // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_401:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_401
.LBB2_402:                              //   in Loop: Header=BB2_6 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_406
// %bb.403:                             //   in Loop: Header=BB2_6 Depth=1
	add	x8, x10, x8
.LBB2_404:                              //   in Loop: Header=BB2_6 Depth=1
	sub	x9, x21, x8
	ldr	x10, [sp, #160]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_405:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_405
.LBB2_406:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x8, [sp, #472]                  // 8-byte Folded Reload
	cmp	w8, w26
	b.ge	.LBB2_419
// %bb.407:                             //   in Loop: Header=BB2_6 Depth=1
                                        // kill: def $w8 killed $w8 killed $x8 def $x8
	sxtw	x8, w8
	sub	x9, x21, x8
	cmp	x9, #8
	b.lo	.LBB2_417
// %bb.408:                             //   in Loop: Header=BB2_6 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_410
// %bb.409:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	b	.LBB2_412
.LBB2_410:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #32]                  // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_411:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_411
.LBB2_412:                              //   in Loop: Header=BB2_6 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_415
// %bb.413:                             //   in Loop: Header=BB2_6 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #64]                  // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_414:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_414
.LBB2_415:                              //   in Loop: Header=BB2_6 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_419
// %bb.416:                             //   in Loop: Header=BB2_6 Depth=1
	add	x8, x10, x8
.LBB2_417:                              //   in Loop: Header=BB2_6 Depth=1
	sub	x9, x21, x8
	ldr	x10, [sp, #152]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_418:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_418
.LBB2_419:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	x8, [sp, #464]                  // 8-byte Folded Reload
	cmp	w8, w26
	b.ge	.LBB2_432
// %bb.420:                             //   in Loop: Header=BB2_6 Depth=1
                                        // kill: def $w8 killed $w8 killed $x8 def $x8
	sxtw	x8, w8
	sub	x9, x21, x8
	cmp	x9, #8
	b.lo	.LBB2_430
// %bb.421:                             //   in Loop: Header=BB2_6 Depth=1
	and	x10, x9, #0xfffffffffffffff8
	sub	x12, x10, #8
	lsr	x11, x12, #3
	add	x11, x11, #1
	cmp	x12, #24
	b.hs	.LBB2_423
// %bb.422:                             //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	b	.LBB2_425
.LBB2_423:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x12, xzr
	and	x13, x11, #0x3ffffffffffffffc
	ldr	x14, [sp, #24]                  // 8-byte Folded Reload
	add	x14, x14, x8, lsl #2
.LBB2_424:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x14, #-112]
	stp	q27, q27, [x14, #-80]
	stp	q27, q27, [x14, #-48]
	stp	q27, q27, [x14, #-16]
	add	x12, x12, #32
	subs	x13, x13, #4
	add	x14, x14, #128
	b.ne	.LBB2_424
.LBB2_425:                              //   in Loop: Header=BB2_6 Depth=1
	and	x11, x11, #0x3
	cbz	x11, .LBB2_428
// %bb.426:                             //   in Loop: Header=BB2_6 Depth=1
	add	x12, x12, x8
	ldr	x13, [sp, #56]                  // 8-byte Folded Reload
	add	x12, x13, x12, lsl #2
.LBB2_427:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	stp	q27, q27, [x12, #-16]
	add	x12, x12, #32
	subs	x11, x11, #1
	b.ne	.LBB2_427
.LBB2_428:                              //   in Loop: Header=BB2_6 Depth=1
	cmp	x9, x10
	b.eq	.LBB2_432
// %bb.429:                             //   in Loop: Header=BB2_6 Depth=1
	add	x8, x10, x8
.LBB2_430:                              //   in Loop: Header=BB2_6 Depth=1
	sub	x9, x21, x8
	ldr	x10, [sp, #144]                 // 8-byte Folded Reload
	add	x8, x10, x8, lsl #2
.LBB2_431:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	subs	x9, x9, #1
	str	w15, [x8], #4
	b.ne	.LBB2_431
.LBB2_432:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x8, xzr
	mov	w11, #1
	b	.LBB2_434
.LBB2_433:                              //   in Loop: Header=BB2_434 Depth=2
	mov	w11, wzr
	mov	w8, #1
	tbz	w9, #0, .LBB2_3
.LBB2_434:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB2_436 Depth 3
                                        //         Child Loop BB2_441 Depth 4
                                        //         Child Loop BB2_444 Depth 4
                                        //         Child Loop BB2_448 Depth 4
                                        //         Child Loop BB2_451 Depth 4
                                        //         Child Loop BB2_457 Depth 4
                                        //         Child Loop BB2_461 Depth 4
	mov	x10, xzr
	mov	w9, w11
	lsl	x13, x8, #14
	add	x11, x6, x13
	add	x12, x17, x13
	add	x13, x7, x13
	b	.LBB2_436
.LBB2_435:                              //   in Loop: Header=BB2_436 Depth=3
	add	x10, x10, #1
	add	x11, x11, #1, lsl #12           // =4096
	add	x12, x12, #1, lsl #12           // =4096
	add	x13, x13, #1, lsl #12           // =4096
	cmp	x10, #4
	b.eq	.LBB2_433
.LBB2_436:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_434 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_441 Depth 4
                                        //         Child Loop BB2_444 Depth 4
                                        //         Child Loop BB2_448 Depth 4
                                        //         Child Loop BB2_451 Depth 4
                                        //         Child Loop BB2_457 Depth 4
                                        //         Child Loop BB2_461 Depth 4
	cmp	w26, #1
	b.lt	.LBB2_439
// %bb.437:                             //   in Loop: Header=BB2_436 Depth=3
	cmp	x3, #3
	b.hs	.LBB2_440
// %bb.438:                             //   in Loop: Header=BB2_436 Depth=3
	mov	x14, xzr
	mov	w15, #-8388608
	fmov	s0, w15
	cbnz	x4, .LBB2_443
	b	.LBB2_445
.LBB2_439:                              //   in Loop: Header=BB2_436 Depth=3
	mov	w14, #-8388608
	fmov	s0, w14
	b	.LBB2_445
.LBB2_440:                              //   in Loop: Header=BB2_436 Depth=3
	mov	x14, xzr
	mov	w15, #-8388608
	fmov	s0, w15
	mov	x15, x11
.LBB2_441:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_434 Depth=2
                                        //       Parent Loop BB2_436 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	s1, s2, [x15, #-8]
	fcmp	s0, s1
	fcsel	s0, s1, s0, mi
	fcmp	s0, s2
	fcsel	s0, s2, s0, mi
	ldp	s1, s2, [x15], #16
	fcmp	s0, s1
	fcsel	s0, s1, s0, mi
	fcmp	s0, s2
	fcsel	s0, s2, s0, mi
	sub	x14, x14, #4
	cmp	x25, x14
	b.ne	.LBB2_441
// %bb.442:                             //   in Loop: Header=BB2_436 Depth=3
	neg	x14, x14
	cbz	x4, .LBB2_445
.LBB2_443:                              //   in Loop: Header=BB2_436 Depth=3
	add	x14, x12, x14, lsl #2
	mov	x15, x4
.LBB2_444:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_434 Depth=2
                                        //       Parent Loop BB2_436 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	s1, [x14], #4
	fcmp	s0, s1
	fcsel	s0, s1, s0, mi
	subs	x15, x15, #1
	b.ne	.LBB2_444
.LBB2_445:                              //   in Loop: Header=BB2_436 Depth=3
	dup	v2.4s, w19
	dup	v3.4s, w24
	dup	v4.4s, w27
	dup	v5.4s, w28
	dup	v6.4s, w30
	mov	w14, #65004
	movk	w14, #15989, lsl #16
	dup	v7.4s, w14
	mov	w14, #29208
	movk	w14, #16177, lsl #16
	dup	v16.4s, w14
	mov	w14, #-1021968384
	dup	v17.4s, w14
	cmp	w26, #4
	mov	w14, #2143289344
	dup	v18.4s, w14
	b.ge	.LBB2_447
// %bb.446:                             //   in Loop: Header=BB2_436 Depth=3
	mov	w15, wzr
	movi	d1, #0000000000000000
	b	.LBB2_449
.LBB2_447:                              //   in Loop: Header=BB2_436 Depth=3
	mov	x14, xzr
	mov	x15, xzr
	dup	v19.4s, v0.s[0]
	movi	d1, #0000000000000000
.LBB2_448:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_434 Depth=2
                                        //       Parent Loop BB2_436 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	q20, [x12, x14]
	fsub	v20.4s, v20.4s, v19.4s
	dup	v21.4s, w23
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
	bsl	v23.16b, v30.16b, v28.16b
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
	mov	v26.16b, v29.16b
	fmla	v26.4s, v22.4s, v25.4s
	shl	v22.4s, v24.4s, #23
	add	v22.4s, v22.4s, v29.4s
	fmul	v22.4s, v26.4s, v22.4s
	sub	v23.4s, v23.4s, v24.4s
	shl	v23.4s, v23.4s, #23
	add	v23.4s, v23.4s, v29.4s
	fmul	v22.4s, v22.4s, v23.4s
	fcmge	v23.4s, v20.4s, v31.4s
	add	x16, x15, #8
	add	x15, x15, #4
	bit	v22.16b, v2.16b, v23.16b
	fcmgt	v20.4s, v17.4s, v20.4s
	orn	v20.16b, v20.16b, v21.16b
	bic	v20.16b, v22.16b, v20.16b
	bic	v21.16b, v18.16b, v21.16b
	orr	v20.16b, v20.16b, v21.16b
	str	q20, [x12, x14]
	fadd	s1, s1, s20
	mov	s21, v20.s[1]
	fadd	s1, s21, s1
	mov	s21, v20.s[2]
	fadd	s1, s21, s1
	mov	s20, v20.s[3]
	fadd	s1, s20, s1
	add	x14, x14, #16
	cmp	x16, x21
	b.le	.LBB2_448
.LBB2_449:                              //   in Loop: Header=BB2_436 Depth=3
	cmp	w15, w26
	b.ge	.LBB2_452
// %bb.450:                             //   in Loop: Header=BB2_436 Depth=3
	mov	w14, w15
.LBB2_451:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_434 Depth=2
                                        //       Parent Loop BB2_436 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	lsl	x15, x14, #2
	ldr	s19, [x12, x15]
	fsub	s19, s19, s0
	fmov	s20, w23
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
	bsl	v22.16b, v30.16b, v28.16b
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
	mov	v25.16b, v29.16b
	fmla	v25.4s, v21.4s, v23.4s
	shl	v21.4s, v24.4s, #23
	fcmge	v23.4s, v19.4s, v31.4s
	add	v21.4s, v21.4s, v29.4s
	sub	v22.4s, v22.4s, v24.4s
	fmul	v21.4s, v25.4s, v21.4s
	shl	v22.4s, v22.4s, #23
	fcmgt	v19.4s, v17.4s, v19.4s
	add	v22.4s, v22.4s, v29.4s
	fmul	v21.4s, v21.4s, v22.4s
	bit	v21.16b, v2.16b, v23.16b
	orn	v19.16b, v19.16b, v20.16b
	bic	v20.16b, v18.16b, v20.16b
	bic	v19.16b, v21.16b, v19.16b
	orr	v19.16b, v19.16b, v20.16b
	fadd	s1, s1, s19
	add	x14, x14, #1
	cmp	x26, x14
	str	s19, [x12, x15]
	b.ne	.LBB2_451
.LBB2_452:                              //   in Loop: Header=BB2_436 Depth=3
	cmp	w26, #1
	b.lt	.LBB2_435
// %bb.453:                             //   in Loop: Header=BB2_436 Depth=3
	cmp	w26, #8
	b.hs	.LBB2_455
// %bb.454:                             //   in Loop: Header=BB2_436 Depth=3
	mov	x14, xzr
	b	.LBB2_461
.LBB2_455:                              //   in Loop: Header=BB2_436 Depth=3
	dup	v0.4s, v1.s[0]
	mov	x14, xzr
	cbz	x1, .LBB2_458
// %bb.456:                             //   in Loop: Header=BB2_436 Depth=3
	mov	x15, x13
	mov	x16, x5
.LBB2_457:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_434 Depth=2
                                        //       Parent Loop BB2_436 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	q2, q3, [x15, #-32]
	fdiv	v2.4s, v2.4s, v0.4s
	fdiv	v3.4s, v3.4s, v0.4s
	stp	q2, q3, [x15, #-32]
	ldp	q2, q3, [x15]
	fdiv	v2.4s, v2.4s, v0.4s
	fdiv	v3.4s, v3.4s, v0.4s
	stp	q2, q3, [x15], #64
	add	x14, x14, #16
	subs	x16, x16, #2
	b.ne	.LBB2_457
.LBB2_458:                              //   in Loop: Header=BB2_436 Depth=3
	tbz	w2, #0, .LBB2_460
// %bb.459:                             //   in Loop: Header=BB2_436 Depth=3
	add	x15, x17, x8, lsl #14
	add	x15, x15, x10, lsl #12
	add	x14, x15, x14, lsl #2
	ldp	q2, q3, [x14]
	fdiv	v2.4s, v2.4s, v0.4s
	fdiv	v0.4s, v3.4s, v0.4s
	stp	q2, q0, [x14]
.LBB2_460:                              //   in Loop: Header=BB2_436 Depth=3
	cmp	x0, x26
	mov	x14, x0
	b.eq	.LBB2_435
.LBB2_461:                              //   Parent Loop BB2_6 Depth=1
                                        //     Parent Loop BB2_434 Depth=2
                                        //       Parent Loop BB2_436 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	lsl	x15, x14, #2
	ldr	s0, [x12, x15]
	fdiv	s0, s0, s1
	str	s0, [x12, x15]
	add	x14, x14, #1
	cmp	x26, x14
	b.ne	.LBB2_461
	b	.LBB2_435
.LBB2_462:                              //   in Loop: Header=BB2_6 Depth=1
	mov	x9, xzr
	add	x13, x13, #4
	sub	x14, x8, #1
.LBB2_463:                              //   Parent Loop BB2_6 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	cmp	x14, x9
	b.eq	.LBB2_466
// %bb.464:                             //   in Loop: Header=BB2_463 Depth=2
	ldr	w15, [x13, x9, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x9, x9, #1
	cmp	w15, w28
	b.lo	.LBB2_463
// %bb.465:                             //   in Loop: Header=BB2_6 Depth=1
	cmp	x9, x8
	b.lo	.LBB2_204
.LBB2_466:                              //   in Loop: Header=BB2_6 Depth=1
	ldr	w8, [x20, #52]
	add	w8, w6, w8
	add	w14, w8, #4
	b	.LBB2_205
.LBB2_467:
	add	w10, w9, #3
	add	w12, w9, #6
	cmp	w10, #0
	csel	w10, w12, w10, lt
	asr	w10, w10, #2
	cmp	w10, w24
	b.le	.LBB2_713
// %bb.468:
	add	w19, w8, w11
	ldr	w11, [sp, #940]                 // 4-byte Folded Reload
	cmp	w11, #0
	ldrsw	x11, [x20, #56]
	add	x13, sp, #1624
	sxtw	x14, w24
	cset	w12, eq
	str	w12, [sp, #448]                 // 4-byte Folded Spill
	add	x15, x13, #1, lsl #12           // =4096
	add	x12, x13, #2, lsl #12           // =8192
	stp	x12, x15, [sp, #504]            // 16-byte Folded Spill
	add	x12, x13, #3, lsl #12           // =12288
	str	x12, [sp, #496]                 // 8-byte Folded Spill
	mov	w12, w19
	sxtw	x27, w12
	add	x11, x11, #15
	and	x11, x11, #0xfffffffffffffff0
	ldr	x12, [sp, #272]                 // 8-byte Folded Reload
	sxtw	x15, w12
	str	x15, [sp, #472]                 // 8-byte Folded Spill
	orr	x15, x11, #0x4
	sxtw	x10, w10
	str	x10, [sp, #464]                 // 8-byte Folded Spill
	lsl	w10, w24, #2
	neg	w16, w10
	sub	x11, x19, #1
	str	x11, [sp, #848]                 // 8-byte Folded Spill
	and	x11, x19, #0xfffffff8
	str	x11, [sp, #768]                 // 8-byte Folded Spill
	sub	x11, x11, #8
	str	x11, [sp, #760]                 // 8-byte Folded Spill
	lsr	x11, x11, #3
	add	x11, x11, #1
	and	x1, x19, #0x3
	and	x17, x11, #0x3ffffffffffffffe
	str	x17, [sp, #632]                 // 8-byte Folded Spill
	and	x17, x11, #0x3
	str	x17, [sp, #616]                 // 8-byte Folded Spill
	str	x11, [sp, #720]                 // 8-byte Folded Spill
	and	x11, x11, #0x3ffffffffffffffc
	str	x11, [sp, #552]                 // 8-byte Folded Spill
	lsl	w11, w12, #2
	str	w11, [sp, #456]                 // 4-byte Folded Spill
	mov	w12, w16
	str	x15, [sp, #560]                 // 8-byte Folded Spill
	lsl	x21, x15, #2
	add	x11, x13, #32
	str	x11, [sp, #600]                 // 8-byte Folded Spill
	and	x11, x19, #0xfffffffc
	neg	x11, x11
	str	x11, [sp, #784]                 // 8-byte Folded Spill
	add	x11, x13, #8
	str	x11, [sp, #568]                 // 8-byte Folded Spill
	mov	w13, #4
	adrp	x11, .LCPI2_0
	ldr	q0, [x11, :lo12:.LCPI2_0]
	str	q0, [sp, #432]                  // 16-byte Folded Spill
	adrp	x11, .LCPI2_1
	ldr	q0, [x11, :lo12:.LCPI2_1]
	str	q0, [sp, #416]                  // 16-byte Folded Spill
	mov	w24, #4096
	fmov	d30, x24
	mov	w23, #8192
	fmov	d31, x23
	mvni	v8.4s, #127, msl #16
	movi	v9.4s, #63, lsl #24
	movi	v10.4s, #191, lsl #24
	movi	v11.4s, #67, lsl #24
	stp	q31, q30, [sp, #640]            // 32-byte Folded Spill
	str	x1, [sp, #688]                  // 8-byte Folded Spill
.LBB2_469:                              // =>This Loop Header: Depth=1
                                        //     Child Loop BB2_473 Depth 2
                                        //       Child Loop BB2_479 Depth 3
                                        //       Child Loop BB2_484 Depth 3
                                        //       Child Loop BB2_489 Depth 3
                                        //       Child Loop BB2_494 Depth 3
                                        //       Child Loop BB2_500 Depth 3
                                        //       Child Loop BB2_505 Depth 3
                                        //       Child Loop BB2_510 Depth 3
                                        //       Child Loop BB2_515 Depth 3
                                        //       Child Loop BB2_522 Depth 3
                                        //         Child Loop BB2_525 Depth 4
                                        //         Child Loop BB2_535 Depth 4
                                        //         Child Loop BB2_546 Depth 4
                                        //       Child Loop BB2_624 Depth 3
                                        //       Child Loop BB2_638 Depth 3
                                        //         Child Loop BB2_643 Depth 4
                                        //         Child Loop BB2_646 Depth 4
                                        //         Child Loop BB2_650 Depth 4
                                        //         Child Loop BB2_653 Depth 4
                                        //         Child Loop BB2_659 Depth 4
                                        //         Child Loop BB2_663 Depth 4
                                        //         Child Loop BB2_679 Depth 4
                                        //         Child Loop BB2_682 Depth 4
                                        //         Child Loop BB2_671 Depth 4
                                        //         Child Loop BB2_674 Depth 4
                                        //       Child Loop BB2_700 Depth 3
                                        //         Child Loop BB2_704 Depth 4
                                        //         Child Loop BB2_707 Depth 4
                                        //       Child Loop BB2_692 Depth 3
	sxtw	x10, w10
	str	x10, [sp, #608]                 // 8-byte Folded Spill
	lsl	w10, w14, #2
	sub	w28, w9, w10
	cmp	w28, #4
	csel	w25, w28, w13, lt
	cmp	w8, #1
	b.lt	.LBB2_711
// %bb.470:                             //   in Loop: Header=BB2_469 Depth=1
	str	x14, [sp, #488]                 // 8-byte Folded Spill
	mov	x0, xzr
	ldr	w8, [sp, #940]                  // 4-byte Folded Reload
	cmp	w8, #0
	cset	w8, ne
	sxtw	x11, w10
	str	x11, [sp, #912]                 // 8-byte Folded Spill
	cmp	w28, #3
	cset	w11, gt
	and	w8, w8, w11
	str	w8, [sp, #576]                  // 4-byte Folded Spill
	cmp	w28, #1
	cset	w8, lt
	orr	w11, w10, #0x1
	sxtw	x11, w11
	str	x11, [sp, #544]                 // 8-byte Folded Spill
	orr	w11, w10, #0x2
	sxtw	x11, w11
	str	x11, [sp, #536]                 // 8-byte Folded Spill
	orr	w10, w10, #0x3
	sxtw	x10, w10
	str	x10, [sp, #528]                 // 8-byte Folded Spill
	ldr	w10, [sp, #448]                 // 4-byte Folded Reload
	orr	w8, w10, w8
	str	w8, [sp, #520]                  // 4-byte Folded Spill
	str	w12, [sp, #480]                 // 4-byte Folded Spill
	add	w8, w9, w12
	cmp	w8, #4
	csel	w8, w8, w13, lt
	cmp	w8, #1
	csinc	w9, w8, wzr, gt
	sub	x10, x9, #1
	add	w8, w9, #1
	str	x10, [sp, #776]                 // 8-byte Folded Spill
	dup	v0.2d, x10
	ldr	q1, [sp, #432]                  // 16-byte Folded Reload
	cmhs	v1.2d, v0.2d, v1.2d
	xtn	v1.2s, v1.2d
	mov	w10, v1.s[1]
	str	w10, [sp, #832]                 // 4-byte Folded Spill
	and	x8, x8, #0xe
	str	x8, [sp, #816]                  // 8-byte Folded Spill
	fmov	w8, s1
	str	w8, [sp, #800]                  // 4-byte Folded Spill
	ldr	q1, [sp, #416]                  // 16-byte Folded Reload
	cmhi	v0.2d, v0.2d, v1.2d
	xtn	v0.2s, v0.2d
	mov	w8, v0.s[1]
	str	w8, [sp, #704]                  // 4-byte Folded Spill
	fmov	w8, s0
	str	w8, [sp, #696]                  // 4-byte Folded Spill
	str	x9, [sp, #1008]                 // 8-byte Folded Spill
	lsl	x8, x9, #12
	str	x8, [sp, #1088]                 // 8-byte Folded Spill
	mov	w8, #1
	str	w8, [sp, #680]                  // 4-byte Folded Spill
	str	w28, [sp, #1040]                // 4-byte Folded Spill
	b	.LBB2_473
.LBB2_471:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	x8, [x20]
	ldrsw	x9, [x20, #72]
	ldr	x10, [sp, #544]                 // 8-byte Folded Reload
	madd	x10, x2, x10, x0
	mul	x11, x3, x9
	mul	x10, x10, x9
	add	x5, x8, x11, lsl #2
	add	x6, x8, x10, lsl #2
	ldr	x10, [sp, #536]                 // 8-byte Folded Reload
	madd	x10, x2, x10, x0
	mul	x10, x10, x9
	add	x7, x8, x10, lsl #2
	ldr	x10, [sp, #528]                 // 8-byte Folded Reload
	madd	x10, x2, x10, x0
	mul	x9, x10, x9
	add	x8, x8, x9, lsl #2
	add	x1, sp, #1624
	str	w0, [sp, #8]
	str	x8, [sp]
	mov	x0, x20
	ldp	x3, x2, [sp, #504]              // 16-byte Folded Reload
	ldr	x4, [sp, #496]                  // 8-byte Folded Reload
	bl	mla_pv_row4
	ldr	x0, [sp, #856]                  // 8-byte Folded Reload
	movi	v11.4s, #67, lsl #24
	movi	v10.4s, #191, lsl #24
	movi	v9.4s, #63, lsl #24
	mvni	v8.4s, #127, msl #16
	ldp	q31, q30, [sp, #640]            // 32-byte Folded Reload
	ldr	q29, [sp, #736]                 // 16-byte Folded Reload
.LBB2_472:                              //   in Loop: Header=BB2_473 Depth=2
	add	x0, x0, #1
	ldrsw	x8, [x20, #48]
	ldr	w9, [sp, #680]                  // 4-byte Folded Reload
	add	w9, w9, #1
	str	w9, [sp, #680]                  // 4-byte Folded Spill
	cmp	x0, x8
	b.ge	.LBB2_710
.LBB2_473:                              //   Parent Loop BB2_469 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB2_479 Depth 3
                                        //       Child Loop BB2_484 Depth 3
                                        //       Child Loop BB2_489 Depth 3
                                        //       Child Loop BB2_494 Depth 3
                                        //       Child Loop BB2_500 Depth 3
                                        //       Child Loop BB2_505 Depth 3
                                        //       Child Loop BB2_510 Depth 3
                                        //       Child Loop BB2_515 Depth 3
                                        //       Child Loop BB2_522 Depth 3
                                        //         Child Loop BB2_525 Depth 4
                                        //         Child Loop BB2_535 Depth 4
                                        //         Child Loop BB2_546 Depth 4
                                        //       Child Loop BB2_624 Depth 3
                                        //       Child Loop BB2_638 Depth 3
                                        //         Child Loop BB2_643 Depth 4
                                        //         Child Loop BB2_646 Depth 4
                                        //         Child Loop BB2_650 Depth 4
                                        //         Child Loop BB2_653 Depth 4
                                        //         Child Loop BB2_659 Depth 4
                                        //         Child Loop BB2_663 Depth 4
                                        //         Child Loop BB2_679 Depth 4
                                        //         Child Loop BB2_682 Depth 4
                                        //         Child Loop BB2_671 Depth 4
                                        //         Child Loop BB2_674 Depth 4
                                        //       Child Loop BB2_700 Depth 3
                                        //         Child Loop BB2_704 Depth 4
                                        //         Child Loop BB2_707 Depth 4
                                        //       Child Loop BB2_692 Depth 3
	ldr	w8, [x20, #44]
	str	x8, [sp, #592]                  // 8-byte Folded Spill
	sxtw	x17, w8
	ldr	x8, [sp, #912]                  // 8-byte Folded Reload
	madd	x2, x17, x8, x0
	ldpsw	x10, x3, [x20, #64]
	mul	x9, x2, x10
	ldr	x8, [x20, #8]
	str	x10, [sp, #1056]                // 8-byte Folded Spill
	mul	x11, x10, x17
	cmp	w25, #1
	csel	x10, x11, xzr, gt
	add	x9, x8, x9, lsl #2
	lsl	x12, x11, #2
	cmp	w25, #3
	add	x11, x9, x10, lsl #2
	add	x13, x11, x12
	str	x9, [sp, #960]                  // 8-byte Folded Spill
	add	x12, x13, x12
	csel	x12, x9, x12, eq
	cmp	w25, #2
	csel	x13, x13, x9, gt
	str	x13, [sp, #928]                 // 8-byte Folded Spill
	csel	x12, x12, x9, gt
	str	x12, [sp, #920]                 // 8-byte Folded Spill
	str	x9, [sp, #992]                  // 8-byte Folded Spill
	str	x9, [sp, #976]                  // 8-byte Folded Spill
	str	x9, [sp, #944]                  // 8-byte Folded Spill
	cbz	w3, .LBB2_475
// %bb.474:                             //   in Loop: Header=BB2_473 Depth=2
	ldr	x12, [x20, #16]
	mul	x13, x2, x3
	add	x14, x12, x13, lsl #2
	mul	x12, x3, x17
	cmp	w25, #1
	csel	x13, x12, xzr, gt
	add	x13, x14, x13, lsl #2
	lsl	x12, x12, #2
	str	x13, [sp, #976]                 // 8-byte Folded Spill
	add	x13, x13, x12
	cmp	w25, #2
	csel	x13, x13, x14, gt
	str	x13, [sp, #960]                 // 8-byte Folded Spill
	add	x12, x13, x12
	cmp	w25, #3
	str	x14, [sp, #992]                 // 8-byte Folded Spill
	csel	x12, x12, x14, gt
	str	x12, [sp, #944]                 // 8-byte Folded Spill
.LBB2_475:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	w12, [x20, #100]
	mov	w13, w19
	str	w12, [sp, #584]                 // 4-byte Folded Spill
	cbz	w12, .LBB2_519
// %bb.476:                             //   in Loop: Header=BB2_473 Depth=2
	ldr	x12, [sp, #1056]                // 8-byte Folded Reload
	cbz	w12, .LBB2_497
// %bb.477:                             //   in Loop: Header=BB2_473 Depth=2
	ldr	w9, [x9]
	and	w9, w9, #0x7fffffff
	mov	w12, #1484783616
	cmp	w9, w12
	mov	w13, w19
	b.hi	.LBB2_519
// %bb.478:                             //   in Loop: Header=BB2_473 Depth=2
	mov	x13, xzr
	ldr	x9, [sp, #608]                  // 8-byte Folded Reload
	madd	x9, x9, x17, x0
	ldr	x15, [sp, #1056]                // 8-byte Folded Reload
	mul	x12, x9, x15
	add	x9, x8, x12, lsl #2
	add	x14, x9, #4
	sub	x9, x15, #1
.LBB2_479:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x13
	b.eq	.LBB2_482
// %bb.480:                             //   in Loop: Header=BB2_479 Depth=3
	ldr	w15, [x14, x13, lsl #2]
	and	w15, w15, #0x7fffffff
	add	x13, x13, #1
	mov	w16, #1
	movk	w16, #22656, lsl #16
	cmp	w15, w16
	b.lo	.LBB2_479
// %bb.481:                             //   in Loop: Header=BB2_473 Depth=2
	ldr	x14, [sp, #1056]                // 8-byte Folded Reload
	cmp	x13, x14
	mov	w13, w19
	b.lo	.LBB2_519
.LBB2_482:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w13, #1484783616
	cmp	w11, w13
	mov	w13, w19
	b.hi	.LBB2_519
// %bb.483:                             //   in Loop: Header=BB2_473 Depth=2
	mov	x11, xzr
	add	x12, x10, x12
	add	x12, x8, x12, lsl #2
	add	x12, x12, #4
.LBB2_484:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_487
// %bb.485:                             //   in Loop: Header=BB2_484 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_484
// %bb.486:                             //   in Loop: Header=BB2_473 Depth=2
	ldr	x12, [sp, #1056]                // 8-byte Folded Reload
	cmp	x11, x12
	mov	w13, w19
	b.lo	.LBB2_519
.LBB2_487:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	x11, [sp, #928]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_519
// %bb.488:                             //   in Loop: Header=BB2_473 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #928]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_489:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_492
// %bb.490:                             //   in Loop: Header=BB2_489 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_489
// %bb.491:                             //   in Loop: Header=BB2_473 Depth=2
	ldr	x12, [sp, #1056]                // 8-byte Folded Reload
	cmp	x11, x12
	mov	w13, w19
	b.lo	.LBB2_519
.LBB2_492:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	x11, [sp, #920]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_519
// %bb.493:                             //   in Loop: Header=BB2_473 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #920]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_494:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_497
// %bb.495:                             //   in Loop: Header=BB2_494 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_494
// %bb.496:                             //   in Loop: Header=BB2_473 Depth=2
	ldr	x9, [sp, #1056]                 // 8-byte Folded Reload
	cmp	x11, x9
	mov	w13, w19
	b.lo	.LBB2_519
.LBB2_497:                              //   in Loop: Header=BB2_473 Depth=2
	cbz	w3, .LBB2_518
// %bb.498:                             //   in Loop: Header=BB2_473 Depth=2
	ldr	x9, [sp, #992]                  // 8-byte Folded Reload
	ldr	w9, [x9]
	and	w9, w9, #0x7fffffff
	mov	w11, #1484783616
	cmp	w9, w11
	mov	w13, w19
	b.hi	.LBB2_519
// %bb.499:                             //   in Loop: Header=BB2_473 Depth=2
	mov	x11, xzr
	ldr	x9, [sp, #992]                  // 8-byte Folded Reload
	add	x12, x9, #4
	sub	x9, x3, #1
.LBB2_500:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_503
// %bb.501:                             //   in Loop: Header=BB2_500 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_500
// %bb.502:                             //   in Loop: Header=BB2_473 Depth=2
	cmp	x11, x3
	mov	w13, w19
	b.lo	.LBB2_519
.LBB2_503:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	x11, [sp, #976]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_519
// %bb.504:                             //   in Loop: Header=BB2_473 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #976]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_505:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_508
// %bb.506:                             //   in Loop: Header=BB2_505 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_505
// %bb.507:                             //   in Loop: Header=BB2_473 Depth=2
	cmp	x11, x3
	mov	w13, w19
	b.lo	.LBB2_519
.LBB2_508:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	x11, [sp, #960]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_519
// %bb.509:                             //   in Loop: Header=BB2_473 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #960]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_510:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_513
// %bb.511:                             //   in Loop: Header=BB2_510 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_510
// %bb.512:                             //   in Loop: Header=BB2_473 Depth=2
	cmp	x11, x3
	mov	w13, w19
	b.lo	.LBB2_519
.LBB2_513:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	x11, [sp, #944]                 // 8-byte Folded Reload
	ldr	w11, [x11]
	and	w11, w11, #0x7fffffff
	mov	w12, #1484783616
	cmp	w11, w12
	mov	w13, w19
	b.hi	.LBB2_519
// %bb.514:                             //   in Loop: Header=BB2_473 Depth=2
	mov	x11, xzr
	ldr	x12, [sp, #944]                 // 8-byte Folded Reload
	add	x12, x12, #4
.LBB2_515:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	x9, x11
	b.eq	.LBB2_518
// %bb.516:                             //   in Loop: Header=BB2_515 Depth=3
	ldr	w13, [x12, x11, lsl #2]
	and	w13, w13, #0x7fffffff
	add	x11, x11, #1
	mov	w14, #1
	movk	w14, #22656, lsl #16
	cmp	w13, w14
	b.lo	.LBB2_515
// %bb.517:                             //   in Loop: Header=BB2_473 Depth=2
	cmp	x11, x3
	mov	w13, w19
	b.lo	.LBB2_519
.LBB2_518:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	w9, [x20, #52]
	add	w9, w0, w9
	add	w13, w9, #1
.LBB2_519:                              //   in Loop: Header=BB2_473 Depth=2
	str	x2, [sp, #712]                  // 8-byte Folded Spill
	str	x17, [sp, #728]                 // 8-byte Folded Spill
	str	x0, [sp, #856]                  // 8-byte Folded Spill
	str	x13, [sp, #624]                 // 8-byte Folded Spill
	cmp	w13, #1
	b.lt	.LBB2_621
// %bb.520:                             //   in Loop: Header=BB2_473 Depth=2
	mov	x0, xzr
	ldr	x9, [sp, #624]                  // 8-byte Folded Reload
	mov	w1, w9
	ldr	x13, [sp, #1056]                // 8-byte Folded Reload
	and	x9, x13, #0xffffffff
	str	x9, [sp, #904]                  // 8-byte Folded Spill
	and	x9, x3, #0xffffffff
	str	x9, [sp, #880]                  // 8-byte Folded Spill
	ldr	x9, [sp, #608]                  // 8-byte Folded Reload
	ldr	x11, [sp, #856]                 // 8-byte Folded Reload
	ldr	x12, [sp, #728]                 // 8-byte Folded Reload
	madd	x9, x9, x12, x11
	mul	x9, x9, x13
	add	x8, x8, x9, lsl #2
	str	x8, [sp, #864]                  // 8-byte Folded Spill
	ldr	x8, [sp, #560]                  // 8-byte Folded Reload
	orr	x9, xzr, #0x8
	madd	x14, x8, x13, x9
	ldr	x6, [sp, #600]                  // 8-byte Folded Reload
	mov	w7, #8
	str	x3, [sp, #1024]                 // 8-byte Folded Spill
	b	.LBB2_522
.LBB2_521:                              //   in Loop: Header=BB2_522 Depth=3
	add	x0, x0, #16
	add	x7, x7, #16
	ldr	x14, [sp, #1072]                // 8-byte Folded Reload
	add	x14, x14, #16
	add	x6, x6, #64
	cmp	x0, x1
	ldr	x3, [sp, #1024]                 // 8-byte Folded Reload
	b.hs	.LBB2_621
.LBB2_522:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_525 Depth 4
                                        //         Child Loop BB2_535 Depth 4
                                        //         Child Loop BB2_546 Depth 4
	ldr	x8, [sp, #1056]                 // 8-byte Folded Reload
	cmp	w8, #1
	b.lt	.LBB2_531
// %bb.523:                             //   in Loop: Header=BB2_522 Depth=3
	movi	v0.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	ldr	x12, [x20, #32]
	movi	v19.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	ldr	x8, [sp, #904]                  // 8-byte Folded Reload
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	ldr	x9, [sp, #920]                  // 8-byte Folded Reload
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	ldr	x11, [sp, #928]                 // 8-byte Folded Reload
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	add	x12, x12, x7, lsl #2
	ldr	x13, [sp, #864]                 // 8-byte Folded Reload
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	ldr	w15, [sp, #1040]                // 4-byte Folded Reload
	b	.LBB2_525
.LBB2_524:                              //   in Loop: Header=BB2_525 Depth=4
	ldr	s28, [x13], #4
	fmla	v18.4s, v26.4s, v28.s[0]
	fmla	v19.4s, v25.4s, v28.s[0]
	fmla	v20.4s, v27.4s, v28.s[0]
	fmla	v0.4s, v24.4s, v28.s[0]
	add	x11, x11, #4
	add	x9, x9, #4
	subs	x8, x8, #1
	add	x12, x12, x21
	b.eq	.LBB2_532
.LBB2_525:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_522 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	q26, q25, [x12, #-32]
	cmp	w25, #2
	ldp	q27, q24, [x12]
	b.lt	.LBB2_528
// %bb.526:                             //   in Loop: Header=BB2_525 Depth=4
	ldr	s28, [x13, x10, lsl #2]
	fmla	v2.4s, v26.4s, v28.s[0]
	fmla	v3.4s, v25.4s, v28.s[0]
	fmla	v4.4s, v27.4s, v28.s[0]
	fmla	v5.4s, v24.4s, v28.s[0]
	cmp	w25, #2
	b.gt	.LBB2_529
.LBB2_527:                              //   in Loop: Header=BB2_525 Depth=4
	cmp	w25, #4
	b.lt	.LBB2_524
	b	.LBB2_530
.LBB2_528:                              //   in Loop: Header=BB2_525 Depth=4
	cmp	w25, #2
	b.le	.LBB2_527
.LBB2_529:                              //   in Loop: Header=BB2_525 Depth=4
	ldr	s28, [x11]
	fmla	v6.4s, v26.4s, v28.s[0]
	fmla	v7.4s, v25.4s, v28.s[0]
	fmla	v16.4s, v27.4s, v28.s[0]
	fmla	v17.4s, v24.4s, v28.s[0]
	cmp	w25, #4
	b.lt	.LBB2_524
.LBB2_530:                              //   in Loop: Header=BB2_525 Depth=4
	ldr	s28, [x9]
	fmla	v21.4s, v26.4s, v28.s[0]
	fmla	v22.4s, v25.4s, v28.s[0]
	fmla	v23.4s, v27.4s, v28.s[0]
	fmla	v1.4s, v24.4s, v28.s[0]
	b	.LBB2_524
.LBB2_531:                              //   in Loop: Header=BB2_522 Depth=3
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
	ldr	w15, [sp, #1040]                // 4-byte Folded Reload
.LBB2_532:                              //   in Loop: Header=BB2_522 Depth=3
	cmp	w3, #1
	str	x14, [sp, #1072]                // 8-byte Folded Spill
	b.lt	.LBB2_541
// %bb.533:                             //   in Loop: Header=BB2_522 Depth=3
	ldr	x8, [sp, #992]                  // 8-byte Folded Reload
	ldr	x12, [x20, #32]
	ldr	x9, [sp, #880]                  // 8-byte Folded Reload
	ldr	x11, [sp, #944]                 // 8-byte Folded Reload
	add	x12, x12, x14, lsl #2
	ldr	x13, [sp, #960]                 // 8-byte Folded Reload
	ldr	x14, [sp, #976]                 // 8-byte Folded Reload
	b	.LBB2_535
.LBB2_534:                              //   in Loop: Header=BB2_535 Depth=4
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
	b.eq	.LBB2_541
.LBB2_535:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_522 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldp	q26, q25, [x12, #-32]
	cmp	w25, #2
	ldp	q27, q24, [x12]
	b.lt	.LBB2_538
// %bb.536:                             //   in Loop: Header=BB2_535 Depth=4
	ldr	s28, [x14]
	fmla	v2.4s, v26.4s, v28.s[0]
	fmla	v3.4s, v25.4s, v28.s[0]
	fmla	v4.4s, v27.4s, v28.s[0]
	fmla	v5.4s, v24.4s, v28.s[0]
	cmp	w25, #2
	b.gt	.LBB2_539
.LBB2_537:                              //   in Loop: Header=BB2_535 Depth=4
	cmp	w25, #4
	b.lt	.LBB2_534
	b	.LBB2_540
.LBB2_538:                              //   in Loop: Header=BB2_535 Depth=4
	cmp	w25, #2
	b.le	.LBB2_537
.LBB2_539:                              //   in Loop: Header=BB2_535 Depth=4
	ldr	s28, [x13]
	fmla	v6.4s, v26.4s, v28.s[0]
	fmla	v7.4s, v25.4s, v28.s[0]
	fmla	v16.4s, v27.4s, v28.s[0]
	fmla	v17.4s, v24.4s, v28.s[0]
	cmp	w25, #4
	b.lt	.LBB2_534
.LBB2_540:                              //   in Loop: Header=BB2_535 Depth=4
	ldr	s28, [x11]
	fmla	v21.4s, v26.4s, v28.s[0]
	fmla	v22.4s, v25.4s, v28.s[0]
	fmla	v23.4s, v27.4s, v28.s[0]
	fmla	v1.4s, v24.4s, v28.s[0]
	b	.LBB2_534
.LBB2_541:                              //   in Loop: Header=BB2_522 Depth=3
	cmp	w15, #1
	b.lt	.LBB2_521
// %bb.542:                             //   in Loop: Header=BB2_522 Depth=3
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
	b	.LBB2_546
.LBB2_543:                              //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s24, s25, v24.s[3]
.LBB2_544:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	str	s24, [x5, #28]
.LBB2_545:                              //   in Loop: Header=BB2_546 Depth=4
	add	x22, x22, #1, lsl #12           // =4096
	ldr	x5, [sp, #1088]                 // 8-byte Folded Reload
	cmp	x5, x22
	b.eq	.LBB2_521
.LBB2_546:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_522 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	fmov	d24, xzr
	fmov	d25, x22
	cmeq	v24.2d, v25.2d, v24.2d
	dup	v24.2d, v24.d[0]
	cmeq	v26.2d, v25.2d, v30.2d
	cmeq	v25.2d, v25.2d, v31.2d
	dup	v25.2d, v25.d[0]
	bsl	v25.16b, v6.16b, v21.16b
	dup	v26.2d, v26.d[0]
	bit	v25.16b, v2.16b, v26.16b
	bsl	v24.16b, v18.16b, v25.16b
	cmp	x0, x27
	b.ge	.LBB2_551
// %bb.547:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[0]
	add	x5, x6, x22
	stur	s25, [x5, #-32]
	cmp	x17, x27
	b.lt	.LBB2_552
.LBB2_548:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x12, x27
	b.ge	.LBB2_558
.LBB2_549:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x12, x1
	b.hs	.LBB2_554
// %bb.550:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[2]
	b	.LBB2_555
.LBB2_551:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x17, x27
	b.ge	.LBB2_548
.LBB2_552:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x17, x1
	b.hs	.LBB2_556
// %bb.553:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[1]
	b	.LBB2_557
.LBB2_554:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_555:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	stur	s25, [x5, #-24]
	cmp	x11, x27
	b.ge	.LBB2_563
	b	.LBB2_559
.LBB2_556:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_557:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	stur	s25, [x5, #-28]
	cmp	x12, x27
	b.lt	.LBB2_549
.LBB2_558:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x11, x27
	b.ge	.LBB2_563
.LBB2_559:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x11, x1
	b.hs	.LBB2_561
// %bb.560:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s24, s25, v24.s[3]
	b	.LBB2_562
.LBB2_561:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s24, w5
.LBB2_562:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	stur	s24, [x5, #-20]
.LBB2_563:                              //   in Loop: Header=BB2_546 Depth=4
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
	b.ge	.LBB2_566
// %bb.564:                             //   in Loop: Header=BB2_546 Depth=4
	cmp	x26, x1
	b.hs	.LBB2_569
// %bb.565:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[0]
	b	.LBB2_570
.LBB2_566:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x16, x27
	b.ge	.LBB2_571
.LBB2_567:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x16, x1
	b.hs	.LBB2_574
// %bb.568:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[1]
	b	.LBB2_575
.LBB2_569:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_570:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	stur	s25, [x5, #-16]
	cmp	x16, x27
	b.lt	.LBB2_567
.LBB2_571:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x15, x27
	b.ge	.LBB2_576
.LBB2_572:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x15, x1
	b.hs	.LBB2_577
// %bb.573:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[2]
	b	.LBB2_578
.LBB2_574:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_575:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	stur	s25, [x5, #-12]
	cmp	x15, x27
	b.lt	.LBB2_572
.LBB2_576:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x14, x27
	b.lt	.LBB2_579
	b	.LBB2_583
.LBB2_577:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_578:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	stur	s25, [x5, #-8]
	cmp	x14, x27
	b.ge	.LBB2_583
.LBB2_579:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x14, x1
	b.hs	.LBB2_581
// %bb.580:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s24, s25, v24.s[3]
	b	.LBB2_582
.LBB2_581:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s24, w5
.LBB2_582:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	stur	s24, [x5, #-4]
.LBB2_583:                              //   in Loop: Header=BB2_546 Depth=4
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
	b.ge	.LBB2_586
// %bb.584:                             //   in Loop: Header=BB2_546 Depth=4
	cmp	x28, x1
	b.hs	.LBB2_589
// %bb.585:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[0]
	b	.LBB2_590
.LBB2_586:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x13, x27
	b.ge	.LBB2_591
.LBB2_587:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x13, x1
	b.hs	.LBB2_594
// %bb.588:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[1]
	b	.LBB2_595
.LBB2_589:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_590:                              //   in Loop: Header=BB2_546 Depth=4
	str	s25, [x6, x22]
	cmp	x13, x27
	b.lt	.LBB2_587
.LBB2_591:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x2, x27
	b.ge	.LBB2_596
.LBB2_592:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x2, x1
	b.hs	.LBB2_597
// %bb.593:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[2]
	b	.LBB2_598
.LBB2_594:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_595:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	str	s25, [x5, #4]
	cmp	x2, x27
	b.lt	.LBB2_592
.LBB2_596:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x3, x27
	b.lt	.LBB2_599
	b	.LBB2_603
.LBB2_597:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_598:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	str	s25, [x5, #8]
	cmp	x3, x27
	b.ge	.LBB2_603
.LBB2_599:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x3, x1
	b.hs	.LBB2_601
// %bb.600:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s24, s25, v24.s[3]
	b	.LBB2_602
.LBB2_601:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s24, w5
.LBB2_602:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	str	s24, [x5, #12]
.LBB2_603:                              //   in Loop: Header=BB2_546 Depth=4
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
	b.ge	.LBB2_606
// %bb.604:                             //   in Loop: Header=BB2_546 Depth=4
	cmp	x30, x1
	b.hs	.LBB2_609
// %bb.605:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[0]
	b	.LBB2_610
.LBB2_606:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x4, x27
	b.ge	.LBB2_611
.LBB2_607:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x4, x1
	b.hs	.LBB2_614
// %bb.608:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[1]
	b	.LBB2_615
.LBB2_609:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_610:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	str	s25, [x5, #16]
	cmp	x4, x27
	b.lt	.LBB2_607
.LBB2_611:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x9, x27
	b.ge	.LBB2_616
.LBB2_612:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x9, x1
	b.hs	.LBB2_617
// %bb.613:                             //   in Loop: Header=BB2_546 Depth=4
	ldr	s25, [x20, #80]
	fmul	s25, s25, v24.s[2]
	b	.LBB2_618
.LBB2_614:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_615:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	str	s25, [x5, #20]
	cmp	x9, x27
	b.lt	.LBB2_612
.LBB2_616:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x8, x27
	b.ge	.LBB2_545
	b	.LBB2_619
.LBB2_617:                              //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s25, w5
.LBB2_618:                              //   in Loop: Header=BB2_546 Depth=4
	add	x5, x6, x22
	str	s25, [x5, #24]
	cmp	x8, x27
	b.ge	.LBB2_545
.LBB2_619:                              //   in Loop: Header=BB2_546 Depth=4
	cmp	x8, x1
	b.lo	.LBB2_543
// %bb.620:                             //   in Loop: Header=BB2_546 Depth=4
	mov	w5, #-8388608
	fmov	s24, w5
	b	.LBB2_544
.LBB2_621:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	x8, [sp, #624]                  // 8-byte Folded Reload
	sxtw	x8, w8
	add	x8, x8, #15
	and	x9, x8, #0xfffffffffffffff0
	cmp	w9, w19
	ldr	x1, [sp, #688]                  // 8-byte Folded Reload
	ldr	x13, [sp, #784]                 // 8-byte Folded Reload
	mov	w17, #43579
	movk	w17, #16312, lsl #16
	ldr	w11, [sp, #1040]                // 4-byte Folded Reload
	ldr	x0, [sp, #856]                  // 8-byte Folded Reload
	ldr	x2, [sp, #728]                  // 8-byte Folded Reload
	ldr	x3, [sp, #712]                  // 8-byte Folded Reload
	b.ge	.LBB2_634
// %bb.622:                             //   in Loop: Header=BB2_473 Depth=2
	sub	x8, x27, x9
	add	x10, sp, #1624
	add	x9, x10, x9, lsl #2
	b	.LBB2_624
.LBB2_623:                              //   in Loop: Header=BB2_624 Depth=3
	subs	x8, x8, #1
	add	x9, x9, #4
	b.eq	.LBB2_634
.LBB2_624:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	cmp	w11, #1
	b.lt	.LBB2_623
// %bb.625:                             //   in Loop: Header=BB2_624 Depth=3
	ldr	w10, [sp, #800]                 // 4-byte Folded Reload
	tbz	w10, #0, .LBB2_627
// %bb.626:                             //   in Loop: Header=BB2_624 Depth=3
	mov	w10, #-8388608
	str	w10, [x9]
.LBB2_627:                              //   in Loop: Header=BB2_624 Depth=3
	ldr	w10, [sp, #832]                 // 4-byte Folded Reload
	tbz	w10, #0, .LBB2_629
// %bb.628:                             //   in Loop: Header=BB2_624 Depth=3
	mov	w10, #-8388608
	str	w10, [x9, #4096]
.LBB2_629:                              //   in Loop: Header=BB2_624 Depth=3
	ldr	x10, [sp, #816]                 // 8-byte Folded Reload
	cmp	x10, #2
	b.eq	.LBB2_623
// %bb.630:                             //   in Loop: Header=BB2_624 Depth=3
	ldr	w10, [sp, #696]                 // 4-byte Folded Reload
	tbz	w10, #0, .LBB2_632
// %bb.631:                             //   in Loop: Header=BB2_624 Depth=3
	mov	w10, #-8388608
	str	w10, [x9, #8192]
.LBB2_632:                              //   in Loop: Header=BB2_624 Depth=3
	ldr	w10, [sp, #704]                 // 4-byte Folded Reload
	tbz	w10, #0, .LBB2_623
// %bb.633:                             //   in Loop: Header=BB2_624 Depth=3
	mov	w10, #-8388608
	str	w10, [x9, #12288]
	b	.LBB2_623
.LBB2_634:                              //   in Loop: Header=BB2_473 Depth=2
	cmp	w11, #1
	b.lt	.LBB2_686
// %bb.635:                             //   in Loop: Header=BB2_473 Depth=2
	mov	x6, xzr
	lsl	x8, x3, #2
	str	x8, [sp, #992]                  // 8-byte Folded Spill
	ldr	x8, [sp, #608]                  // 8-byte Folded Reload
	madd	x8, x8, x2, x0
	lsl	x4, x2, #2
	lsl	x5, x8, #2
	add	x22, sp, #1624
	ldr	x28, [sp, #600]                 // 8-byte Folded Reload
	ldr	x26, [sp, #568]                 // 8-byte Folded Reload
	str	x4, [sp, #1024]                 // 8-byte Folded Spill
	b	.LBB2_638
.LBB2_636:                              //   in Loop: Header=BB2_638 Depth=3
	ldr	w8, [sp, #940]                  // 4-byte Folded Reload
	cbz	w8, .LBB2_675
.LBB2_637:                              //   in Loop: Header=BB2_638 Depth=3
	add	x6, x6, #1
	add	x26, x26, #1, lsl #12           // =4096
	add	x22, x22, #1, lsl #12           // =4096
	add	x28, x28, #1, lsl #12           // =4096
	add	x5, x5, x4
	ldr	x8, [sp, #1008]                 // 8-byte Folded Reload
	cmp	x6, x8
	b.eq	.LBB2_686
.LBB2_638:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_643 Depth 4
                                        //         Child Loop BB2_646 Depth 4
                                        //         Child Loop BB2_650 Depth 4
                                        //         Child Loop BB2_653 Depth 4
                                        //         Child Loop BB2_659 Depth 4
                                        //         Child Loop BB2_663 Depth 4
                                        //         Child Loop BB2_679 Depth 4
                                        //         Child Loop BB2_682 Depth 4
                                        //         Child Loop BB2_671 Depth 4
                                        //         Child Loop BB2_674 Depth 4
	cmp	w19, #1
	b.lt	.LBB2_641
// %bb.639:                             //   in Loop: Header=BB2_638 Depth=3
	ldr	x8, [sp, #848]                  // 8-byte Folded Reload
	cmp	x8, #3
	b.hs	.LBB2_642
// %bb.640:                             //   in Loop: Header=BB2_638 Depth=3
	mov	x8, xzr
	mov	w9, #-8388608
	fmov	s1, w9
	cbnz	x1, .LBB2_645
	b	.LBB2_647
.LBB2_641:                              //   in Loop: Header=BB2_638 Depth=3
	mov	w8, #-8388608
	fmov	s1, w8
	b	.LBB2_647
.LBB2_642:                              //   in Loop: Header=BB2_638 Depth=3
	mov	x8, xzr
	mov	w9, #-8388608
	fmov	s1, w9
	mov	x9, x26
.LBB2_643:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_638 Depth=3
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
	b.ne	.LBB2_643
// %bb.644:                             //   in Loop: Header=BB2_638 Depth=3
	neg	x8, x8
	cbz	x1, .LBB2_647
.LBB2_645:                              //   in Loop: Header=BB2_638 Depth=3
	add	x8, x22, x8, lsl #2
	mov	x9, x1
.LBB2_646:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_638 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	s0, [x8], #4
	fcmp	s1, s0
	fcsel	s1, s0, s1, mi
	subs	x9, x9, #1
	b.ne	.LBB2_646
.LBB2_647:                              //   in Loop: Header=BB2_638 Depth=3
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
	b.ge	.LBB2_649
// %bb.648:                             //   in Loop: Header=BB2_638 Depth=3
	mov	w8, wzr
	movi	d0, #0000000000000000
	b	.LBB2_651
.LBB2_649:                              //   in Loop: Header=BB2_638 Depth=3
	mov	x8, xzr
	dup	v19.4s, v1.s[0]
	movi	d0, #0000000000000000
	mov	x9, x22
.LBB2_650:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_638 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	q20, [x9]
	fsub	v20.4s, v20.4s, v19.4s
	dup	v21.4s, w17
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
	mov	v26.16b, v29.16b
	fmla	v26.4s, v22.4s, v25.4s
	shl	v22.4s, v24.4s, #23
	add	v22.4s, v22.4s, v29.4s
	fmul	v22.4s, v26.4s, v22.4s
	sub	v23.4s, v23.4s, v24.4s
	shl	v23.4s, v23.4s, #23
	add	v23.4s, v23.4s, v29.4s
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
	b.le	.LBB2_650
.LBB2_651:                              //   in Loop: Header=BB2_638 Depth=3
	cmp	w8, w19
	b.ge	.LBB2_654
// %bb.652:                             //   in Loop: Header=BB2_638 Depth=3
	mov	w8, w8
.LBB2_653:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_638 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	lsl	x9, x8, #2
	ldr	s19, [x22, x9]
	fsub	s19, s19, s1
	fmov	s20, w17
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
	mov	v25.16b, v29.16b
	fmla	v25.4s, v21.4s, v23.4s
	shl	v21.4s, v24.4s, #23
	fcmge	v23.4s, v19.4s, v11.4s
	add	v21.4s, v21.4s, v29.4s
	sub	v22.4s, v22.4s, v24.4s
	fmul	v21.4s, v25.4s, v21.4s
	shl	v22.4s, v22.4s, #23
	fcmgt	v19.4s, v17.4s, v19.4s
	add	v22.4s, v22.4s, v29.4s
	fmul	v21.4s, v21.4s, v22.4s
	bit	v21.16b, v2.16b, v23.16b
	orn	v19.16b, v19.16b, v20.16b
	bic	v20.16b, v18.16b, v20.16b
	bic	v19.16b, v21.16b, v19.16b
	orr	v19.16b, v19.16b, v20.16b
	fadd	s0, s0, s19
	add	x8, x8, #1
	cmp	x19, x8
	str	s19, [x22, x9]
	b.ne	.LBB2_653
.LBB2_654:                              //   in Loop: Header=BB2_638 Depth=3
	cmp	w19, #1
	b.lt	.LBB2_636
// %bb.655:                             //   in Loop: Header=BB2_638 Depth=3
	cmp	w19, #8
	b.hs	.LBB2_657
// %bb.656:                             //   in Loop: Header=BB2_638 Depth=3
	mov	x8, xzr
	b	.LBB2_663
.LBB2_657:                              //   in Loop: Header=BB2_638 Depth=3
	dup	v1.4s, v0.s[0]
	ldr	x8, [sp, #760]                  // 8-byte Folded Reload
	cbz	x8, .LBB2_660
// %bb.658:                             //   in Loop: Header=BB2_638 Depth=3
	mov	x8, xzr
	ldr	x9, [sp, #632]                  // 8-byte Folded Reload
	mov	x10, x28
.LBB2_659:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_638 Depth=3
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
	b.ne	.LBB2_659
.LBB2_660:                              //   in Loop: Header=BB2_638 Depth=3
	ldr	x9, [sp, #720]                  // 8-byte Folded Reload
	tbz	w9, #0, .LBB2_662
// %bb.661:                             //   in Loop: Header=BB2_638 Depth=3
	add	x9, sp, #1624
	add	x9, x9, x6, lsl #12
	add	x8, x9, x8, lsl #2
	ldp	q2, q3, [x8]
	fdiv	v2.4s, v2.4s, v1.4s
	fdiv	v1.4s, v3.4s, v1.4s
	stp	q2, q1, [x8]
.LBB2_662:                              //   in Loop: Header=BB2_638 Depth=3
	ldr	x8, [sp, #768]                  // 8-byte Folded Reload
	cmp	x8, x19
	b.eq	.LBB2_664
.LBB2_663:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_638 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	lsl	x9, x8, #2
	ldr	s1, [x22, x9]
	fdiv	s1, s1, s0
	str	s1, [x22, x9]
	add	x8, x8, #1
	cmp	x19, x8
	b.ne	.LBB2_663
.LBB2_664:                              //   in Loop: Header=BB2_638 Depth=3
	ldr	w8, [sp, #940]                  // 4-byte Folded Reload
	cbnz	w8, .LBB2_637
// %bb.665:                             //   in Loop: Header=BB2_638 Depth=3
	ldr	x8, [x20]
	ldr	x9, [sp, #912]                  // 8-byte Folded Reload
	add	x9, x6, x9
	madd	x10, x9, x2, x0
	ldr	w9, [x20, #76]
	sxtw	x11, w9
	mul	x10, x10, x11
	cmp	w19, #8
	b.lo	.LBB2_668
// %bb.666:                             //   in Loop: Header=BB2_638 Depth=3
	add	x12, sp, #1624
	add	x12, x12, x6, lsl #12
	add	x13, x12, x19, lsl #2
	add	x14, x8, x10, lsl #2
	cmp	x14, x13
	b.hs	.LBB2_676
// %bb.667:                             //   in Loop: Header=BB2_638 Depth=3
	ldr	x13, [sp, #992]                 // 8-byte Folded Reload
	madd	x13, x4, x6, x13
	add	x14, x8, x19, lsl #2
	madd	x13, x13, x11, x14
	cmp	x13, x12
	b.ls	.LBB2_676
.LBB2_668:                              //   in Loop: Header=BB2_638 Depth=3
	mov	x12, xzr
.LBB2_669:                              //   in Loop: Header=BB2_638 Depth=3
	mov	x13, x12
	cbz	x1, .LBB2_672
// %bb.670:                             //   in Loop: Header=BB2_638 Depth=3
	madd	x14, x5, x11, x8
	mov	x15, x1
	mov	x13, x12
.LBB2_671:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_638 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	lsl	x16, x13, #2
	ldr	s0, [x22, x16]
	str	s0, [x14, x16]
	add	x13, x13, #1
	subs	x15, x15, #1
	b.ne	.LBB2_671
.LBB2_672:                              //   in Loop: Header=BB2_638 Depth=3
	mvn	x12, x12
	add	x12, x12, x19
	cmp	x12, #3
	b.lo	.LBB2_684
// %bb.673:                             //   in Loop: Header=BB2_638 Depth=3
	sub	x12, x19, x13
	madd	x11, x5, x11, x8
	lsl	x13, x13, #2
.LBB2_674:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_638 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	add	x14, x22, x13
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
	b.ne	.LBB2_674
	b	.LBB2_684
.LBB2_675:                              //   in Loop: Header=BB2_638 Depth=3
	mov	w11, wzr
	ldr	x8, [x20]
	ldr	x9, [sp, #912]                  // 8-byte Folded Reload
	add	x9, x6, x9
	madd	x9, x9, x2, x0
	ldrsw	x12, [x20, #76]
	mul	x10, x9, x12
	mov	w9, w12
	cmp	w11, w9
	b.ge	.LBB2_637
	b	.LBB2_685
.LBB2_676:                              //   in Loop: Header=BB2_638 Depth=3
	ldr	x12, [sp, #760]                 // 8-byte Folded Reload
	cmp	x12, #24
	madd	x12, x5, x11, x8
	b.hs	.LBB2_678
// %bb.677:                             //   in Loop: Header=BB2_638 Depth=3
	mov	x13, xzr
	b	.LBB2_680
.LBB2_678:                              //   in Loop: Header=BB2_638 Depth=3
	mov	x14, xzr
	mov	x13, xzr
	add	x15, x12, #64
	ldr	x16, [sp, #552]                 // 8-byte Folded Reload
.LBB2_679:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_638 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	add	x17, x22, x14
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
	b.ne	.LBB2_679
.LBB2_680:                              //   in Loop: Header=BB2_638 Depth=3
	ldr	x14, [sp, #616]                 // 8-byte Folded Reload
	cbz	x14, .LBB2_683
// %bb.681:                             //   in Loop: Header=BB2_638 Depth=3
	lsl	x13, x13, #2
	ldr	x14, [sp, #616]                 // 8-byte Folded Reload
.LBB2_682:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_638 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	add	x15, x22, x13
	ldp	q0, q1, [x15]
	add	x15, x12, x13
	stp	q0, q1, [x15]
	subs	x14, x14, #1
	add	x13, x13, #32
	b.ne	.LBB2_682
.LBB2_683:                              //   in Loop: Header=BB2_638 Depth=3
	ldr	x12, [sp, #768]                 // 8-byte Folded Reload
	cmp	x12, x19
	mov	w17, #43579
	movk	w17, #16312, lsl #16
	ldr	x0, [sp, #856]                  // 8-byte Folded Reload
	b.ne	.LBB2_669
.LBB2_684:                              //   in Loop: Header=BB2_638 Depth=3
	mov	w11, w19
	ldr	x13, [sp, #784]                 // 8-byte Folded Reload
	cmp	w11, w9
	b.ge	.LBB2_637
.LBB2_685:                              //   in Loop: Header=BB2_638 Depth=3
	add	x10, x10, w11, uxtw
	add	x0, x8, x10, lsl #2
	mvn	w8, w11
	add	w8, w9, w8
	lsl	x8, x8, #2
	add	x2, x8, #4
	mov	w1, wzr
	str	x26, [sp, #1056]                // 8-byte Folded Spill
	mov	x26, x5
	str	x6, [sp, #1072]                 // 8-byte Folded Spill
	bl	memset
	ldr	x6, [sp, #1072]                 // 8-byte Folded Reload
	mov	x5, x26
	ldr	x26, [sp, #1056]                // 8-byte Folded Reload
	ldr	x4, [sp, #1024]                 // 8-byte Folded Reload
	ldr	x3, [sp, #712]                  // 8-byte Folded Reload
	ldr	x2, [sp, #728]                  // 8-byte Folded Reload
	ldr	x0, [sp, #856]                  // 8-byte Folded Reload
	mov	w17, #43579
	movk	w17, #16312, lsl #16
	movi	v11.4s, #67, lsl #24
	movi	v10.4s, #191, lsl #24
	movi	v9.4s, #63, lsl #24
	mvni	v8.4s, #127, msl #16
	ldp	q31, q30, [sp, #640]            // 32-byte Folded Reload
	ldr	x13, [sp, #784]                 // 8-byte Folded Reload
	ldr	x1, [sp, #688]                  // 8-byte Folded Reload
	ldr	q29, [sp, #736]                 // 16-byte Folded Reload
	b	.LBB2_637
.LBB2_686:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	w8, [sp, #576]                  // 4-byte Folded Reload
	tbnz	w8, #0, .LBB2_471
// %bb.687:                             //   in Loop: Header=BB2_473 Depth=2
	ldr	w8, [sp, #520]                  // 4-byte Folded Reload
	tbnz	w8, #0, .LBB2_472
// %bb.688:                             //   in Loop: Header=BB2_473 Depth=2
	mov	x8, xzr
	ldr	w14, [x20, #72]
	add	w9, w0, #1
	add	x10, sp, #1624
	ldr	x11, [sp, #568]                 // 8-byte Folded Reload
	ldr	x15, [sp, #592]                 // 8-byte Folded Reload
                                        // kill: def $w15 killed $w15 killed $x15 def $x15
	ldr	w13, [sp, #584]                 // 4-byte Folded Reload
	mov	w12, w19
	cbnz	w13, .LBB2_690
	b	.LBB2_696
.LBB2_689:                              //   in Loop: Header=BB2_473 Depth=2
	add	x8, x8, #1
	ldr	w15, [x20, #44]
	add	x10, x10, #1, lsl #12           // =4096
	add	x11, x11, #1, lsl #12           // =4096
	ldr	w13, [x20, #100]
	mov	w12, w19
	cbz	w13, .LBB2_696
.LBB2_690:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	w16, [x20, #52]
	add	w13, w9, w16
	cmp	w13, w19
	mov	w12, w19
	b.ge	.LBB2_696
// %bb.691:                             //   in Loop: Header=BB2_473 Depth=2
	ldr	w12, [sp, #680]                 // 4-byte Folded Reload
	add	w12, w16, w12
	sxtw	x12, w12
.LBB2_692:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	ldr	s0, [x10, x12, lsl #2]
	fcmp	s0, #0.0
	b.ne	.LBB2_695
// %bb.693:                             //   in Loop: Header=BB2_692 Depth=3
	add	x12, x12, #1
	cmp	x12, x27
	b.lt	.LBB2_692
// %bb.694:                             //   in Loop: Header=BB2_473 Depth=2
	mov	w12, w13
	b	.LBB2_696
.LBB2_695:                              //   in Loop: Header=BB2_473 Depth=2
	mov	w12, w19
	cmp	w14, #1
	b.ge	.LBB2_697
	b	.LBB2_709
.LBB2_696:                              //   in Loop: Header=BB2_473 Depth=2
	cmp	w14, #1
	b.lt	.LBB2_709
.LBB2_697:                              //   in Loop: Header=BB2_473 Depth=2
	mov	x13, xzr
	ldr	x16, [x20]
	ldr	x17, [sp, #912]                 // 8-byte Folded Reload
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
	b	.LBB2_700
.LBB2_698:                              //   in Loop: Header=BB2_700 Depth=3
	movi	v0.2d, #0000000000000000
.LBB2_699:                              //   in Loop: Header=BB2_700 Depth=3
	lsl	x0, x13, #2
	add	x13, x13, #4
	str	q0, [x14, x0]
	ldrsw	x0, [x20, #72]
	cmp	x13, x0
	b.ge	.LBB2_708
.LBB2_700:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_704 Depth 4
                                        //         Child Loop BB2_707 Depth 4
	cmp	w12, #1
	b.lt	.LBB2_698
// %bb.701:                             //   in Loop: Header=BB2_700 Depth=3
	ldr	x1, [x20, #24]
	ldrsw	x2, [x20, #60]
	cmp	x15, #3
	lsl	x0, x2, #2
	b.hs	.LBB2_703
// %bb.702:                             //   in Loop: Header=BB2_700 Depth=3
	mov	x4, xzr
	movi	v0.2d, #0000000000000000
	cbnz	x16, .LBB2_706
	b	.LBB2_699
.LBB2_703:                              //   in Loop: Header=BB2_700 Depth=3
	mov	x3, xzr
	lsl	x4, x2, #3
	add	x5, x1, x13, lsl #2
	lsl	x6, x2, #4
	add	x7, x2, x2, lsl #1
	lsl	x7, x7, #2
	movi	v0.2d, #0000000000000000
	mov	x22, x11
.LBB2_704:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_700 Depth=3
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
	b.ne	.LBB2_704
// %bb.705:                             //   in Loop: Header=BB2_700 Depth=3
	neg	x4, x3
	cbz	x16, .LBB2_699
.LBB2_706:                              //   in Loop: Header=BB2_700 Depth=3
	lsl	x3, x4, #2
	madd	x2, x4, x2, x13
	add	x1, x1, x2, lsl #2
	mov	x2, x16
.LBB2_707:                              //   Parent Loop BB2_469 Depth=1
                                        //     Parent Loop BB2_473 Depth=2
                                        //       Parent Loop BB2_700 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	q1, [x1]
	ldr	s2, [x10, x3]
	fmla	v0.4s, v1.4s, v2.s[0]
	add	x3, x3, #4
	add	x1, x1, x0
	subs	x2, x2, #1
	b.ne	.LBB2_707
	b	.LBB2_699
.LBB2_708:                              //   in Loop: Header=BB2_473 Depth=2
	mov	w14, w0
	ldr	x0, [sp, #856]                  // 8-byte Folded Reload
.LBB2_709:                              //   in Loop: Header=BB2_473 Depth=2
	ldr	x12, [sp, #776]                 // 8-byte Folded Reload
	cmp	x8, x12
	b.ne	.LBB2_689
	b	.LBB2_472
.LBB2_710:                              //   in Loop: Header=BB2_469 Depth=1
	ldr	x14, [sp, #488]                 // 8-byte Folded Reload
	ldr	w12, [sp, #480]                 // 4-byte Folded Reload
	mov	w13, #4
.LBB2_711:                              //   in Loop: Header=BB2_469 Depth=1
	ldr	x9, [sp, #472]                  // 8-byte Folded Reload
	add	x14, x14, x9
	ldr	x9, [sp, #464]                  // 8-byte Folded Reload
	cmp	x14, x9
	b.ge	.LBB2_713
// %bb.712:                             //   in Loop: Header=BB2_469 Depth=1
	ldr	w9, [x20, #40]
	ldr	w10, [sp, #456]                 // 4-byte Folded Reload
	sub	w12, w12, w10
	ldr	x11, [sp, #608]                 // 8-byte Folded Reload
	add	w10, w11, w10
	b	.LBB2_469
.LBB2_713:
	add	sp, sp, #8, lsl #12             // =32768
	add	sp, sp, #1632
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
	.asciz	"attn_out_u8v2.bin"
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
	.asciz	"[8-unit path active var2]\n"
	.size	.L.str.6, 27

	.section	".note.GNU-stack","",@progbits
	.addrsig
	.addrsig_sym worker
	.addrsig_sym mtx
	.addrsig_sym cv
