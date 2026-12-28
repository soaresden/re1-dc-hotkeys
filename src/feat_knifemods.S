/* Features knife_power and knife_speed (both off by default): the knife,
   drawn with R1 or used with L1 (feat_quickknife.S).

   knife_power: damage x KNIFE_POWER. A zombie has up to 76 health and the
   knife takes 8: with x5 any zombie falls in two hits. The damage comes from
   a table (3 difficulty modes x 20 enemy types), scaled around the call of
   the game's own hit function, so that deaths and reactions are the game's.

   knife_speed: the slash animation advances twice per frame. The game also
   ignores an enemy that is still reacting to the previous hit, or that is
   about to grab (byte +0x8A, bits 0x0A = hit): for zombies this is cleared
   when a slash starts, and before the hit test unless this slash already hit
   them, or the fast slashes would go through them.

   Needs: SITE_KNIFE_HIT, SITE_KNIFE_ANIM (calls of the slash state only) */

#define KNIFE_POWER     5
#define DMG_ENTRIES     60              /* 3 modes x 20 types, the knife is the first weapon */
#define DMG_STRIDE      120
#define ENEMIES         (PLAYER + 0x180)
#define ENEMY_SIZE      0x18c
#define ENEMY_COUNT     30
/* enemy fields: +0 active, +1 type (0, 1 = zombies), +0x84 state (1 = normal, 2 = hurt, 3 = dying, 5 = grabbing) */
#define EN_STATE        0x84
#define EN_HIT          0x8a

        .section .text4, "ax"
        .globl km_start
km_start:
/* replaces "jal F_HIT" in the slash state (weapon 1): same result */
        .globl knife_hit
knife_hit:
        addiu   $sp, $sp, -0x18
        sw      $ra, 0x14($sp)
        CFG($t0, C_KNIFESPEED)
        beqz    $t0, 1f
        nop
        jal     knife_reach                /* not those this slash already hit */
        li      $t4, 0x0a
1:      jal     knife_scale
        li      $t4, 1
        jal     F_HIT
        li      $a0, 1
        jal     knife_scale                /* keeps v0 */
        move    $t4, $zero
        lw      $ra, 0x14($sp)
        jr      $ra
        addiu   $sp, $sp, 0x18

/* t4 = 1: knife damage x KNIFE_POWER, 0: back (nothing if the option is off). uses t0-t3 */
knife_scale:
        CFG($t0, C_KNIFEPOWER)
        beqz    $t0, 4f
        lui     $t0, %hi(KNIFE_DAMAGE)
        addiu   $t0, $t0, %lo(KNIFE_DAMAGE)
        li      $t1, DMG_ENTRIES
        li      $t3, KNIFE_POWER
1:      lhu     $t2, 0($t0)
        bnez    $t4, 2f
        addiu   $t1, $t1, -1
        divu    $zero, $t2, $t3
        b       3f
        nop
2:      multu   $t2, $t3
3:      mflo    $t2
        sh      $t2, 0($t0)
        bnez    $t1, 1b
        addiu   $t0, $t0, DMG_STRIDE
4:      jr      $ra
        nop

/* zombies that ignore hits (reeling, or about to grab) can be hit, except
   those with a bit of t4 in EN_HIT. uses t0-t3 */
knife_reach:
        lui     $t0, %hi(ENEMIES)
        addiu   $t0, $t0, %lo(ENEMIES)
        li      $t1, ENEMY_COUNT
1:      lbu     $t2, 0($t0)
        lbu     $t3, 1($t0)
        beqz    $t2, 2f
        sltiu   $t3, $t3, 2
        beqz    $t3, 2f
        nop
        lbu     $t2, EN_STATE($t0)
        lbu     $t3, EN_HIT($t0)
        addiu   $t2, $t2, -1
        sltiu   $t2, $t2, 2                /* 1 or 2: not grabbing, not dying */
        beqz    $t2, 2f
        and     $t3, $t3, $t4
        bnez    $t3, 2f
        nop
        sb      $zero, EN_HIT($t0)
2:      addiu   $t1, $t1, -1
        bnez    $t1, 1b
        addiu   $t0, $t0, ENEMY_SIZE
        jr      $ra
        nop

/* replaces "jal F_SET_ANIM" in the slash state: v0 = 1 when the slash is over */
        .globl knife_anim
knife_anim:
        CFG($t0, C_KNIFESPEED)
        beqz    $t0, 9f
        addiu   $sp, $sp, -0x20
        sw      $ra, 0x1c($sp)
        sw      $a1, 0x18($sp)
        sw      $a2, 0x14($sp)
        lui     $t0, %hi(PLAYER + 0xbe)
        lhu     $t1, %lo(PLAYER + 0xbe)($t0)       /* animation frame, ticks left */
        nop
        bnez    $t1, 3f
        nop
        jal     knife_reach                /* the slash starts */
        move    $t4, $zero
3:      jal     F_SET_ANIM
        nop
        bnez    $v0, 4f                    /* over */
        move    $a0, $zero
        lw      $a1, 0x18($sp)
        lw      $a2, 0x14($sp)
        jal     F_SET_ANIM
        li      $a3, 0x400
4:      lw      $ra, 0x1c($sp)
        jr      $ra
        addiu   $sp, $sp, 0x20
9:      j       F_SET_ANIM
        addiu   $sp, $sp, 0x20
        .globl km_code_end
km_code_end:
        .balign 4
        .section .text
