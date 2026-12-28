/* Resident Evil Director's Cut - gameplay mods (FR SLES-00970, US SLUS-00551,
   US Dual Shock SLUS-00747: one build per version, addresses in version.h)
   Code block loaded at 0x8000E800 (prepended to the executable image).

   Each feature lives in its own file and can be switched off by the patcher
   (byte in `config`, at _start + 8):
     0 menu_move   feat_menu_move.S   Square moves / swaps items in the inventory
     1 quickslots  feat_quickslots.S  L2 + d-pad uses the item of slots 1-4
                                      (arrows on the 4 slots in the inventory)
     2 overlay     feat_overlay.S     L2 held: the 4 quick slots at the bottom
     3 hud_hp      feat_hud.S         health top left, coloured like the condition
     4 hud_ammo    feat_hud.S         equipped weapon + ammo under it
     5 quickturn   feat_quickturn.S   Square + Down: 180 degree turn
     6 options     feat_options.S     hold Select: in-game menu to switch the others
     7 reload      feat_reload.S      R1 + Circle: fill the weapon from the ammo carried
     8 doorskip    feat_doorskip.S    no door animation, no door files to load
     9 quickknife  feat_quickknife.S  L1: one knife slash with any weapon in hand
    10 knife_power feat_knifemods.S   knife damage x5    (off by default)
    11 knife_speed feat_knifemods.S   knife twice as fast (off by default)
   Shared code: lib.S (game state tests, primitives, numbers).

   Seven calls of the game are redirected (src/build_patch.py):
     SITE_HOOK  jal LOOP_NEXT   -> hook        every frame, after the pad read
     SITE_GRID  jal F_GRID_DRAW -> draw_hook   inventory item grid
     SITE_FRAME jal F_PAL_ANIM  -> frame_hook  every frame, the OT is complete
     SITE_DOOR     jal F_DOOR_MODEL -> door_hook  start of a room change
     SITE_DOORWAIT jal F_TASK_YIELD -> door_wait  room loaded, waits for the door
     SITE_KNIFE_HIT  jal F_HIT      -> knife_hit   knife slash: damage
     SITE_KNIFE_ANIM jal F_SET_ANIM -> knife_anim  knife slash: animation
*/
        .set noreorder
        .set noat
#include "game.h"
        .section .text
        .globl _start
_start:
        b       boot
        nop
        .globl config
config:
        .byte   1, 1, 1, 1, 1, 1, 1, 1
        .byte   1, 1, 0, 0                 /* CONFIG_SIZE bytes in all; the last two change the game: off */
        .globl config_end
config_end:

boot:
        /* the last BLOCK_SIZE bytes of the original image (from TAIL_START)
           were dropped to make room for this block: zero them, then copy back
           the non-zero segments stored in taildata as (addr, len, bytes...) */
        lui     $t1, %hi(TAIL_START)
        addiu   $t1, $t1, %lo(TAIL_START)
        li      $t2, BLOCK_SIZE/4
1:      sw      $zero, 0($t1)
        addiu   $t2, $t2, -1
        bnez    $t2, 1b
        addiu   $t1, $t1, 4
        lui     $t0, %hi(taildata)
        addiu   $t0, $t0, %lo(taildata)
2:      lw      $t1, 0($t0)                /* segment address, 0 = end */
        lw      $t2, 4($t0)                /* length in bytes (multiple of 4) */
        beqz    $t1, 4f
        addiu   $t0, $t0, 8
3:      lw      $t3, 0($t0)
        addiu   $t0, $t0, 4
        sw      $t3, 0($t1)
        addiu   $t2, $t2, -4
        bnez    $t2, 3b
        addiu   $t1, $t1, 4
        b       2b
        nop
4:      lui     $t0, %hi(st)
        addiu   $t0, $t0, %lo(st)
        li      $t3, 0xff
        sb      $t3, ST_PICK($t0)
        sb      $zero, ST_TURN($t0)
        sb      $zero, ST_LOCK($t0)
        j       GAME_ENTRY
        nop

