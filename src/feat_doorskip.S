/* Feature doorskip: no door animation between two rooms.

   The game's room change (a function of the game task):
     SITE_DOOR      load the door model (CD), start the door task in slot 1,
                    yield once, load the two door sound files (CD)
     ...            load the room (CD) while the door task plays
     SITE_DOORWAIT  yield while G_FLAGS has DOOR_BUSY (set by the door task)
     ...            load the background, fade in

   Skipped here: the model, the task and the sounds. The room load still
   needs what the door task sets up:
     - DOOR_BUSY: else the room setup loads the background a first time;
     - FRAME_DIV = 0: the CD loader polls once per main loop turn, every
       vsync instead of every other one.
   Both are put back in the wait loop, as the end of the door task does.
   Measured (PCSX-Redux, dining room door): 6.6 s -> 4.7 s in US, nearly all
   that is left is the CD.

   Needs: SITE_DOOR, SITE_DOORWAIT (build_patch.py), st.ST_DOOR */

#define DOOR_BUSY_HI    0x0400          /* G_FLAGS bit 0x04000000 */
#define DOOR_RESUME     0x28            /* return address of SITE_DOOR -> after the door sounds */

        .globl door_hook
door_hook:
        CFG($t0, C_DOORSKIP)
        bnez    $t0, 1f
        nop
        j       F_DOOR_MODEL
        nop
1:      addiu   $sp, $sp, -0x18
        addiu   $ra, $ra, DOOR_RESUME
        sw      $ra, 0x14($sp)
        li      $t1, 1
        lui     $t0, %hi(st + ST_DOOR)
        sb      $t1, %lo(st + ST_DOOR)($t0)
        lui     $t0, %hi(G_FLAGS)
        lw      $t1, %lo(G_FLAGS)($t0)
        lui     $t2, DOOR_BUSY_HI
        or      $t1, $t1, $t2
        sw      $t1, %lo(G_FLAGS)($t0)
        SAMEHI(G_FLAGS, FRAME_DIV)
        sb      $zero, %lo(FRAME_DIV)($t0)
        jal     F_TASK_YIELD
        li      $a0, 1
        lw      $ra, 0x14($sp)
        jr      $ra
        addiu   $sp, $sp, 0x18

        .globl door_wait
door_wait:                                 /* a0 = 1 */
        lui     $t0, %hi(st + ST_DOOR)
        lbu     $t1, %lo(st + ST_DOOR)($t0)
        beqz    $t1, 1f
        nop
        sb      $zero, %lo(st + ST_DOOR)($t0)
        lui     $t0, %hi(G_FLAGS)
        lw      $t1, %lo(G_FLAGS)($t0)
        lui     $t2, DOOR_BUSY_HI
        or      $t1, $t1, $t2
        xor     $t1, $t1, $t2
        sw      $t1, %lo(G_FLAGS)($t0)
        li      $t1, 2
        sb      $t1, %lo(FRAME_DIV)($t0)
1:      j       F_TASK_YIELD
        nop
