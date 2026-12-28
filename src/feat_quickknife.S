/* Feature quickknife: L1 = one knife slash with any weapon in hand, then the
   weapon is back. Down held: low slash (enemies on the ground). The knife
   must be in the inventory.

   Every weapon has its own file (animation frames, model, 21 KB for the
   knife) and only one is in memory. The first use loads the knife file once
   (task, about a second), keeps what the two slashes need and loads the
   weapon again; after that a slash needs no CD access.

   Kept (rooms of game code that nothing can reach, tools/re/deadcode.py):
     VRAM_SAVE  frame header + 16 frames     } also used by the options menu:
     FONT_RAM   model (but normals), table   } opt_open drops the knife
     QK_CODE    this code, then the normals and 2 more frames at the end
   One frame out of two is kept. Frames are found by index * 104 from the
   first one, so the last two have large indices.

   The slash itself is the game's own knife state (routine 4, sub-state 0x14):
   damage, reach and enemy reactions are the game's. What the skipped "raise"
   state does and the slash needs is done here: the aim height (bits 0xE0 of
   the first player byte, no enemy is hit without them), the target and the
   turn towards it. No sound: it is not in the sound bank of the other weapons.

   Needs: hook (input), lib.S (can_act), feat_options.S (drops the data) */

#define PAD_L1          0x0004
#define PAD_DOWN        0x4000
#define PAD_START       (PAD + 0x0c)    /* newly pressed too: what opens the inventory */
#define KNIFE           1
#define STATE_SLASH     0x00140401      /* state 1, routine 4, sub-state 0x14, step 0 */

/* player fields */
#define PO_CHAR         0x01            /* & 3: 1 = Jill */
#define PO_WEAPON       0x02
#define PO_STATE        0x84
#define PO_BONES        0x98            /* 124 bytes each, 14 = weapon in hand */
#define PO_TARGET       0xb8            /* set by F_TARGET */
#define PO_ANIMFRAME    0xbe            /* +1 ticks left */
#define PO_C2           0xc2
#define PO_FRAMES       0x15c
#define PO_ANIMS        0x160
#define PO_HIT          0x176           /* bit 1: this slash already hit */
#define BONE_MODEL      (14 * 124 + 20) /* model object; +4 packets */

/* knife file: the same layout for Chris and Jill, in every version */
#define FR_SIZE         104
#define FR_FIRST        16              /* frames in VRAM_SAVE */
#define MODEL_PRIMS     28              /* object (28 bytes), primitives, vertices, normals */
#define MODEL_VERTS     1260
#define MODEL_SIZE      1508            /* without the normals */
#define NORMALS_SIZE    248

#define QK_FRAMES       (VRAM_SAVE + QK_SHIFT)  /* shift: version.h, for the last 2 frames to end the range */
#define QK_MODEL        FONT_RAM
#define QK_TABLE        (FONT_RAM + MODEL_SIZE)
#define QK_FRAME0       (QK_FRAMES + 8)
#define QK_INDEX2       ((QK_CODE + QK_CODE_SIZE - 2 * FR_SIZE - QK_FRAME0) / FR_SIZE)
#define QK_FRAMES2      (QK_FRAME0 + QK_INDEX2 * FR_SIZE)
#define QK_NORMALS      (QK_FRAMES2 - NORMALS_SIZE)

/* fields of `qk` (= st + ST_QK, hotkey.S) */
#define QK_ON           0               /* slash running */
#define QK_WANT         1               /* slash as soon as the knife is loaded */
#define QK_CHAR         2               /* character of the knife kept + 1, 0 = none (cleared by opt_open) */
#define QK_TURN         3               /* frames left to turn towards the target */
#define QK_SET          4               /* what qk_swap puts in the player's hand: weapon id, frames,
                                           animations, model, packets. The knife, or during a slash
                                           the weapon it replaces */
/* game data within reach of s0 = PLAYER */
#define NEAR(a)         ((a) - PLAYER)($s0)

        .section .text3, "ax"
        .globl qk_start
qk_start:
/* from hook, every frame outside the inventory. s0 = player, s1 = qk */
        .globl quickknife_input
