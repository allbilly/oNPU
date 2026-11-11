	.text
	.file	"proj_bench.c"
	.section	.rodata.cst8,"aM",@progbits,8
	.p2align	3                               // -- Begin function main
.LCPI0_0:
	.xword	0x3faeb851eb851eb8              // double 0.059999999999999998
	.text
	.globl	main
	.p2align	4
	.type	main,@function
main:                                   // @main
	.cfi_startproc
// %bb.0:
	sub	sp, sp, #448
	str	d12, [sp, #304]                 // 8-byte Folded Spill
	stp	d11, d10, [sp, #320]            // 16-byte Folded Spill
	stp	d9, d8, [sp, #336]              // 16-byte Folded Spill
	stp	x29, x30, [sp, #352]            // 16-byte Folded Spill
	stp	x28, x27, [sp, #368]            // 16-byte Folded Spill
	stp	x26, x25, [sp, #384]            // 16-byte Folded Spill
	stp	x24, x23, [sp, #400]            // 16-byte Folded Spill
	stp	x22, x21, [sp, #416]            // 16-byte Folded Spill
	stp	x20, x19, [sp, #432]            // 16-byte Folded Spill
	add	x29, sp, #352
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
	.cfi_offset b12, -144
	cmp	w0, #2
	b.lt	.LBB0_2
// %bb.1:
	ldr	x0, [x1, #8]
	adrp	x1, .L.str
	add	x1, x1, :lo12:.L.str
	bl	strcmp
	cmp	w0, #0
	cset	w8, eq
	str	w8, [sp, #12]                   // 4-byte Folded Spill
	b	.LBB0_3
.LBB0_2:
	str	wzr, [sp, #12]                  // 4-byte Folded Spill
.LBB0_3:
	adrp	x19, worker
	add	x19, x19, :lo12:worker
	sub	x20, x29, #88
	sub	x0, x29, #88
	mov	x1, xzr
	mov	x2, x19
	mov	x3, xzr
	bl	pthread_create
	add	x0, x20, #8
	mov	x1, xzr
	mov	x2, x19
	mov	w3, #1
	bl	pthread_create
	add	x0, x20, #16
	mov	x1, xzr
	mov	x2, x19
	mov	w3, #2
	bl	pthread_create
	add	x0, x20, #24
	mov	x1, xzr
	mov	x2, x19
	mov	w3, #3
	bl	pthread_create
	mov	x26, xzr
	adrp	x20, .L__const.main.cfgs
	add	x20, x20, :lo12:.L__const.main.cfgs
	mov	x21, #281474972516352
	movk	x21, #16863, lsl #48
	fmov	d11, #-0.50000000
	adrp	x8, .LCPI0_0
	ldr	d12, [x8, :lo12:.LCPI0_0]
	b	.LBB0_5
.LBB0_4:                                //   in Loop: Header=BB0_5 Depth=1
	mov	x0, x22
	bl	free
	ldur	x0, [x29, #-40]                 // 8-byte Folded Reload
	bl	free
	ldr	x0, [sp, #40]                   // 8-byte Folded Reload
	bl	free
	ldr	x0, [sp, #48]                   // 8-byte Folded Reload
	bl	free
	mov	x0, x27
	bl	free
	ldr	x0, [sp, #32]                   // 8-byte Folded Reload
	bl	free
	mov	x0, x24
	bl	free
	mov	x0, x19
	bl	free
	mov	x0, x25
	bl	free
	mov	x0, x28
	bl	free
	cmp	x26, #4
	b.eq	.LBB0_22
.LBB0_5:                                // =>This Loop Header: Depth=1
                                        //     Child Loop BB0_7 Depth 2
                                        //     Child Loop BB0_10 Depth 2
                                        //     Child Loop BB0_16 Depth 2
                                        //     Child Loop BB0_19 Depth 2
	add	x23, x20, x26, lsl #5
	ldrsw	x24, [x23]
	ldp	w8, w19, [x23, #8]
                                        // kill: def $w19 killed $w19 def $x19
	sxtw	x19, w19
	ldrsw	x20, [x23, #16]
	cmp	x26, #2
	mov	w9, #125
	csel	w25, w9, w8, eq
	mul	x8, x19, x24
	mul	x27, x8, x20
	str	x26, [sp, #56]                  // 8-byte Folded Spill
	add	x26, x26, #1
	lsl	x0, x27, #1
	bl	malloc
	str	x0, [sp, #64]                   // 8-byte Folded Spill
	str	x26, [sp, #16]                  // 8-byte Folded Spill
	mov	w0, w26
	bl	srand
	cbz	x27, .LBB0_8
// %bb.6:                               //   in Loop: Header=BB0_5 Depth=1
	ldr	x26, [sp, #64]                  // 8-byte Folded Reload
.LBB0_7:                                //   Parent Loop BB0_5 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	bl	rand
	scvtf	d0, w0
	fmov	d1, x21
	fdiv	d0, d0, d1
	fadd	d0, d0, d11
	fmul	d0, d0, d12
	fcvt	h0, d0
	str	h0, [x26], #2
	subs	x27, x27, #1
	b.ne	.LBB0_7
.LBB0_8:                                //   in Loop: Header=BB0_5 Depth=1
	ldrsw	x28, [x23, #4]
	mul	x23, x28, x24
	mul	x26, x23, x19
	lsl	x0, x26, #2
	bl	malloc
	stur	x0, [x29, #-40]                 // 8-byte Folded Spill
	ldr	x8, [sp, #56]                   // 8-byte Folded Reload
	add	w0, w8, #7
	bl	srand
	cbz	x26, .LBB0_11
// %bb.9:                               //   in Loop: Header=BB0_5 Depth=1
	ldur	x27, [x29, #-40]                // 8-byte Folded Reload
.LBB0_10:                               //   Parent Loop BB0_5 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	bl	rand
	scvtf	d0, w0
	fmov	d1, x21
	fdiv	d0, d0, d1
	fadd	d0, d0, d11
	fadd	d0, d0, d0
	fcvt	s0, d0
	str	s0, [x27], #4
	subs	x26, x26, #1
	b.ne	.LBB0_10
.LBB0_11:                               //   in Loop: Header=BB0_5 Depth=1
	mul	x23, x23, x20
	mov	x0, x23
	mov	w1, #4
	bl	calloc
	mov	x26, x0
	mov	x0, x23
	mov	w1, #4
	bl	calloc
	mov	x27, x0
	mov	x0, x23
	mov	w1, #4
	bl	calloc
	mov	x22, x0
	str	x0, [sp, #24]                   // 8-byte Folded Spill
	mov	x0, x23
	mov	w1, #4
	bl	calloc
	ldur	x8, [x29, #-40]                 // 8-byte Folded Reload
	stp	x26, x8, [x29, #-136]
	ldr	x9, [sp, #64]                   // 8-byte Folded Reload
	stur	x9, [x29, #-120]
	stp	w24, w28, [x29, #-112]
	stp	w25, w19, [x29, #-104]
	stp	w20, wzr, [x29, #-96]
	stp	x27, x8, [sp, #168]
	str	x9, [sp, #184]
	stp	w24, w28, [sp, #192]
	stp	w25, w19, [sp, #200]
	stp	w20, wzr, [sp, #208]
	stp	x22, x8, [sp, #120]
	str	x9, [sp, #136]
	stp	w24, w28, [sp, #144]
	stp	w25, w19, [sp, #152]
	stp	w20, wzr, [sp, #160]
	stp	x0, x8, [sp, #72]
	mov	x22, x0
	str	x9, [sp, #88]
	stp	w24, w28, [sp, #96]
	stp	w25, w19, [sp, #104]
	stp	w20, wzr, [sp, #112]
	sub	x0, x29, #136
	mov	w1, wzr
	mov	w2, #4
	bl	project_part
	add	x0, sp, #168
	mov	w1, wzr
	mov	w2, #4
	bl	project_part_blocked
	add	x0, sp, #120
	mov	w1, wzr
	mov	w2, #4
	bl	project_part_blocked8
	add	x0, sp, #72
	mov	w1, wzr
	mov	w2, #4
	bl	project_part_blocked8b
	sub	x0, x29, #136
	mov	w1, #1
	mov	w2, #4
	bl	project_part
	add	x0, sp, #168
	mov	w1, #1
	mov	w2, #4
	bl	project_part_blocked
	add	x0, sp, #120
	mov	w1, #1
	mov	w2, #4
	bl	project_part_blocked8
	add	x0, sp, #72
	mov	w1, #1
	mov	w2, #4
	bl	project_part_blocked8b
	sub	x0, x29, #136
	mov	w1, #2
	mov	w2, #4
	bl	project_part
	add	x0, sp, #168
	mov	w1, #2
	mov	w2, #4
	bl	project_part_blocked
	add	x0, sp, #120
	mov	w1, #2
	mov	w2, #4
	bl	project_part_blocked8
	add	x0, sp, #72
	mov	w1, #2
	mov	w2, #4
	bl	project_part_blocked8b
	sub	x0, x29, #136
	mov	w1, #3
	mov	w2, #4
	bl	project_part
	add	x0, sp, #168
	mov	w1, #3
	mov	w2, #4
	bl	project_part_blocked
	add	x0, sp, #120
	mov	w1, #3
	mov	w2, #4
	bl	project_part_blocked8
	add	x0, sp, #72
	mov	w1, #3
	mov	w2, #4
	bl	project_part_blocked8b
	lsl	x20, x23, #2
	mov	x0, x20
	bl	malloc
	mov	x24, x0
	str	x26, [sp, #40]                  // 8-byte Folded Spill
	mov	x1, x26
	mov	x2, x20
	bl	memcpy
	mov	x0, x20
	bl	malloc
	mov	x19, x0
	str	x27, [sp, #48]                  // 8-byte Folded Spill
	mov	x1, x27
	ldr	x27, [sp, #24]                  // 8-byte Folded Reload
	mov	x2, x20
	bl	memcpy
	mov	x0, x20
	bl	malloc
	mov	x25, x0
	mov	x1, x27
	mov	x2, x20
	bl	memcpy
	mov	x0, x20
	bl	malloc
	mov	x28, x0
	mov	x1, x22
	str	x22, [sp, #32]                  // 8-byte Folded Spill
	mov	x2, x20
	bl	memcpy
	cbz	x23, .LBB0_14
// %bb.12:                              //   in Loop: Header=BB0_5 Depth=1
	cmp	x23, #8
	b.hs	.LBB0_15
// %bb.13:                              //   in Loop: Header=BB0_5 Depth=1
	mov	x8, xzr
	mov	w4, wzr
	mov	w3, wzr
	mov	w2, wzr
	adrp	x20, .L__const.main.cfgs
	add	x20, x20, :lo12:.L__const.main.cfgs
	ldr	x26, [sp, #16]                  // 8-byte Folded Reload
	ldp	x15, x22, [sp, #56]             // 16-byte Folded Reload
	b	.LBB0_18
.LBB0_14:                               //   in Loop: Header=BB0_5 Depth=1
	mov	w2, wzr
	mov	w3, wzr
	mov	w4, wzr
	adrp	x20, .L__const.main.cfgs
	add	x20, x20, :lo12:.L__const.main.cfgs
	ldr	x26, [sp, #16]                  // 8-byte Folded Reload
	ldp	x15, x22, [sp, #56]             // 16-byte Folded Reload
	b	.LBB0_20
.LBB0_15:                               //   in Loop: Header=BB0_5 Depth=1
	and	x8, x23, #0xfffffffffffffff8
	add	x9, x24, #16
	movi	v0.2d, #0000000000000000
	add	x10, x19, #16
	add	x11, x25, #16
	movi	v1.2d, #0000000000000000
	add	x12, x28, #16
	mov	x13, x8
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
.LBB0_16:                               //   Parent Loop BB0_5 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldur	q6, [x9, #-16]
	ldur	q7, [x10, #-16]
	ldur	q16, [x11, #-16]
	ldur	q17, [x12, #-16]
	cmeq	v7.4s, v6.4s, v7.4s
	cmeq	v16.4s, v6.4s, v16.4s
	cmeq	v6.4s, v6.4s, v17.4s
	ldr	q17, [x9], #32
	mvn	v7.16b, v7.16b
	sub	v4.4s, v4.4s, v7.4s
	ldr	q7, [x10], #32
	cmeq	v7.4s, v17.4s, v7.4s
	mvn	v7.16b, v7.16b
	sub	v5.4s, v5.4s, v7.4s
	ldr	q7, [x11], #32
	mvn	v16.16b, v16.16b
	sub	v2.4s, v2.4s, v16.4s
	ldr	q16, [x12], #32
	cmeq	v7.4s, v17.4s, v7.4s
	mvn	v7.16b, v7.16b
	mvn	v6.16b, v6.16b
	sub	v3.4s, v3.4s, v7.4s
	cmeq	v7.4s, v17.4s, v16.4s
	mvn	v7.16b, v7.16b
	sub	v0.4s, v0.4s, v6.4s
	sub	v1.4s, v1.4s, v7.4s
	subs	x13, x13, #8
	b.ne	.LBB0_16
// %bb.17:                              //   in Loop: Header=BB0_5 Depth=1
	add	v4.4s, v5.4s, v4.4s
	add	v2.4s, v3.4s, v2.4s
	addv	s3, v4.4s
	add	v0.4s, v1.4s, v0.4s
	addv	s1, v2.4s
	addv	s0, v0.4s
	fmov	w2, s3
	fmov	w3, s1
	fmov	w4, s0
	cmp	x23, x8
	adrp	x20, .L__const.main.cfgs
	add	x20, x20, :lo12:.L__const.main.cfgs
	ldr	x26, [sp, #16]                  // 8-byte Folded Reload
	ldp	x15, x22, [sp, #56]             // 16-byte Folded Reload
	b.eq	.LBB0_20
.LBB0_18:                               //   in Loop: Header=BB0_5 Depth=1
	sub	x9, x23, x8
	lsl	x12, x8, #2
	add	x8, x28, x12
	add	x10, x25, x12
	add	x11, x19, x12
	add	x12, x24, x12
.LBB0_19:                               //   Parent Loop BB0_5 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	w13, [x12], #4
	ldr	w14, [x11], #4
	cmp	w13, w14
	cinc	w2, w2, ne
	ldr	w14, [x10], #4
	cmp	w13, w14
	cinc	w3, w3, ne
	ldr	w14, [x8], #4
	cmp	w13, w14
	cinc	w4, w4, ne
	subs	x9, x9, #1
	b.ne	.LBB0_19
.LBB0_20:                               //   in Loop: Header=BB0_5 Depth=1
	add	x8, x20, x15, lsl #5
	ldr	x1, [x8, #24]
	adrp	x0, .L.str.5
	add	x0, x0, :lo12:.L.str.5
	bl	printf
	ldr	w8, [sp, #12]                   // 4-byte Folded Reload
	tbnz	w8, #0, .LBB0_4
// %bb.21:                              //   in Loop: Header=BB0_5 Depth=1
	sub	x1, x29, #136
	adrp	x0, project_part
	add	x0, x0, :lo12:project_part
	bl	bench
	fmov	d8, d0
	add	x1, sp, #168
	adrp	x0, project_part_blocked
	add	x0, x0, :lo12:project_part_blocked
	bl	bench
	fmov	d9, d0
	add	x1, sp, #120
	adrp	x0, project_part_blocked8
	add	x0, x0, :lo12:project_part_blocked8
	bl	bench
	fmov	d10, d0
	add	x1, sp, #72
	adrp	x0, project_part_blocked8b
	add	x0, x0, :lo12:project_part_blocked8b
	bl	bench
	fmov	d3, d0
	fsub	d0, d10, d9
	fdiv	d0, d0, d9
	mov	x8, #4636737291354636288
	fmov	d1, x8
	fmul	d2, d0, d1
	fsub	d0, d3, d9
	fdiv	d0, d0, d9
	fmul	d4, d0, d1
	adrp	x0, .L.str.6
	add	x0, x0, :lo12:.L.str.6
	fmov	d0, d9
	fmov	d1, d10
	fmov	d5, d8
	bl	printf
	b	.LBB0_4
.LBB0_22:
	adrp	x19, mtx
	add	x19, x19, :lo12:mtx
	mov	x0, x19
	bl	pthread_mutex_lock
	adrp	x8, stop
	mov	w9, #1
	strb	w9, [x8, :lo12:stop]
	adrp	x0, cv
	add	x0, x0, :lo12:cv
	bl	pthread_cond_broadcast
	mov	x0, x19
	bl	pthread_mutex_unlock
	ldur	x0, [x29, #-88]
	mov	x1, xzr
	bl	pthread_join
	ldur	x0, [x29, #-80]
	mov	x1, xzr
	bl	pthread_join
	ldur	x0, [x29, #-72]
	mov	x1, xzr
	bl	pthread_join
	ldur	x0, [x29, #-64]
	mov	x1, xzr
	bl	pthread_join
	mov	w0, wzr
	ldp	x20, x19, [sp, #432]            // 16-byte Folded Reload
	ldp	x22, x21, [sp, #416]            // 16-byte Folded Reload
	ldp	x24, x23, [sp, #400]            // 16-byte Folded Reload
	ldp	x26, x25, [sp, #384]            // 16-byte Folded Reload
	ldp	x28, x27, [sp, #368]            // 16-byte Folded Reload
	ldp	x29, x30, [sp, #352]            // 16-byte Folded Reload
	ldp	d9, d8, [sp, #336]              // 16-byte Folded Reload
	ldp	d11, d10, [sp, #320]            // 16-byte Folded Reload
	ldr	d12, [sp, #304]                 // 8-byte Folded Reload
	add	sp, sp, #448
	ret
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
	stp	x28, x27, [sp, #16]             // 16-byte Folded Spill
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
	.cfi_offset w27, -72
	.cfi_offset w28, -80
	.cfi_offset w30, -88
	.cfi_offset w29, -96
	mov	x19, x0
	mov	w24, wzr
	adrp	x22, gen
	adrp	x20, mtx
	add	x20, x20, :lo12:mtx
	adrp	x23, stop
	adrp	x25, cur_fn
	adrp	x26, cur_args
	adrp	x27, ack
	adrp	x21, cv
	add	x21, x21, :lo12:cv
.LBB1_1:                                // =>This Loop Header: Depth=1
                                        //     Child Loop BB1_2 Depth 2
	mov	x0, x20
	bl	pthread_mutex_lock
.LBB1_2:                                //   Parent Loop BB1_1 Depth=1
                                        // =>  This Inner Loop Header: Depth=2
	ldr	w8, [x22, :lo12:gen]
	ldrb	w28, [x23, :lo12:stop]
	cmp	w8, w24
	ccmp	w28, #0, #0, eq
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
	cbnz	w28, .LBB1_6
// %bb.5:                               //   in Loop: Header=BB1_1 Depth=1
	ldr	x8, [x25, :lo12:cur_fn]
	ldr	x0, [x26, :lo12:cur_args]
	mov	w1, w19
	mov	w2, #4
	blr	x8
	mov	x0, x20
	bl	pthread_mutex_lock
	ldr	w8, [x27, :lo12:ack]
	add	w8, w8, #1
	str	w8, [x27, :lo12:ack]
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
	ldp	x28, x27, [sp, #16]             // 16-byte Folded Reload
	ldp	x29, x30, [sp], #96             // 16-byte Folded Reload
	ret
.Lfunc_end1:
	.size	worker, .Lfunc_end1-worker
	.cfi_endproc
                                        // -- End function
	.p2align	4                               // -- Begin function project_part
	.type	project_part,@function
project_part:                           // @project_part
	.cfi_startproc
// %bb.0:
	stp	x20, x19, [sp, #-16]!           // 16-byte Folded Spill
	.cfi_def_cfa_offset 16
	.cfi_offset w19, -8
	.cfi_offset w20, -16
                                        // kill: def $w2 killed $w2 def $x2
                                        // kill: def $w1 killed $w1 def $x1
	ldr	w14, [x0, #24]
	cmp	w14, w1
	b.le	.LBB2_33
// %bb.1:
	sxtw	x8, w1
	sxtw	x9, w2
	ldr	w16, [x0, #32]
	mov	w10, #4
	mov	w11, #24
	mov	w12, #28
	mov	w13, #12
	b	.LBB2_4
.LBB2_2:                                //   in Loop: Header=BB2_4 Depth=1
	ldr	w14, [x0, #24]
.LBB2_3:                                //   in Loop: Header=BB2_4 Depth=1
	add	x8, x8, x9
	cmp	x8, w14, sxtw
	b.ge	.LBB2_33
.LBB2_4:                                // =>This Loop Header: Depth=1
                                        //     Child Loop BB2_8 Depth 2
                                        //       Child Loop BB2_10 Depth 3
                                        //         Child Loop BB2_13 Depth 4
	cmp	w16, #1
	b.lt	.LBB2_3
// %bb.5:                               //   in Loop: Header=BB2_4 Depth=1
	mov	x14, xzr
	ldr	w1, [x0, #40]
	b	.LBB2_8
.LBB2_6:                                //   in Loop: Header=BB2_8 Depth=2
	ldr	w16, [x0, #32]
.LBB2_7:                                //   in Loop: Header=BB2_8 Depth=2
	add	x14, x14, #4
	cmp	x14, w16, sxtw
	b.ge	.LBB2_2
.LBB2_8:                                //   Parent Loop BB2_4 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB2_10 Depth 3
                                        //         Child Loop BB2_13 Depth 4
	sub	w15, w16, w14
	cmp	w15, #4
	csel	w15, w15, w10, lt
	cmp	w1, #1
	b.lt	.LBB2_7
// %bb.9:                               //   in Loop: Header=BB2_8 Depth=2
	mov	x16, xzr
	ldr	x17, [x0, #8]
	ldrsw	x2, [x0, #28]
	ldr	w3, [x0, #36]
	sxtw	x4, w3
	madd	x2, x8, x2, x14
	mul	x2, x2, x4
	add	x17, x17, x2, lsl #2
                                        // kill: def $w3 killed $w3 killed $x3 def $x3
.LBB2_10:                               //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_8 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB2_13 Depth 4
                                        // kill: def $w1 killed $w1 killed $x1 def $x1
	sxtw	x1, w1
	cmp	w3, #1
	b.lt	.LBB2_17
// %bb.11:                              //   in Loop: Header=BB2_10 Depth=3
	mov	x2, xzr
	ldr	x7, [x0, #16]
	sxtw	x19, w3
	add	w4, w19, w19, lsl #1
	and	x3, x19, #0xffffffff
	add	x4, x17, w4, sxtw #2
	add	x5, x17, x19, lsl #3
	add	x6, x17, x19, lsl #2
	madd	x20, x8, x1, x16
	mul	x19, x20, x19
	add	x7, x7, x19, lsl #1
	movi	v3.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	b	.LBB2_13
.LBB2_12:                               //   in Loop: Header=BB2_13 Depth=4
	ldr	s5, [x17, x2, lsl #2]
	fmla	v3.4s, v4.4s, v5.s[0]
	add	x2, x2, #1
	cmp	x3, x2
	b.eq	.LBB2_18
.LBB2_13:                               //   Parent Loop BB2_4 Depth=1
                                        //     Parent Loop BB2_8 Depth=2
                                        //       Parent Loop BB2_10 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	d4, [x7, x2, lsl #3]
	fcvtl	v4.4s, v4.4h
	cmp	w15, #2
	b.lt	.LBB2_12
// %bb.14:                              //   in Loop: Header=BB2_13 Depth=4
	ldr	s5, [x6, x2, lsl #2]
	fmla	v2.4s, v4.4s, v5.s[0]
	cmp	w15, #2
	b.eq	.LBB2_12
// %bb.15:                              //   in Loop: Header=BB2_13 Depth=4
	ldr	s5, [x5, x2, lsl #2]
	fmla	v1.4s, v4.4s, v5.s[0]
	cmp	w15, #4
	b.lo	.LBB2_12
// %bb.16:                              //   in Loop: Header=BB2_13 Depth=4
	ldr	s5, [x4, x2, lsl #2]
	fmla	v0.4s, v4.4s, v5.s[0]
	b	.LBB2_12
.LBB2_17:                               //   in Loop: Header=BB2_10 Depth=3
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
.LBB2_18:                               //   in Loop: Header=BB2_10 Depth=3
	ldr	w2, [x0, #44]
	cmp	w2, #0
	csel	x2, x12, x11, eq
	ldrsw	x2, [x0, x2]
	csel	x3, x8, x14, eq
	sxtw	x3, w3
	mul	x2, x3, x2
	csel	x3, x14, x8, eq
	add	x2, x2, w3, sxtw
	madd	x1, x2, x1, x16
	ldr	x2, [x0]
	add	x1, x2, x1, lsl #2
	str	q3, [x1]
	cmp	w15, #1
	b.le	.LBB2_31
// %bb.19:                              //   in Loop: Header=BB2_10 Depth=3
	ldr	w2, [x0, #44]
	cbz	w2, .LBB2_21
// %bb.20:                              //   in Loop: Header=BB2_10 Depth=3
	ldrsw	x2, [x0, #24]
	ldrsw	x3, [x0, #40]
	mul	x2, x3, x2
	b	.LBB2_22
.LBB2_21:                               //   in Loop: Header=BB2_10 Depth=3
	ldrsw	x2, [x0, #40]
.LBB2_22:                               //   in Loop: Header=BB2_10 Depth=3
	lsl	x2, x2, #2
	str	q2, [x1, x2]
	cmp	w15, #3
	b.lo	.LBB2_31
// %bb.23:                              //   in Loop: Header=BB2_10 Depth=3
	ldr	w2, [x0, #44]
	cbz	w2, .LBB2_25
// %bb.24:                              //   in Loop: Header=BB2_10 Depth=3
	ldrsw	x2, [x0, #24]
	ldrsw	x3, [x0, #40]
	mul	x2, x3, x2
	b	.LBB2_26
.LBB2_25:                               //   in Loop: Header=BB2_10 Depth=3
	ldrsw	x2, [x0, #40]
.LBB2_26:                               //   in Loop: Header=BB2_10 Depth=3
	lsl	x2, x2, #3
	str	q1, [x1, x2]
	cmp	w15, #4
	b.lo	.LBB2_31
// %bb.27:                              //   in Loop: Header=BB2_10 Depth=3
	ldr	w2, [x0, #44]
	cbz	w2, .LBB2_29
// %bb.28:                              //   in Loop: Header=BB2_10 Depth=3
	ldrsw	x2, [x0, #24]
	ldrsw	x3, [x0, #40]
	mul	x2, x3, x2
	b	.LBB2_30
.LBB2_29:                               //   in Loop: Header=BB2_10 Depth=3
	ldrsw	x2, [x0, #40]
.LBB2_30:                               //   in Loop: Header=BB2_10 Depth=3
	mul	x2, x2, x13
	str	q0, [x1, x2]
.LBB2_31:                               //   in Loop: Header=BB2_10 Depth=3
	add	x16, x16, #4
	ldrsw	x1, [x0, #40]
	cmp	x16, x1
	b.ge	.LBB2_6
// %bb.32:                              //   in Loop: Header=BB2_10 Depth=3
	ldr	w3, [x0, #36]
	b	.LBB2_10
.LBB2_33:
	ldp	x20, x19, [sp], #16             // 16-byte Folded Reload
	ret
.Lfunc_end2:
	.size	project_part, .Lfunc_end2-project_part
	.cfi_endproc
                                        // -- End function
	.p2align	4                               // -- Begin function project_part_blocked
	.type	project_part_blocked,@function
project_part_blocked:                   // @project_part_blocked
	.cfi_startproc
// %bb.0:
	sub	sp, sp, #128
	stp	x29, x30, [sp, #32]             // 16-byte Folded Spill
	stp	x28, x27, [sp, #48]             // 16-byte Folded Spill
	stp	x26, x25, [sp, #64]             // 16-byte Folded Spill
	stp	x24, x23, [sp, #80]             // 16-byte Folded Spill
	stp	x22, x21, [sp, #96]             // 16-byte Folded Spill
	stp	x20, x19, [sp, #112]            // 16-byte Folded Spill
	.cfi_def_cfa_offset 128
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
                                        // kill: def $w2 killed $w2 def $x2
                                        // kill: def $w1 killed $w1 def $x1
	ldr	w11, [x0, #24]
	cmp	w11, w1
	b.le	.LBB3_53
// %bb.1:
	sxtw	x8, w1
	sxtw	x9, w2
	str	x9, [sp, #24]                   // 8-byte Folded Spill
	ldr	w22, [x0, #40]
	sbfiz	x10, x1, #2, #32
	sbfiz	x9, x2, #2, #32
	str	x9, [sp, #16]                   // 8-byte Folded Spill
	ldr	w9, [x0, #32]
	sbfiz	x12, x1, #1, #32
	sbfiz	x13, x2, #1, #32
	str	x13, [sp, #8]                   // 8-byte Folded Spill
	mov	w14, #8
	mov	w15, #24
	mov	w16, #28
	mov	w17, #12
	mov	w13, w22
	b	.LBB3_4
.LBB3_2:                                //   in Loop: Header=BB3_4 Depth=1
	ldr	w11, [x0, #24]
	mov	w13, w22
.LBB3_3:                                //   in Loop: Header=BB3_4 Depth=1
	ldr	x1, [sp, #24]                   // 8-byte Folded Reload
	add	x8, x8, x1
	ldr	x1, [sp, #16]                   // 8-byte Folded Reload
	add	x10, x10, x1
	ldr	x1, [sp, #8]                    // 8-byte Folded Reload
	add	x12, x12, x1
	cmp	x8, w11, sxtw
	b.ge	.LBB3_53
.LBB3_4:                                // =>This Loop Header: Depth=1
                                        //     Child Loop BB3_6 Depth 2
                                        //       Child Loop BB3_10 Depth 3
	cmp	w9, #1
	b.lt	.LBB3_3
// %bb.5:                               //   in Loop: Header=BB3_4 Depth=1
	mov	x2, xzr
	mov	x3, xzr
	sxtw	x11, w13
	ldr	w13, [x0, #36]
	sxtw	x5, w13
	ldp	x4, x6, [x0, #8]
	ldrsw	x7, [x0, #28]
	mul	x19, x10, x5
	madd	x4, x19, x7, x4
	mul	x11, x12, x11
	madd	x5, x11, x5, x6
	mov	w11, w13
.LBB3_6:                                //   Parent Loop BB3_4 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB3_10 Depth 3
	sub	w13, w9, w3
	cmp	w13, #8
	csel	w6, w13, w14, lt
	cmp	w22, #1
	b.lt	.LBB3_51
// %bb.7:                               //   in Loop: Header=BB3_6 Depth=2
	mov	x7, xzr
	mov	x19, xzr
	mov	w9, w11
	sxtw	x9, w9
	mul	x9, x2, x9
	add	x20, x4, x9
	mov	w21, #8
	cmp	w11, #1
	b.lt	.LBB3_18
.LBB3_8:                                //   in Loop: Header=BB3_6 Depth=2
	mov	x23, xzr
	sxtw	x13, w11
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	lsl	w9, w13, #1
	lsl	w11, w13, #2
	lsl	w24, w13, #3
	add	w29, w9, w13
	add	w25, w11, w13
	sub	w24, w24, w13
	add	x24, x20, w24, sxtw #2
	add	x25, x20, w25, sxtw #2
	lsl	w27, w29, #1
	and	x26, x13, #0xffffffff
	add	x27, x20, w27, sxtw #2
	movi	v21.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	add	x28, x20, w11, sxtw #2
	movi	v19.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	add	x29, x20, w29, sxtw #2
	add	x30, x20, w9, sxtw #2
	add	x9, x20, x13, lsl #2
	madd	x11, x7, x13, x5
	movi	v17.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	madd	x13, x21, x13, x5
	movi	v5.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	b	.LBB3_10
.LBB3_9:                                //   in Loop: Header=BB3_10 Depth=3
	fmla	v22.4s, v24.4s, v26.s[0]
	fmla	v23.4s, v25.4s, v26.s[0]
	add	x23, x23, #1
	cmp	x26, x23
	b.eq	.LBB3_19
.LBB3_10:                               //   Parent Loop BB3_4 Depth=1
                                        //     Parent Loop BB3_6 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	lsl	x1, x23, #3
	ldr	d24, [x11, x1]
	fcvtl	v24.4s, v24.4h
	ldr	d25, [x13, x1]
	fcvtl	v25.4s, v25.4h
	ldr	s26, [x20, x23, lsl #2]
	cmp	w6, #2
	b.lt	.LBB3_9
// %bb.11:                              //   in Loop: Header=BB3_10 Depth=3
	ldr	s27, [x9, x23, lsl #2]
	fmla	v21.4s, v24.4s, v27.s[0]
	fmla	v20.4s, v25.4s, v27.s[0]
	cmp	w6, #2
	b.eq	.LBB3_9
// %bb.12:                              //   in Loop: Header=BB3_10 Depth=3
	ldr	s27, [x30, x23, lsl #2]
	fmla	v19.4s, v24.4s, v27.s[0]
	fmla	v18.4s, v25.4s, v27.s[0]
	cmp	w6, #4
	b.lo	.LBB3_9
// %bb.13:                              //   in Loop: Header=BB3_10 Depth=3
	ldr	s27, [x29, x23, lsl #2]
	fmla	v17.4s, v24.4s, v27.s[0]
	fmla	v16.4s, v25.4s, v27.s[0]
	cmp	w6, #4
	b.eq	.LBB3_9
// %bb.14:                              //   in Loop: Header=BB3_10 Depth=3
	ldr	s27, [x28, x23, lsl #2]
	fmla	v7.4s, v24.4s, v27.s[0]
	fmla	v6.4s, v25.4s, v27.s[0]
	cmp	w6, #6
	b.lo	.LBB3_9
// %bb.15:                              //   in Loop: Header=BB3_10 Depth=3
	ldr	s27, [x25, x23, lsl #2]
	fmla	v5.4s, v24.4s, v27.s[0]
	fmla	v4.4s, v25.4s, v27.s[0]
	cmp	w6, #6
	b.eq	.LBB3_9
// %bb.16:                              //   in Loop: Header=BB3_10 Depth=3
	ldr	s27, [x27, x23, lsl #2]
	fmla	v3.4s, v24.4s, v27.s[0]
	fmla	v2.4s, v25.4s, v27.s[0]
	cmp	w6, #8
	b.lo	.LBB3_9
// %bb.17:                              //   in Loop: Header=BB3_10 Depth=3
	ldr	s27, [x24, x23, lsl #2]
	fmla	v1.4s, v24.4s, v27.s[0]
	fmla	v0.4s, v25.4s, v27.s[0]
	b	.LBB3_9
.LBB3_18:                               //   in Loop: Header=BB3_6 Depth=2
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
.LBB3_19:                               //   in Loop: Header=BB3_6 Depth=2
	ldr	w9, [x0, #44]
	cmp	w9, #0
	csel	x9, x16, x15, eq
	ldrsw	x9, [x0, x9]
	csel	x11, x8, x3, eq
	sxtw	x11, w11
	mul	x9, x11, x9
	csel	x11, x3, x8, eq
                                        // kill: def $w22 killed $w22 killed $x22 def $x22
	add	x9, x9, w11, sxtw
	sxtw	x11, w22
	madd	x9, x9, x11, x19
	ldr	x11, [x0]
	add	x9, x11, x9, lsl #2
	stp	q22, q23, [x9]
	cmp	w6, #1
	b.le	.LBB3_48
// %bb.20:                              //   in Loop: Header=BB3_6 Depth=2
	ldr	w11, [x0, #44]
	cbz	w11, .LBB3_22
// %bb.21:                              //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #24]
	ldrsw	x13, [x0, #40]
	mul	x11, x13, x11
	b	.LBB3_23
.LBB3_22:                               //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #40]
.LBB3_23:                               //   in Loop: Header=BB3_6 Depth=2
	add	x11, x9, x11, lsl #2
	cmp	w6, #3
	stp	q21, q20, [x11]
	b.lo	.LBB3_48
// %bb.24:                              //   in Loop: Header=BB3_6 Depth=2
	ldr	w11, [x0, #44]
	cbz	w11, .LBB3_26
// %bb.25:                              //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #24]
	ldrsw	x13, [x0, #40]
	mul	x11, x13, x11
	b	.LBB3_27
.LBB3_26:                               //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #40]
.LBB3_27:                               //   in Loop: Header=BB3_6 Depth=2
	add	x11, x9, x11, lsl #3
	cmp	w6, #4
	stp	q19, q18, [x11]
	b.lo	.LBB3_48
// %bb.28:                              //   in Loop: Header=BB3_6 Depth=2
	ldr	w11, [x0, #44]
	cbz	w11, .LBB3_30
// %bb.29:                              //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #24]
	ldrsw	x13, [x0, #40]
	mul	x11, x13, x11
	b	.LBB3_31
.LBB3_30:                               //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #40]
.LBB3_31:                               //   in Loop: Header=BB3_6 Depth=2
	madd	x11, x11, x17, x9
	stp	q17, q16, [x11]
	cmp	w6, #5
	b.lo	.LBB3_48
// %bb.32:                              //   in Loop: Header=BB3_6 Depth=2
	ldr	w11, [x0, #44]
	cbz	w11, .LBB3_34
// %bb.33:                              //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #24]
	ldrsw	x13, [x0, #40]
	mul	x11, x13, x11
	b	.LBB3_35
.LBB3_34:                               //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #40]
.LBB3_35:                               //   in Loop: Header=BB3_6 Depth=2
	add	x11, x9, x11, lsl #4
	cmp	w6, #6
	stp	q7, q6, [x11]
	b.lo	.LBB3_48
// %bb.36:                              //   in Loop: Header=BB3_6 Depth=2
	ldr	w11, [x0, #44]
	cbz	w11, .LBB3_38
// %bb.37:                              //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #24]
	ldrsw	x13, [x0, #40]
	mul	x11, x13, x11
	b	.LBB3_39
.LBB3_38:                               //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #40]
.LBB3_39:                               //   in Loop: Header=BB3_6 Depth=2
	mov	w13, #20
	madd	x11, x11, x13, x9
	stp	q5, q4, [x11]
	cmp	w6, #7
	b.lo	.LBB3_48
// %bb.40:                              //   in Loop: Header=BB3_6 Depth=2
	ldr	w11, [x0, #44]
	cbz	w11, .LBB3_42
// %bb.41:                              //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #24]
	ldrsw	x13, [x0, #40]
	mul	x11, x13, x11
	b	.LBB3_43
.LBB3_42:                               //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #40]
.LBB3_43:                               //   in Loop: Header=BB3_6 Depth=2
	madd	x11, x11, x15, x9
	stp	q3, q2, [x11]
	cmp	w6, #8
	b.lo	.LBB3_48
// %bb.44:                              //   in Loop: Header=BB3_6 Depth=2
	ldr	w11, [x0, #44]
	cbz	w11, .LBB3_46
// %bb.45:                              //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #24]
	ldrsw	x13, [x0, #40]
	mul	x11, x13, x11
	b	.LBB3_47
.LBB3_46:                               //   in Loop: Header=BB3_6 Depth=2
	ldrsw	x11, [x0, #40]
.LBB3_47:                               //   in Loop: Header=BB3_6 Depth=2
	madd	x9, x11, x16, x9
	stp	q1, q0, [x9]
.LBB3_48:                               //   in Loop: Header=BB3_6 Depth=2
	add	x19, x19, #8
	ldrsw	x22, [x0, #40]
	cmp	x19, x22
	b.ge	.LBB3_50
// %bb.49:                              //   in Loop: Header=BB3_6 Depth=2
	ldr	w11, [x0, #36]
	add	x7, x7, #16
	add	x21, x21, #16
	cmp	w11, #1
	b.ge	.LBB3_8
	b	.LBB3_18
.LBB3_50:                               //   in Loop: Header=BB3_6 Depth=2
	ldr	w9, [x0, #32]
.LBB3_51:                               //   in Loop: Header=BB3_6 Depth=2
	add	x3, x3, #8
	cmp	x3, w9, sxtw
	b.ge	.LBB3_2
// %bb.52:                              //   in Loop: Header=BB3_6 Depth=2
	ldr	w11, [x0, #36]
	add	x2, x2, #32
	b	.LBB3_6
.LBB3_53:
	ldp	x20, x19, [sp, #112]            // 16-byte Folded Reload
	ldp	x22, x21, [sp, #96]             // 16-byte Folded Reload
	ldp	x24, x23, [sp, #80]             // 16-byte Folded Reload
	ldp	x26, x25, [sp, #64]             // 16-byte Folded Reload
	ldp	x28, x27, [sp, #48]             // 16-byte Folded Reload
	ldp	x29, x30, [sp, #32]             // 16-byte Folded Reload
	add	sp, sp, #128
	ret
.Lfunc_end3:
	.size	project_part_blocked, .Lfunc_end3-project_part_blocked
	.cfi_endproc
                                        // -- End function
	.p2align	4                               // -- Begin function project_part_blocked8
	.type	project_part_blocked8,@function
project_part_blocked8:                  // @project_part_blocked8
	.cfi_startproc
// %bb.0:
	sub	sp, sp, #208
	stp	x29, x30, [sp, #112]            // 16-byte Folded Spill
	stp	x28, x27, [sp, #128]            // 16-byte Folded Spill
	stp	x26, x25, [sp, #144]            // 16-byte Folded Spill
	stp	x24, x23, [sp, #160]            // 16-byte Folded Spill
	stp	x22, x21, [sp, #176]            // 16-byte Folded Spill
	stp	x20, x19, [sp, #192]            // 16-byte Folded Spill
	add	x29, sp, #112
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
                                        // kill: def $w1 killed $w1 def $x1
	ldr	w8, [x0, #44]
	ldr	w9, [x0, #24]
	cmp	w8, #0
	csinc	w8, w9, wzr, ne
	stp	x1, x2, [sp, #40]               // 16-byte Folded Spill
	cmp	w9, w1
	b.le	.LBB4_17
// %bb.1:
	mov	x21, x0
	mov	x4, xzr
	ldpsw	x5, x24, [x0, #36]
	mul	w8, w24, w8
	sxtw	x6, w8
	sbfiz	x7, x8, #1, #32
	sbfiz	x27, x8, #2, #32
	add	x28, x7, x6
	add	x19, x27, x6
	lsl	x20, x28, #1
	sbfiz	x8, x8, #3, #32
	sub	x22, x8, x6
	ldr	x8, [sp, #40]                   // 8-byte Folded Reload
	sxtw	x23, w8
	ldr	x8, [sp, #48]                   // 8-byte Folded Reload
	sxtw	x30, w8
	and	x9, x5, #0xffffffff
	mul	x8, x5, x23
	lsl	x14, x8, #2
	mul	x8, x5, x30
	lsl	x10, x8, #2
	lsl	x8, x5, #5
	stp	x8, x9, [x29, #-16]             // 16-byte Folded Spill
	mul	x8, x5, x24
	mul	x15, x8, x23
	mul	x8, x8, x30
	stp	x8, x10, [x29, #-48]            // 16-byte Folded Spill
	lsl	x25, x5, #4
	mul	x8, x24, x23
	lsl	x8, x8, #1
	add	x8, x8, #8
	lsl	x26, x5, #2
	mul	x8, x8, x5
	stp	x8, x30, [sp]                   // 16-byte Folded Spill
	stp	x6, x5, [sp, #24]               // 16-byte Folded Spill
	str	x7, [sp, #16]                   // 8-byte Folded Spill
	b	.LBB4_3
.LBB4_2:                                //   in Loop: Header=BB4_3 Depth=1
	add	x23, x23, x30
	ldrsw	x8, [x21, #24]
	ldur	x9, [x29, #-40]                 // 8-byte Folded Reload
	add	x14, x14, x9
	ldur	x9, [x29, #-48]                 // 8-byte Folded Reload
	add	x15, x15, x9
	add	x4, x4, x9
	cmp	x23, x8
	b.ge	.LBB4_17
.LBB4_3:                                // =>This Loop Header: Depth=1
                                        //     Child Loop BB4_8 Depth 2
                                        //       Child Loop BB4_12 Depth 3
                                        //         Child Loop BB4_14 Depth 4
	ldr	w13, [x21, #32]
	cmp	w13, #8
	stp	x15, x14, [x29, #-32]           // 16-byte Folded Spill
	b.ge	.LBB4_5
// %bb.4:                               //   in Loop: Header=BB4_3 Depth=1
	mov	w12, wzr
	cmp	w12, w13
	b.ge	.LBB4_2
	b	.LBB4_16
.LBB4_5:                                //   in Loop: Header=BB4_3 Depth=1
	mov	x8, xzr
	ldp	x9, x11, [x21, #8]
	ldrsw	x10, [x21, #28]
	madd	x9, x14, x10, x9
	add	x10, x11, x15, lsl #1
	add	x11, x11, x4, lsl #1
	ldr	x12, [sp]                       // 8-byte Folded Reload
	add	x11, x11, x12
	mov	w14, #8
	b	.LBB4_8
.LBB4_6:                                //   in Loop: Header=BB4_8 Depth=2
	ldr	w13, [x21, #32]
.LBB4_7:                                //   in Loop: Header=BB4_8 Depth=2
	add	x8, x8, #8
	add	x14, x12, #8
	ldur	x15, [x29, #-16]                // 8-byte Folded Reload
	add	x9, x9, x15
	cmp	x14, w13, sxtw
	b.gt	.LBB4_15
.LBB4_8:                                //   Parent Loop BB4_3 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB4_12 Depth 3
                                        //         Child Loop BB4_14 Depth 4
	mov	x12, x14
	cmp	w24, #1
	b.lt	.LBB4_7
// %bb.9:                               //   in Loop: Header=BB4_8 Depth=2
	mov	x13, xzr
	mov	x14, x11
	mov	x15, x10
	b	.LBB4_12
.LBB4_10:                               //   in Loop: Header=BB4_12 Depth=3
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
.LBB4_11:                               //   in Loop: Header=BB4_12 Depth=3
	ldr	x16, [x21]
	ldp	w0, w17, [x21, #40]
                                        // kill: def $w0 killed $w0 def $x0
	sxtw	x0, w0
	cmp	w17, #0
	mov	w17, #24
	mov	w1, #28
	csel	x17, x1, x17, eq
	csel	x1, x23, x8, eq
	ldrsw	x17, [x21, x17]
	sxtw	x1, w1
	mul	x17, x1, x17
	csel	x1, x8, x23, eq
	add	x17, x17, w1, sxtw
	madd	x17, x17, x0, x13
	add	x16, x16, x17, lsl #2
	stp	q20, q23, [x16]
	add	x17, x16, x6, lsl #2
	stp	q22, q21, [x17]
	add	x17, x16, x7, lsl #2
	add	x0, x16, x28, lsl #2
	stp	q19, q18, [x17]
	stp	q17, q16, [x0]
	add	x17, x16, x27, lsl #2
	add	x0, x16, x19, lsl #2
	add	x1, x16, x20, lsl #2
	stp	q7, q6, [x17]
	stp	q5, q4, [x0]
	stp	q3, q2, [x1]
	add	x16, x16, x22, lsl #2
	add	x13, x13, #8
	add	x15, x15, x25
	add	x14, x14, x25
	cmp	x13, x24
	stp	q1, q0, [x16]
	b.ge	.LBB4_6
.LBB4_12:                               //   Parent Loop BB4_3 Depth=1
                                        //     Parent Loop BB4_8 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB4_14 Depth 4
	cmp	w5, #1
	b.lt	.LBB4_10
// %bb.13:                              //   in Loop: Header=BB4_12 Depth=3
	movi	v20.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	ldur	x16, [x29, #-8]                 // 8-byte Folded Reload
	movi	v22.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	mov	x17, x14
	movi	v19.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	mov	x0, x15
	movi	v17.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	mov	x2, x9
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	mov	x1, x9
	movi	v0.2d, #0000000000000000
.LBB4_14:                               //   Parent Loop BB4_3 Depth=1
                                        //     Parent Loop BB4_8 Depth=2
                                        //       Parent Loop BB4_12 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	d24, [x0], #8
	fcvtl	v25.4s, v24.4h
	ldr	d24, [x17], #8
	fcvtl	v24.4s, v24.4h
	ld1r	{ v26.4s }, [x1], #4
	fmla	v20.4s, v25.4s, v26.4s
	fmla	v23.4s, v24.4s, v26.4s
	add	x3, x2, x26
	ldr	s26, [x2, x26]
	fmla	v22.4s, v25.4s, v26.s[0]
	fmla	v21.4s, v24.4s, v26.s[0]
	add	x2, x3, x26
	ldr	s26, [x3, x26]
	fmla	v19.4s, v25.4s, v26.s[0]
	fmla	v18.4s, v24.4s, v26.s[0]
	add	x3, x2, x26
	ldr	s26, [x2, x26]
	fmla	v17.4s, v25.4s, v26.s[0]
	fmla	v16.4s, v24.4s, v26.s[0]
	add	x2, x3, x26
	ldr	s26, [x3, x26]
	fmla	v7.4s, v25.4s, v26.s[0]
	fmla	v6.4s, v24.4s, v26.s[0]
	add	x3, x2, x26
	ldr	s26, [x2, x26]
	fmla	v5.4s, v25.4s, v26.s[0]
	fmla	v4.4s, v24.4s, v26.s[0]
	add	x2, x3, x26
	ldr	s26, [x3, x26]
	fmla	v3.4s, v25.4s, v26.s[0]
	fmla	v2.4s, v24.4s, v26.s[0]
	ldr	s26, [x2, x26]
	fmla	v1.4s, v25.4s, v26.s[0]
	subs	x16, x16, #1
	mov	x2, x1
	fmla	v0.4s, v24.4s, v26.s[0]
	b.ne	.LBB4_14
	b	.LBB4_11
.LBB4_15:                               //   in Loop: Header=BB4_3 Depth=1
	ldp	x15, x14, [x29, #-32]           // 16-byte Folded Reload
	cmp	w12, w13
	b.ge	.LBB4_2
.LBB4_16:                               //   in Loop: Header=BB4_3 Depth=1
	mov	x0, x21
	ldp	x1, x2, [sp, #40]               // 16-byte Folded Reload
                                        // kill: def $w1 killed $w1 killed $x1
                                        // kill: def $w2 killed $w2 killed $x2
	str	x4, [sp, #56]                   // 8-byte Folded Spill
	bl	project_part_blocked
	ldp	x15, x14, [x29, #-32]           // 16-byte Folded Reload
	ldp	x30, x7, [sp, #8]               // 16-byte Folded Reload
	ldp	x6, x5, [sp, #24]               // 16-byte Folded Reload
	ldr	x4, [sp, #56]                   // 8-byte Folded Reload
	b	.LBB4_2
.LBB4_17:
	ldp	x20, x19, [sp, #192]            // 16-byte Folded Reload
	ldp	x22, x21, [sp, #176]            // 16-byte Folded Reload
	ldp	x24, x23, [sp, #160]            // 16-byte Folded Reload
	ldp	x26, x25, [sp, #144]            // 16-byte Folded Reload
	ldp	x28, x27, [sp, #128]            // 16-byte Folded Reload
	ldp	x29, x30, [sp, #112]            // 16-byte Folded Reload
	add	sp, sp, #208
	ret
.Lfunc_end4:
	.size	project_part_blocked8, .Lfunc_end4-project_part_blocked8
	.cfi_endproc
                                        // -- End function
	.p2align	4                               // -- Begin function project_part_blocked8b
	.type	project_part_blocked8b,@function
project_part_blocked8b:                 // @project_part_blocked8b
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
                                        // kill: def $w2 killed $w2 def $x2
                                        // kill: def $w1 killed $w1 def $x1
	ldp	w8, w9, [x0, #40]
                                        // kill: def $w8 killed $w8 def $x8
	sxtw	x8, w8
	cbz	w9, .LBB5_2
// %bb.1:
	ldrsw	x10, [x0, #24]
	mul	x9, x10, x8
	cmp	w10, w1
	b.gt	.LBB5_3
	b	.LBB5_45
.LBB5_2:
	ldr	w10, [x0, #24]
	mov	x9, x8
	cmp	w10, w1
	b.le	.LBB5_45
.LBB5_3:
	sxtw	x11, w1
	ldpsw	x5, x12, [x0, #32]
	lsl	x13, x9, #1
	lsl	x14, x9, #2
	lsl	x10, x9, #3
	sxtw	x3, w2
	add	x16, x13, x9
	add	x17, x14, x9
	sub	x1, x10, x9
	lsl	x2, x16, #1
	and	x10, x5, #0xfffffffffffffff8
	str	x10, [sp, #72]                  // 8-byte Folded Spill
	lsl	x4, x12, #2
	and	x10, x12, #0xffffffff
	mul	x15, x12, x11
	lsl	x15, x15, #2
	stp	x15, xzr, [sp, #48]             // 16-byte Folded Spill
	mul	x15, x12, x3
	lsl	x15, x15, #2
	stp	x15, x3, [sp, #24]              // 16-byte Folded Spill
	lsl	x15, x12, #5
	str	x15, [sp, #64]                  // 8-byte Folded Spill
	mul	x15, x12, x8
	mul	x6, x15, x11
	str	x6, [sp, #40]                   // 8-byte Folded Spill
	mul	x15, x15, x3
	str	x15, [sp, #16]                  // 8-byte Folded Spill
	lsl	x22, x12, #4
	mul	x15, x8, x11
	lsl	x15, x15, #1
	add	x15, x15, #8
	mul	x15, x15, x12
	str	x15, [sp, #8]                   // 8-byte Folded Spill
	mov	w24, #24
	mov	w25, #28
	mov	w27, #12
	b	.LBB5_5
.LBB5_4:                                //   in Loop: Header=BB5_5 Depth=1
	ldp	x6, x15, [sp, #24]              // 16-byte Folded Reload
	add	x11, x11, x15
	ldrsw	x15, [x0, #24]
	ldr	x3, [sp, #48]                   // 8-byte Folded Reload
	add	x3, x3, x6
	str	x3, [sp, #48]                   // 8-byte Folded Spill
	ldr	x3, [sp, #40]                   // 8-byte Folded Reload
	ldr	x6, [sp, #16]                   // 8-byte Folded Reload
	add	x3, x3, x6
	str	x3, [sp, #40]                   // 8-byte Folded Spill
	ldr	x3, [sp, #56]                   // 8-byte Folded Reload
	add	x3, x3, x6
	str	x3, [sp, #56]                   // 8-byte Folded Spill
	cmp	x11, x15
	b.ge	.LBB5_45
.LBB5_5:                                // =>This Loop Header: Depth=1
                                        //     Child Loop BB5_8 Depth 2
                                        //       Child Loop BB5_12 Depth 3
                                        //         Child Loop BB5_14 Depth 4
                                        //     Child Loop BB5_20 Depth 2
                                        //       Child Loop BB5_22 Depth 3
                                        //         Child Loop BB5_25 Depth 4
	ldr	x23, [sp, #72]                  // 8-byte Folded Reload
	cmp	w23, #1
	b.lt	.LBB5_16
// %bb.6:                               //   in Loop: Header=BB5_5 Depth=1
	mov	x28, xzr
	ldp	x5, x15, [x0, #8]
	ldrsw	x6, [x0, #28]
	ldr	x3, [sp, #48]                   // 8-byte Folded Reload
	madd	x29, x3, x6, x5
	ldr	x3, [sp, #40]                   // 8-byte Folded Reload
	add	x20, x15, x3, lsl #1
	ldr	x3, [sp, #56]                   // 8-byte Folded Reload
	add	x15, x15, x3, lsl #1
	ldr	x3, [sp, #8]                    // 8-byte Folded Reload
	add	x6, x15, x3
	b	.LBB5_8
.LBB5_7:                                //   in Loop: Header=BB5_8 Depth=2
	add	x28, x28, #8
	ldr	x15, [sp, #64]                  // 8-byte Folded Reload
	add	x29, x29, x15
	ldr	x15, [sp, #72]                  // 8-byte Folded Reload
	cmp	x28, x15
	b.ge	.LBB5_15
.LBB5_8:                                //   Parent Loop BB5_5 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB5_12 Depth 3
                                        //         Child Loop BB5_14 Depth 4
	cmp	w8, #1
	b.lt	.LBB5_7
// %bb.9:                               //   in Loop: Header=BB5_8 Depth=2
	mov	x7, xzr
	mov	x15, x6
	mov	x21, x20
	b	.LBB5_12
.LBB5_10:                               //   in Loop: Header=BB5_12 Depth=3
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v7.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	movi	v17.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	movi	v19.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	movi	v22.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	movi	v20.2d, #0000000000000000
.LBB5_11:                               //   in Loop: Header=BB5_12 Depth=3
	ldr	x5, [x0]
	ldp	w23, w19, [x0, #40]
                                        // kill: def $w23 killed $w23 def $x23
	sxtw	x23, w23
	cmp	w19, #0
	csel	x19, x25, x24, eq
	csel	x26, x11, x28, eq
	ldrsw	x19, [x0, x19]
	sxtw	x26, w26
	mul	x19, x26, x19
	csel	x26, x28, x11, eq
	add	x19, x19, w26, sxtw
	madd	x19, x19, x23, x7
	add	x5, x5, x19, lsl #2
	stp	q20, q23, [x5]
	add	x19, x5, x9, lsl #2
	stp	q22, q21, [x19]
	add	x19, x5, x13, lsl #2
	add	x23, x5, x16, lsl #2
	stp	q19, q18, [x19]
	stp	q17, q16, [x23]
	add	x19, x5, x14, lsl #2
	add	x23, x5, x17, lsl #2
	add	x26, x5, x2, lsl #2
	stp	q7, q6, [x19]
	stp	q5, q4, [x23]
	stp	q3, q2, [x26]
	add	x5, x5, x1, lsl #2
	add	x7, x7, #8
	add	x21, x21, x22
	add	x15, x15, x22
	cmp	x7, x8
	stp	q1, q0, [x5]
	b.ge	.LBB5_7
.LBB5_12:                               //   Parent Loop BB5_5 Depth=1
                                        //     Parent Loop BB5_8 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB5_14 Depth 4
	cmp	w12, #1
	b.lt	.LBB5_10
// %bb.13:                              //   in Loop: Header=BB5_12 Depth=3
	movi	v20.2d, #0000000000000000
	movi	v23.2d, #0000000000000000
	mov	x5, x10
	movi	v22.2d, #0000000000000000
	movi	v21.2d, #0000000000000000
	mov	x23, x15
	movi	v19.2d, #0000000000000000
	movi	v18.2d, #0000000000000000
	mov	x30, x21
	movi	v17.2d, #0000000000000000
	movi	v16.2d, #0000000000000000
	mov	x26, x29
	movi	v7.2d, #0000000000000000
	movi	v6.2d, #0000000000000000
	movi	v5.2d, #0000000000000000
	movi	v4.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	mov	x19, x29
	movi	v0.2d, #0000000000000000
.LBB5_14:                               //   Parent Loop BB5_5 Depth=1
                                        //     Parent Loop BB5_8 Depth=2
                                        //       Parent Loop BB5_12 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	d24, [x30], #8
	fcvtl	v25.4s, v24.4h
	ldr	d24, [x23], #8
	fcvtl	v24.4s, v24.4h
	ld1r	{ v26.4s }, [x19], #4
	fmla	v20.4s, v25.4s, v26.4s
	fmla	v23.4s, v24.4s, v26.4s
	add	x3, x26, x4
	ldr	s26, [x26, x4]
	fmla	v22.4s, v25.4s, v26.s[0]
	fmla	v21.4s, v24.4s, v26.s[0]
	add	x26, x3, x4
	ldr	s26, [x3, x4]
	fmla	v19.4s, v25.4s, v26.s[0]
	fmla	v18.4s, v24.4s, v26.s[0]
	add	x3, x26, x4
	ldr	s26, [x26, x4]
	fmla	v17.4s, v25.4s, v26.s[0]
	fmla	v16.4s, v24.4s, v26.s[0]
	add	x26, x3, x4
	ldr	s26, [x3, x4]
	fmla	v7.4s, v25.4s, v26.s[0]
	fmla	v6.4s, v24.4s, v26.s[0]
	add	x3, x26, x4
	ldr	s26, [x26, x4]
	fmla	v5.4s, v25.4s, v26.s[0]
	fmla	v4.4s, v24.4s, v26.s[0]
	add	x26, x3, x4
	ldr	s26, [x3, x4]
	fmla	v3.4s, v25.4s, v26.s[0]
	fmla	v2.4s, v24.4s, v26.s[0]
	ldr	s26, [x26, x4]
	fmla	v1.4s, v25.4s, v26.s[0]
	subs	x5, x5, #1
	mov	x26, x19
	fmla	v0.4s, v24.4s, v26.s[0]
	b.ne	.LBB5_14
	b	.LBB5_11
.LBB5_15:                               //   in Loop: Header=BB5_5 Depth=1
	ldr	w5, [x0, #32]
	ldr	x23, [sp, #72]                  // 8-byte Folded Reload
.LBB5_16:                               //   in Loop: Header=BB5_5 Depth=1
	cmp	w5, w23
	b.le	.LBB5_4
// %bb.17:                              //   in Loop: Header=BB5_5 Depth=1
	ldr	w6, [x0, #40]
	b	.LBB5_20
.LBB5_18:                               //   in Loop: Header=BB5_20 Depth=2
	ldr	w5, [x0, #32]
.LBB5_19:                               //   in Loop: Header=BB5_20 Depth=2
	add	x23, x23, #4
	cmp	x23, w5, sxtw
	b.ge	.LBB5_4
.LBB5_20:                               //   Parent Loop BB5_5 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB5_22 Depth 3
                                        //         Child Loop BB5_25 Depth 4
	sub	w15, w5, w23
	cmp	w15, #4
	mov	w3, #4
	csel	w15, w15, w3, lt
	cmp	w6, #1
	b.lt	.LBB5_19
// %bb.21:                              //   in Loop: Header=BB5_20 Depth=2
	mov	x7, xzr
	ldr	x3, [x0, #8]
	ldrsw	x5, [x0, #28]
	ldr	w19, [x0, #36]
	sxtw	x20, w19
	madd	x5, x11, x5, x23
	mul	x5, x5, x20
	add	x21, x3, x5, lsl #2
                                        // kill: def $w19 killed $w19 killed $x19 def $x19
.LBB5_22:                               //   Parent Loop BB5_5 Depth=1
                                        //     Parent Loop BB5_20 Depth=2
                                        // =>    This Loop Header: Depth=3
                                        //         Child Loop BB5_25 Depth 4
                                        // kill: def $w6 killed $w6 killed $x6 def $x6
	sxtw	x5, w6
	cmp	w19, #1
	b.lt	.LBB5_29
// %bb.23:                              //   in Loop: Header=BB5_22 Depth=3
	mov	x6, xzr
	ldr	x3, [x0, #16]
	sxtw	x19, w19
	and	x20, x19, #0xffffffff
	madd	x26, x19, x27, x21
	add	x28, x21, x19, lsl #3
	add	x29, x21, x19, lsl #2
	madd	x30, x11, x5, x7
	mul	x19, x30, x19
	add	x30, x3, x19, lsl #1
	movi	v3.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v0.2d, #0000000000000000
	b	.LBB5_25
.LBB5_24:                               //   in Loop: Header=BB5_25 Depth=4
	ldr	s5, [x21, x6, lsl #2]
	fmla	v3.4s, v4.4s, v5.s[0]
	add	x6, x6, #1
	cmp	x20, x6
	b.eq	.LBB5_30
.LBB5_25:                               //   Parent Loop BB5_5 Depth=1
                                        //     Parent Loop BB5_20 Depth=2
                                        //       Parent Loop BB5_22 Depth=3
                                        // =>      This Inner Loop Header: Depth=4
	ldr	d4, [x30, x6, lsl #3]
	fcvtl	v4.4s, v4.4h
	cmp	w15, #2
	b.lt	.LBB5_24
// %bb.26:                              //   in Loop: Header=BB5_25 Depth=4
	ldr	s5, [x29, x6, lsl #2]
	fmla	v2.4s, v4.4s, v5.s[0]
	cmp	w15, #2
	b.eq	.LBB5_24
// %bb.27:                              //   in Loop: Header=BB5_25 Depth=4
	ldr	s5, [x28, x6, lsl #2]
	fmla	v1.4s, v4.4s, v5.s[0]
	cmp	w15, #4
	b.lo	.LBB5_24
// %bb.28:                              //   in Loop: Header=BB5_25 Depth=4
	ldr	s5, [x26, x6, lsl #2]
	fmla	v0.4s, v4.4s, v5.s[0]
	b	.LBB5_24
.LBB5_29:                               //   in Loop: Header=BB5_22 Depth=3
	movi	v0.2d, #0000000000000000
	movi	v1.2d, #0000000000000000
	movi	v2.2d, #0000000000000000
	movi	v3.2d, #0000000000000000
.LBB5_30:                               //   in Loop: Header=BB5_22 Depth=3
	ldr	w3, [x0, #44]
	cmp	w3, #0
	csel	x3, x25, x24, eq
	ldrsw	x3, [x0, x3]
	csel	x6, x11, x23, eq
	sxtw	x6, w6
	mul	x3, x6, x3
	csel	x6, x23, x11, eq
	add	x3, x3, w6, sxtw
	madd	x3, x3, x5, x7
	ldr	x5, [x0]
	add	x5, x5, x3, lsl #2
	str	q3, [x5]
	cmp	w15, #1
	b.le	.LBB5_43
// %bb.31:                              //   in Loop: Header=BB5_22 Depth=3
	ldr	w3, [x0, #44]
	cbz	w3, .LBB5_33
// %bb.32:                              //   in Loop: Header=BB5_22 Depth=3
	ldrsw	x3, [x0, #24]
	ldrsw	x6, [x0, #40]
	mul	x6, x6, x3
	b	.LBB5_34
.LBB5_33:                               //   in Loop: Header=BB5_22 Depth=3
	ldrsw	x6, [x0, #40]
.LBB5_34:                               //   in Loop: Header=BB5_22 Depth=3
	lsl	x3, x6, #2
	str	q2, [x5, x3]
	cmp	w15, #3
	b.lo	.LBB5_43
// %bb.35:                              //   in Loop: Header=BB5_22 Depth=3
	ldr	w3, [x0, #44]
	cbz	w3, .LBB5_37
// %bb.36:                              //   in Loop: Header=BB5_22 Depth=3
	ldrsw	x3, [x0, #24]
	ldrsw	x6, [x0, #40]
	mul	x6, x6, x3
	b	.LBB5_38
.LBB5_37:                               //   in Loop: Header=BB5_22 Depth=3
	ldrsw	x6, [x0, #40]
.LBB5_38:                               //   in Loop: Header=BB5_22 Depth=3
	lsl	x3, x6, #3
	str	q1, [x5, x3]
	cmp	w15, #4
	b.lo	.LBB5_43
// %bb.39:                              //   in Loop: Header=BB5_22 Depth=3
	ldr	w3, [x0, #44]
	cbz	w3, .LBB5_41
// %bb.40:                              //   in Loop: Header=BB5_22 Depth=3
	ldrsw	x3, [x0, #24]
	ldrsw	x6, [x0, #40]
	mul	x6, x6, x3
	b	.LBB5_42
.LBB5_41:                               //   in Loop: Header=BB5_22 Depth=3
	ldrsw	x6, [x0, #40]
.LBB5_42:                               //   in Loop: Header=BB5_22 Depth=3
	mul	x3, x6, x27
	str	q0, [x5, x3]
.LBB5_43:                               //   in Loop: Header=BB5_22 Depth=3
	add	x7, x7, #4
	ldrsw	x6, [x0, #40]
	cmp	x7, x6
	b.ge	.LBB5_18
// %bb.44:                              //   in Loop: Header=BB5_22 Depth=3
	ldr	w19, [x0, #36]
	b	.LBB5_22
.LBB5_45:
	ldp	x20, x19, [sp, #160]            // 16-byte Folded Reload
	ldp	x22, x21, [sp, #144]            // 16-byte Folded Reload
	ldp	x24, x23, [sp, #128]            // 16-byte Folded Reload
	ldp	x26, x25, [sp, #112]            // 16-byte Folded Reload
	ldp	x28, x27, [sp, #96]             // 16-byte Folded Reload
	ldp	x29, x30, [sp, #80]             // 16-byte Folded Reload
	add	sp, sp, #176
	ret
.Lfunc_end5:
	.size	project_part_blocked8b, .Lfunc_end5-project_part_blocked8b
	.cfi_endproc
                                        // -- End function
	.section	.rodata.cst8,"aM",@progbits,8
	.p2align	3                               // -- Begin function bench
.LCPI6_0:
	.xword	0x3e112e0be826d695              // double 1.0000000000000001E-9
	.text
	.p2align	4
	.type	bench,@function
bench:                                  // @bench
	.cfi_startproc
// %bb.0:
	sub	sp, sp, #144
	str	d10, [sp, #16]                  // 8-byte Folded Spill
	stp	d9, d8, [sp, #32]               // 16-byte Folded Spill
	stp	x29, x30, [sp, #48]             // 16-byte Folded Spill
	stp	x28, x27, [sp, #64]             // 16-byte Folded Spill
	stp	x26, x25, [sp, #80]             // 16-byte Folded Spill
	stp	x24, x23, [sp, #96]             // 16-byte Folded Spill
	stp	x22, x21, [sp, #112]            // 16-byte Folded Spill
	stp	x20, x19, [sp, #128]            // 16-byte Folded Spill
	add	x29, sp, #48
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
	.cfi_offset b10, -128
	mov	x19, x1
	mov	x20, x0
	mov	x0, x1
	mov	w1, wzr
	mov	w2, #4
	blr	x20
	mov	x0, x19
	mov	w1, #1
	mov	w2, #4
	blr	x20
	mov	x0, x19
	mov	w1, #2
	mov	w2, #4
	blr	x20
	mov	x0, x19
	mov	w1, #3
	mov	w2, #4
	blr	x20
	mov	w23, wzr
	mov	x8, #225833675390976
	movk	x8, #16845, lsl #48
	fmov	d8, x8
	adrp	x21, mtx
	add	x21, x21, :lo12:mtx
	adrp	x24, cur_fn
	adrp	x25, cur_args
	adrp	x26, gen
	adrp	x27, ack
	adrp	x8, .LCPI6_0
	ldr	d9, [x8, :lo12:.LCPI6_0]
	adrp	x22, cv
	add	x22, x22, :lo12:cv
	b	.LBB6_2
.LBB6_1:                                //   in Loop: Header=BB6_2 Depth=1
	ldr	x8, [sp, #24]                   // 8-byte Folded Reload
	scvtf	d0, x8
	fmadd	d10, d10, d9, d0
	mov	x1, sp
	mov	w0, #1
	bl	clock_gettime
	ldp	d0, d1, [sp]
	scvtf	d0, d0
	scvtf	d1, d1
	fmadd	d0, d1, d9, d0
	fsub	d0, d0, d10
	mov	x8, #4630826316843712512
	fmov	d1, x8
	fdiv	d0, d0, d1
	mov	x8, #70368744177664
	movk	x8, #16527, lsl #48
	fmov	d1, x8
	fmul	d0, d0, d1
	fcmp	d0, d8
	fcsel	d8, d0, d8, mi
	add	w23, w23, #1
	cmp	w23, #5
	b.eq	.LBB6_6
.LBB6_2:                                // =>This Loop Header: Depth=1
                                        //     Child Loop BB6_4 Depth 2
                                        //       Child Loop BB6_5 Depth 3
	mov	x1, sp
	mov	w0, #1
	bl	clock_gettime
	mov	w28, wzr
	ldr	x8, [sp]
	str	x8, [sp, #24]                   // 8-byte Folded Spill
	ldr	d0, [sp, #8]
	scvtf	d10, d0
	b	.LBB6_4
.LBB6_3:                                //   in Loop: Header=BB6_4 Depth=2
	mov	x0, x21
	bl	pthread_mutex_unlock
	add	w28, w28, #1
	cmp	w28, #40
	b.eq	.LBB6_1
.LBB6_4:                                //   Parent Loop BB6_2 Depth=1
                                        // =>  This Loop Header: Depth=2
                                        //       Child Loop BB6_5 Depth 3
	mov	x0, x21
	bl	pthread_mutex_lock
	str	x20, [x24, :lo12:cur_fn]
	str	x19, [x25, :lo12:cur_args]
	ldr	w8, [x26, :lo12:gen]
	add	w8, w8, #1
	str	w8, [x26, :lo12:gen]
	str	wzr, [x27, :lo12:ack]
	mov	x0, x22
	bl	pthread_cond_broadcast
	ldr	w8, [x27, :lo12:ack]
	cmp	w8, #3
	b.gt	.LBB6_3
.LBB6_5:                                //   Parent Loop BB6_2 Depth=1
                                        //     Parent Loop BB6_4 Depth=2
                                        // =>    This Inner Loop Header: Depth=3
	mov	x0, x22
	mov	x1, x21
	bl	pthread_cond_wait
	ldr	w8, [x27, :lo12:ack]
	cmp	w8, #4
	b.lt	.LBB6_5
	b	.LBB6_3
.LBB6_6:
	fmov	d0, d8
	ldp	x20, x19, [sp, #128]            // 16-byte Folded Reload
	ldp	x22, x21, [sp, #112]            // 16-byte Folded Reload
	ldp	x24, x23, [sp, #96]             // 16-byte Folded Reload
	ldp	x26, x25, [sp, #80]             // 16-byte Folded Reload
	ldp	x28, x27, [sp, #64]             // 16-byte Folded Reload
	ldp	x29, x30, [sp, #48]             // 16-byte Folded Reload
	ldp	d9, d8, [sp, #32]               // 16-byte Folded Reload
	ldr	d10, [sp, #16]                  // 8-byte Folded Reload
	add	sp, sp, #144
	ret
.Lfunc_end6:
	.size	bench, .Lfunc_end6-bench
	.cfi_endproc
                                        // -- End function
	.type	.L.str,@object                  // @.str
	.section	.rodata.str1.1,"aMS",@progbits,1
.L.str:
	.asciz	"check"
	.size	.L.str, 6

	.type	.L.str.1,@object                // @.str.1
.L.str.1:
	.asciz	"query (40,128,64->256)"
	.size	.L.str.1, 23

	.type	.L.str.2,@object                // @.str.2
.L.str.2:
	.asciz	"value (40,128,256->64)"
	.size	.L.str.2, 23

	.type	.L.str.3,@object                // @.str.3
.L.str.3:
	.asciz	"query tail rows=125"
	.size	.L.str.3, 20

	.type	.L.str.4,@object                // @.str.4
.L.str.4:
	.asciz	"query decode cap=1"
	.size	.L.str.4, 19

	.type	.L__const.main.cfgs,@object     // @__const.main.cfgs
	.section	.data.rel.ro,"aw",@progbits
	.p2align	3
.L__const.main.cfgs:
	.word	40                              // 0x28
	.word	128                             // 0x80
	.word	128                             // 0x80
	.word	64                              // 0x40
	.word	256                             // 0x100
	.zero	4
	.xword	.L.str.1
	.word	40                              // 0x28
	.word	128                             // 0x80
	.word	128                             // 0x80
	.word	256                             // 0x100
	.word	64                              // 0x40
	.zero	4
	.xword	.L.str.2
	.word	40                              // 0x28
	.word	128                             // 0x80
	.word	128                             // 0x80
	.word	64                              // 0x40
	.word	256                             // 0x100
	.zero	4
	.xword	.L.str.3
	.word	40                              // 0x28
	.word	1                               // 0x1
	.word	1                               // 0x1
	.word	64                              // 0x40
	.word	256                             // 0x100
	.zero	4
	.xword	.L.str.4
	.size	.L__const.main.cfgs, 128

	.type	.L.str.5,@object                // @.str.5
	.section	.rodata.str1.1,"aMS",@progbits,1
.L.str.5:
	.asciz	"%-26s exact4x4-vs-blocked=%d b8=%d b8b=%d\n"
	.size	.L.str.5, 43

	.type	.L.str.6,@object                // @.str.6
.L.str.6:
	.asciz	"   blocked %8.3f  b8 %8.3f (%+.1f%%)  b8b %8.3f (%+.1f%%)  [4x4 %8.3f]\n"
	.size	.L.str.6, 72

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
	.type	cur_fn,@object                  // @cur_fn
	.local	cur_fn
	.comm	cur_fn,8,8
	.type	cur_args,@object                // @cur_args
	.local	cur_args
	.comm	cur_args,8,8
	.type	ack,@object                     // @ack
	.local	ack
	.comm	ack,4,4
	.section	".note.GNU-stack","",@progbits
	.addrsig
	.addrsig_sym worker
	.addrsig_sym project_part
	.addrsig_sym project_part_blocked
	.addrsig_sym project_part_blocked8
	.addrsig_sym project_part_blocked8b
	.addrsig_sym mtx
	.addrsig_sym cv