/* ------------------------------------------------------------------
   Every frame, from the main loop right after the pad has been read and
   mapped: input of the features. Tail-jumps to the original callee. */
        .globl hook
hook:
        addiu   $sp, $sp, -0x18
        sw      $ra, 0x14($sp)
        jal     menu_open
        nop
        beqz    $v0, 1f
        nop
        CFG($t0, C_MENU_MOVE)
        beqz    $t0, 9f
        nop
        jal     menu_move_input
        nop
        b       9f
        nop
1:      lui     $t0, %hi(st)               /* menu closed: drop any pending pick */
        addiu   $t0, $t0, %lo(st)
        li      $t1, 0xff
        sb      $t1, ST_PICK($t0)
        CFG($t0, C_QUICKKNIFE)
        beqz    $t0, 5f
        nop
        jal     quickknife_input           /* first: puts the weapon back after a slash */
        nop
5:      CFG($t0, C_OPTIONS)
        beqz    $t0, 3f
        nop
        jal     options_hook               /* v0 = 1: the frame is the menu's */
        nop
        bnez    $v0, 9f
        nop
3:      CFG($t0, C_QUICKSLOTS)
        beqz    $t0, 2f
        nop
        jal     quickslot_input
        nop
2:      CFG($t0, C_QUICKTURN)
        beqz    $t0, 4f
        nop
        jal     quickturn_input
        nop
4:      CFG($t0, C_RELOAD)
        beqz    $t0, 9f
        nop
        jal     reload_input
        nop
9:      lw      $ra, 0x14($sp)
        addiu   $sp, $sp, 0x18
        j       LOOP_NEXT
        nop

/* ------------------------------------------------------------------
   Every frame, once the game has built its OT (just before DrawSync):
   things drawn over the game. */
        .globl frame_hook
frame_hook:
        addiu   $sp, $sp, -0x20
        sw      $ra, 0x1c($sp)
        sw      $s4, 0x18($sp)
        JAL(F_PAL_ANIM)                    /* the replaced call */
        lui     $t0, %hi(st + ST_OPT)
        lbu     $t0, %lo(st + ST_OPT)($t0)
        beqz    $t0, 1f
        nop
        jal     ot_desc_game               /* options menu over the frozen frame */
        nop
        lui     $t0, %hi(Y_OFFSET)
        lbu     $t1, %lo(Y_OFFSET)($t0)
        lui     $t2, %hi(st + ST_YBIAS)
        sh      $t1, %lo(st + ST_YBIAS)($t2)
        jal     options_draw
        nop
        b       9f
        nop
1:      jal     game_running
        nop
        beqz    $v0, 9f
        nop
        lui     $t0, %hi(CTRL_FLAGS)
        lhu     $t1, %lo(CTRL_FLAGS)($t0)  /* bit 0x0100 off during cutscenes */
        andi    $t1, $t1, 0x0100
        beqz    $t1, 9f
        nop
        SAMEHI(CTRL_FLAGS, DOOR_FLAG)
        lbu     $t1, %lo(DOOR_FLAG)($t0)   /* 1 during doors */
        bnez    $t1, 9f
        nop
        jal     ot_desc_game               /* s4 = scene OT of this frame */
        nop
        /* the game draws both buffers with the same drawing offset and adds
           Y_OFFSET (0 or 240) to its y coordinates itself: so do we */
        lui     $t0, %hi(Y_OFFSET)
        lbu     $t1, %lo(Y_OFFSET)($t0)
        lui     $t2, %hi(st + ST_YBIAS)
        sh      $t1, %lo(st + ST_YBIAS)($t2)
        jal     hud_draw
        nop
        CFG($t0, C_OVERLAY)
        beqz    $t0, 9f
        nop
        lui     $t0, %hi(PAD_HELD)
        lw      $t1, %lo(PAD_HELD)($t0)    /* raw pad held */
        andi    $t1, $t1, 0x0001           /* L2 */
        beqz    $t1, 9f
        nop
        jal     overlay_draw
        nop