quickknife_input:
        addiu   $sp, $sp, -0x20
        sw      $ra, 0x1c($sp)
        sw      $s0, 0x18($sp)
        sw      $s1, 0x14($sp)
        lui     $s0, %hi(PLAYER)
        addiu   $s0, $s0, %lo(PLAYER)
        lui     $s1, %hi(qk)
        addiu   $s1, $s1, %lo(qk)
        lbu     $t0, QK_ON($s1)
        lbu     $t2, QK_WANT($s1)
        bnez    $t0, 5f
        lui     $t0, %hi(PAD_NEW)
        lw      $t1, %lo(PAD_NEW)($t0)
        nop
        andi    $t1, $t1, PAD_L1
        or      $t1, $t1, $t2
        beqz    $t1, 9f
        nop
        jal     can_act
        nop
        beqz    $v0, 9f
        li      $t3, KNIFE
        sb      $zero, QK_WANT($s1)
        lbu     $t2, PO_CHAR($s0)
        addiu   $t0, $s0, INV_MAIN - PLAYER
        andi    $t1, $t2, 1                /* 8 slots for Jill, 6 for Chris */
        sll     $t1, $t1, 1
        addiu   $t1, $t1, 6
1:      beqz    $t1, 9f                    /* no knife in the inventory */
        addiu   $t1, $t1, -1
        lbu     $t4, 0($t0)
        nop
        bne     $t4, $t3, 1b
        addiu   $t0, $t0, 2
        lbu     $t4, QK_CHAR($s1)
        andi    $t2, $t2, 3
        addiu   $t2, $t2, 1
        beq     $t2, $t4, 2f
        nop
        /* first use: load the knife from a task, the slash follows */
        sb      $t3, QK_WANT($s1)
        jal     F_TASK_SUSPEND             /* game task */
        move    $a0, $zero
        lui     $a1, %hi(qk_task)
        addiu   $a1, $a1, %lo(qk_task)
        jal     F_TASK_START
        li      $a0, 1
        b       9f
        nop

2:      /* start: the player holds the knife kept in memory */
        sb      $t3, QK_ON($s1)
        jal     qk_swap
        nop
        lui     $t0, %hi(PAD_HELD)
        lw      $t0, %lo(PAD_HELD)($t0)
        lbu     $t1, 0($s0)
        andi    $t0, $t0, PAD_DOWN
        andi    $t1, $t1, 0x1f
        beqz    $t0, 3f
        ori     $t2, $t1, 0x40             /* aim height: middle */
        ori     $t2, $t1, 0x20             /* low */
3:      sb      $t2, 0($s0)
        lbu     $t1, PO_HIT($s0)
        lui     $t2, (STATE_SLASH >> 16)
        andi    $t1, $t1, 0xfd
        sb      $t1, PO_HIT($s0)
        ori     $t2, $t2, (STATE_SLASH & 0xffff)
        sw      $t2, PO_STATE($s0)
        jal     F_TARGET                   /* v0 = 1: target in sight */
        sw      $s0, NEAR(CUR_OBJ)
        sll     $v0, $v0, 3
        b       4f
        sb      $v0, QK_TURN($s1)          /* 8 frames */

5:      /* running */
        lw      $t1, PO_STATE($s0)
        lui     $t2, ((STATE_SLASH << 8) >> 16) & 0xffff
        sll     $t1, $t1, 8
        ori     $t2, $t2, (STATE_SLASH << 8) & 0xffff
        lbu     $t3, QK_TURN($s1)
        bne     $t1, $t2, 6f
        nop
        beqz    $t3, 4f
        addiu   $t3, $t3, -1
        sb      $t3, QK_TURN($s1)
        lw      $a0, PO_TARGET($s0)
        sw      $s0, NEAR(CUR_OBJ)
        li      $a1, 0x110                 /* per frame, as the "raise" state */
        jal     F_TURN
        addiu   $a0, $a0, 0x34             /* its position */
4:      /* no other input during the slash (inventory, options menu) */
        sh      $zero, NEAR(MAP_HELD)
        sh      $zero, NEAR(MAP_NEW)
        lui     $t0, %hi(PAD_START)
        sh      $zero, %lo(PAD_START)($t0)
        b       9f
        sb      $zero, (ST_SELCNT - ST_QK)($s1)

6:      /* over, or the player is hurt: the weapon is back */
        lw      $t3, PO_FRAMES($s0)
        lui     $t2, %hi(QK_FRAMES)
        addiu   $t2, $t2, %lo(QK_FRAMES)
        bne     $t3, $t2, 9f               /* the game loaded a weapon meanwhile (never seen): */
        srl     $t1, $t1, 16               /* QK_ON stays set, no more quick knife */
        sb      $zero, QK_ON($s1)
        lbu     $t2, 0($s0)
        andi    $t1, $t1, 0xff
        andi    $t2, $t2, 0x1f
        sb      $t2, 0($s0)
        li      $t2, 4                     /* still in the knife routine: normal state */
        bne     $t1, $t2, 7f
        li      $t2, 1
        sw      $t2, PO_STATE($s0)
        sh      $zero, PO_ANIMFRAME($s0)
        sh      $zero, PO_C2($s0)
7:      jal     qk_swap
        nop
9:      lw      $ra, 0x1c($sp)
        lw      $s0, 0x18($sp)
        lw      $s1, 0x14($sp)
        jr      $ra
        addiu   $sp, $sp, 0x20

/* exchange the weapon in hand and QK_SET. s0 = player, s1 = qk */
qk_swap:
        addiu   $sp, $sp, -0x18
        sw      $ra, 0x14($sp)
        lbu     $t0, PO_WEAPON($s0)
        lw      $t1, QK_SET($s1)
        sw      $t0, QK_SET($s1)
        sb      $t1, PO_WEAPON($s0)
        lw      $t0, PO_FRAMES($s0)
        lw      $t1, (QK_SET + 4)($s1)
        sw      $t0, (QK_SET + 4)($s1)
        sw      $t1, PO_FRAMES($s0)
        lw      $t0, PO_ANIMS($s0)
        lw      $t1, (QK_SET + 8)($s1)
        sw      $t0, (QK_SET + 8)($s1)
        sw      $t1, PO_ANIMS($s0)
        jal     F_DRAW_SYNC                /* the old packets may still be drawn */
        move    $a0, $zero
        lw      $a0, PO_BONES($s0)
        lw      $a1, (QK_SET + 12)($s1)
        lw      $t0, BONE_MODEL($a0)
        lw      $t1, (BONE_MODEL + 4)($a0)
        sw      $a1, BONE_MODEL($a0)
        lw      $a1, (QK_SET + 16)($s1)
        sw      $t0, (QK_SET + 12)($s1)
        sw      $t1, (QK_SET + 16)($s1)
        lw      $ra, 0x14($sp)
        addiu   $a0, $a0, BONE_MODEL - 8
        j       F_MODEL_PACKETS            /* builds them in the buffer a1 */
        addiu   $sp, $sp, 0x18

/* ------------------------------------------------------------------
   Task (slot 1, game task suspended): knife file in the weapon buffers,
   copy, weapon back */
qk_task:
        jal     qk_load
        li      $a0, KNIFE
        lui     $s0, %hi(PLAYER)
        addiu   $s0, $s0, %lo(PLAYER)
        /* model: object + primitives + vertices, normals apart */
        lw      $t0, PO_BONES($s0)
        lui     $s1, %hi(QK_MODEL)
        lw      $s2, BONE_MODEL($t0)
        addiu   $s1, $s1, %lo(QK_MODEL)
        move    $a0, $s1
        move    $a1, $s2
        jal     qk_copy
        li      $a2, MODEL_SIZE
        lw      $a1, 8($s2)
        lui     $a0, %hi(QK_NORMALS)
        addiu   $a0, $a0, %lo(QK_NORMALS)
        addiu   $t0, $s1, MODEL_VERTS
        addiu   $t1, $s1, MODEL_PRIMS
        sw      $t0, 0($s1)
        sw      $a0, 8($s1)
        sw      $t1, 16($s1)
        jal     qk_copy
        li      $a2, NORMALS_SIZE
        /* frames: header (offset of the first frame at +2, frame size at +6) */
        lw      $s2, PO_FRAMES($s0)
        lui     $s3, %hi(QK_FRAME0)
        addiu   $s3, $s3, %lo(QK_FRAME0)
        lui     $t0, 8
        sw      $t0, -8($s3)
        lui     $t0, FR_SIZE
        sw      $t0, -4($s3)
        lhu     $t0, 2($s2)
        lw      $s4, PO_ANIMS($s0)
        addu    $s2, $s2, $t0              /* s2 = first frame of the file */
        addiu   $s1, $s1, MODEL_SIZE       /* s1 = QK_TABLE */
        addiu   $s6, $s1, 36               /* s6 = list being written (table: 9 entries) */
        move    $s7, $zero                 /* s7 = frame number */
        li      $s5, 24                    /* entries 6 (middle) and 8 (low) */
1:      addu    $t0, $s4, $s5
        lhu     $t1, 0($t0)                /* length, offset of the list */
        lhu     $t2, 2($t0)
        addu    $t3, $s1, $s5
        subu    $t4, $s6, $s1
        sh      $t1, 0($t3)
        sh      $t4, 2($t3)
        addu    $t8, $s4, $t2              /* t8 = list, t9 = its end */
        sll     $t1, $t1, 2
        addu    $t9, $t8, $t1
        move    $t7, $zero                 /* t7: 0 = keep this frame */
        li      $t2, FR_SIZE
2:      lw      $t0, 0($t8)                /* frame | ticks << 16 */
        bnez    $t7, 4f
        andi    $t1, $t0, 0xffff
        multu   $t1, $t2
        sltiu   $t3, $s7, FR_FIRST
        mflo    $t1
        move    $v1, $s7                   /* v1 = index of the kept frame */
        bnez    $t3, 3f
        addu    $a1, $s2, $t1
        addiu   $v1, $v1, QK_INDEX2 - FR_FIRST
3:      multu   $v1, $t2
        addiu   $s7, $s7, 1
        mflo    $t1
        addu    $a0, $s3, $t1
        jal     qk_copy
        li      $a2, FR_SIZE
4:      srl     $t0, $t0, 16
        sh      $v1, 0($s6)
        sh      $t0, 2($s6)
        addiu   $s6, $s6, 4
        addiu   $t8, $t8, 4
        bne     $t8, $t9, 2b
        xori    $t7, $t7, 1
        addiu   $s5, $s5, 8
        sltiu   $t0, $s5, 33
        bnez    $t0, 1b
        nop
        lbu     $t0, PO_CHAR($s0)
        lui     $t1, %hi(qk + QK_CHAR)
        andi    $t0, $t0, 3
        addiu   $t0, $t0, 1
        sb      $t0, %lo(qk + QK_CHAR)($t1)
        lbu     $a0, PO_WEAPON($s0)        /* the weapon again */
        jal     qk_load
        nop
        jal     F_TASK_RESUME              /* game task */
        move    $a0, $zero
        jal     F_TASK_EXIT                /* never returns */
        nop

/* a0 = weapon id: its file, with the game's own function */
qk_load:
        li      $a1, 14
        lui     $a2, (WEAPON_BUF >> 16)
        ori     $a2, $a2, (WEAPON_BUF & 0xffff)
        j       F_LOAD_WEAPON
        addiu   $a3, $a2, ANIM_BUF - WEAPON_BUF

/* a0 <- a1, a2 bytes (multiple of 4). uses a0-a3 */
qk_copy:
        lw      $a3, 0($a1)
        addiu   $a1, $a1, 4
        sw      $a3, 0($a0)
        addiu   $a2, $a2, -4
        bnez    $a2, qk_copy
        addiu   $a0, $a0, 4
        jr      $ra
        nop
        .globl qk_code_end
qk_code_end:
        .globl qk_data                     /* end of the code range, checked by build.py */
        .set    qk_data, QK_NORMALS

        .section .text