9:      lui     $t2, %hi(st + ST_YBIAS)
        sh      $zero, %lo(st + ST_YBIAS)($t2)
        lw      $ra, 0x1c($sp)
        lw      $s4, 0x18($sp)
        jr      $ra
        addiu   $sp, $sp, 0x20

/* ------------------------------------------------------------------
   Replaces "jal F_GRID_DRAW" in the inventory task: the grid, then the
   quick-slot arrows and the pick highlight over it. */
        .globl draw_hook
draw_hook:
        addiu   $sp, $sp, -0x20
        sw      $ra, 0x1c($sp)
        sw      $s0, 0x18($sp)
        sw      $s1, 0x14($sp)
        sw      $s2, 0x10($sp)
        sw      $s3, 0x0c($sp)
        sw      $s4, 0x08($sp)
        JAL(F_GRID_DRAW)
#ifdef TASK_PC_RESUME
        li      $t1, 2                     /* the inventory is open (menu_open) */
        lui     $t0, %hi(st + ST_MENU)
        sb      $t1, %lo(st + ST_MENU)($t0)
#endif
        jal     ot_desc
        nop
        jal     menu_offset                /* s2, s3 = screen offset of the menu */
        nop
        CFG($t0, C_QUICKSLOTS)
        beqz    $t0, 1f
        nop
        jal     menu_arrows
        nop
1:      jal     menu_pick_draw             /* nothing unless an item is picked */
        nop
        lw      $ra, 0x1c($sp)
        lw      $s0, 0x18($sp)
        lw      $s1, 0x14($sp)
        lw      $s2, 0x10($sp)
        lw      $s3, 0x0c($sp)
        lw      $s4, 0x08($sp)
        jr      $ra
        addiu   $sp, $sp, 0x20

#include "lib.S"
#include "feat_menu_move.S"
#include "feat_quickslots.S"
#include "feat_quickturn.S"
#include "feat_hud.S"
#include "feat_doorskip.S"
/* third code range (.text3), at QK_CODE */
#include "feat_quickknife.S"
/* fourth code range (.text4), at KM_CODE */
#include "feat_knifemods.S"
/* second code range (.text2): unreachable game code at OPT_CODE, see
   feat_options.S; the overlay lives there too (no room left in the block) */
        .section .text2, "ax"
        .globl opt_start
opt_start:
#include "feat_overlay.S"
#include "feat_reload.S"
#include "feat_options.S"

        .globl code_end
code_end:

/* ------------------------------------------------------------------ */
        .section .data
        .balign 4
        .globl st
st:                                        /* state of the features */
        .byte   0xff                       /* ST_PICK: picked inventory slot, 0xff = none */
        .byte   0                          /* ST_PEND: slot to equip (1-based) for swap_task */
        .byte   0                          /* ST_TURN: frames left in a quick turn */
        .byte   0                          /* ST_LOCK: down is ignored until released */
        .hword  0                          /* ST_YBIAS: 0 or 240, see frame_hook */
        .byte   0                          /* ST_MENU: see menu_open */
        .byte   0                          /* ST_DOOR: see feat_doorskip.S */
        .byte   0, 0, 0, 0                 /* ST_OPT, ST_OPTCUR, ST_SELCNT, ST_OPTLOCK */
        .globl qk
qk:     .word   0                          /* ST_QK: feat_quickknife.S, QK_* */
        .word   KNIFE, QK_FRAMES, QK_TABLE, QK_MODEL, ANIM_BUF

        .section .tail
        .balign 4
        .globl taildata
taildata:
        .incbin "tail.bin"
        .balign 4
        .globl block_end
block_end:
