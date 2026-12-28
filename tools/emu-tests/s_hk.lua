-- deterministic hotkey test scenario
local STATE = os.getenv('HK_STATE') or 'hk_dining.sstate'
local SCEN = os.getenv('HK_SCEN') or 'equip'
HITS = {hook=0, call=0, pad=0, sync=0, load=0}
local bps = {}
local base = 0
local function st(a, n, tag)
  a.L(string.format('%s F%d pc=%08x ra=%08x fc04=%08x 8680=%04x 8682=%04x menu=%02x st=%02x/%02x/%02x eq=%02x wpn=%02x inv=%02x%02x %02x%02x %02x%02x hk=%02x%02x%02x%02x b90eb=%02x hits h=%d c=%d p=%d s=%d l=%d x=%d t0=%d t1=%d',
    tag, n, PCSX.getRegisters().pc, PCSX.getRegisters().GPR.n.ra, a.r32(0x800cfc04), a.r16(0x800c8680), a.r16(0x800c8682), a.r8(0x800c845b), a.r8(0x800c51a8), a.r8(0x800c51a9), a.r8(0x800c51aa),
    a.r8(0x800c8689), a.r8(0x800c5126), a.r8(0x800c8784), a.r8(0x800c8785), a.r8(0x800c8786), a.r8(0x800c8787), a.r8(0x800c8788), a.r8(0x800c8789),
    a.r8(HKT), a.r8(HKT+1), a.r8(HKT+2), a.r8(HKT+3), a.r8(0x800b90eb),
    HITS.hook, HITS.call, HITS.pad, HITS.sync, HITS.load, a.r16(0x800c5158), a.r16(0x801fec24), a.r16(0x801feca4)))
end
local steps = {}
local function at(f, fn) steps[f] = fn end

HKT = tonumber(os.getenv('HK_TABLE') or '', 16) or tonumber(os.getenv('HK_PICK'), 16)
at(10, function(a, n) a.load(STATE) end)
at(12, function(a, n)
  if (os.getenv('HK_INJECT') or '') ~= '' then
    local f = io.open(os.getenv('HK_INJECT'), 'rb'); local data = f:read('*a'); f:close()
    local base = tonumber(os.getenv('HK_BASE') or '8000f800', 16)
    for i = 1, #data do a.w8(base + i - 1, data:byte(i)) end
    for site, ins in os.getenv('HK_SITES'):gmatch('(%x+):(%x+)') do a.w32(tonumber(site, 16), tonumber(ins, 16)) end
    for addr, file in os.getenv('HK_ZONES'):gmatch('(%x+)=([^|]+)') do
      local f2 = io.open(file, 'rb'); local d2 = f2:read('*a'); f2:close()
      local b2 = tonumber(addr, 16)
      for i = 1, #d2 do a.w8(b2 + i - 1, d2:byte(i)) end
    end
    a.L('INJECTED '..#data)
  end
end)
at(40, function(a, n)
  if SCEN == 'doors' then return end
  PCSX.settings.emulator.Debug.Debug = true
  bps[1] = PCSX.addBreakpoint(tonumber(os.getenv('HK_HOOK'),16), 'Exec', 4, 'hook', function() HITS.hook = HITS.hook + 1 end)
  bps[2] = PCSX.addBreakpoint(tonumber(os.getenv('HK_SITE_HOOK'), 16), 'Exec', 4, 'call', function() HITS.call = HITS.call + 1 end)
  bps[3] = PCSX.addBreakpoint(0x8003b864, 'Exec', 4, 'pad', function() HITS.pad = HITS.pad + 1 end)
  bps[4] = PCSX.addBreakpoint(0x80054e74, 'Exec', 4, 'sync', function() HITS.sync = HITS.sync + 1 end)
  bps[6] = PCSX.addBreakpoint(0x80057ca0, 'Exec', 4, 'heal', function() HITS.heal = (HITS.heal or 0) + 1 end)
  bps[5] = PCSX.addBreakpoint(0x800249c0, 'Exec', 4, 'load', function() HITS.load = HITS.load + 1 end)
  a.L('BP ok')
end)
if SCEN == 'equip' then
  at(60, function(a, n) st(a, n, 'PRE') a.press(a.B.L2, 40) end)
  at(66, function(a, n) a.press(a.B.UP, 6) end)
  at(130, function(a, n) a.press(a.B.L2, 40) end)
  at(136, function(a, n) a.press(a.B.RIGHT, 6) end)   -- shotgun: not owned -> nothing
  at(200, function(a, n) a.press(a.B.L2, 40) end)
  at(206, function(a, n) a.press(a.B.LEFT, 6) end)    -- knife
  at(280, function(a, n) a.press(a.B.UP, 30) end)     -- walk (no L2) should move
  at(330, function(a, n) a.shot('after') end)
end
if SCEN == 'menueq' then
  at(60, function(a, n) st(a, n, 'PRE') a.press(a.B.START, 6) end)
  at(140, function(a, n) a.press(a.B.RIGHT, 6) a.shot('m1') end)
  at(170, function(a, n) a.press(a.B.CROSS, 6) a.shot('m2') end)
  at(200, function(a, n) a.shot('m3') a.press(a.B.CROSS, 6) end)
  at(240, function(a, n) a.shot('m4') a.press(a.B.CROSS, 6) end)
  at(290, function(a, n) a.shot('m5') a.press(a.B.START, 6) end)
  at(400, function(a, n) a.shot('m6') end)
end
if SCEN == 'tasks' then
  local function dumpt(a, n, tag)
    for sl=0,2 do local o=0x801fec24+sl*0x80
      a.L(string.format('%s F%d slot%d status=%d wait=%d entry=%08x thr=%08x', tag, n, sl, a.r16(o), a.r16(o+2), a.r32(o+4), a.r32(o+8))) end
    a.L(string.format('%s cur=%08x', tag, a.r32(0x800cfbec)))
  end
  at(60, function(a, n) dumpt(a, n, 'GAME') a.press(a.B.START, 6) end)
  at(150, function(a, n) dumpt(a, n, 'MENU') end)
end
if SCEN == 'fire' then
  at(60, function(a, n) st(a, n, 'PRE') a.press(a.B.L2, 30) end)
  at(66, function(a, n) a.press(a.B.UP, 6) end)
  at(150, function(a, n) a.shot('equipped') a.press(a.B.R1, 90) end)
  at(185, function(a, n) a.shot('aim') a.press(a.B.CROSS, 6) end)
  at(192, function(a, n) a.shot('fire') end)
  at(260, function(a, n) st(a, n, 'POST') end)
  at(262, function(a, n) a.press(a.B.L2, 30) end)
  at(268, function(a, n) a.press(a.B.LEFT, 6) end)
  at(360, function(a, n) a.shot('knife') a.press(a.B.R1, 60) end)
  at(390, function(a, n) a.shot('knifeaim') end)
end
if SCEN == 'assign' then
  at(60, function(a, n) st(a, n, 'PRE') a.press(a.B.START, 6) end)
  at(140, function(a, n) a.press(a.B.RIGHT, 6) end)
  at(180, function(a, n) st(a, n, 'CURSOR') a.press(a.B.L2, 30) end)
  at(186, function(a, n) a.press(a.B.DOWN, 6) end)
  at(215, function(a, n) st(a, n, 'ASSIGNED') a.shot('menu') end)
  at(230, function(a, n) a.press(a.B.START, 6) end)
  at(380, function(a, n) st(a, n, 'BACK') a.press(a.B.L2, 30) end)
  at(386, function(a, n) a.press(a.B.DOWN, 6) end)
  at(470, function(a, n) st(a, n, 'FINAL') end)
end
if SCEN == 'cursor' then
  local ffi = require('ffi')
  local function dump(a, name) local f=io.open(os.getenv('HARNESS_OUT_DIR')..'/'..name..'.bin','wb'); f:write(ffi.string(PCSX.getMemPtr(), 0x200000)); f:close(); a.L('DUMP '..name) end
  at(60, function(a, n) a.press(a.B.START, 6) end)
  at(140, function(a, n) dump(a, 'c0') a.shot('c0') a.press(a.B.RIGHT, 6) end)
  at(170, function(a, n) dump(a, 'c1') a.shot('c1') a.press(a.B.DOWN, 6) end)
  at(200, function(a, n) dump(a, 'c3') a.shot('c3') a.press(a.B.LEFT, 6) end)
  at(230, function(a, n) dump(a, 'c2') a.shot('c2') a.press(a.B.DOWN, 6) end)
  at(260, function(a, n) dump(a, 'c4') a.shot('c4') a.press(a.B.SQUARE, 6) end)
  at(290, function(a, n) dump(a, 'sq') a.shot('sq') end)
end
if SCEN == 'submenu' then
  local ffi = require('ffi')
  local function dump(a, name) local f=io.open(os.getenv('HARNESS_OUT_DIR')..'/'..name..'.bin','wb'); f:write(ffi.string(PCSX.getMemPtr(), 0x200000)); f:close(); a.L('DUMP '..name) end
  at(60, function(a, n) a.press(a.B.START, 6) end)
  at(140, function(a, n) a.press(a.B.RIGHT, 6) end)
  at(170, function(a, n) dump(a, 'top1') a.press(a.B.CROSS, 6) end)
  at(200, function(a, n) dump(a, 'sub1') a.shot('sub1') a.press(a.B.DOWN, 6) end)
  at(220, function(a, n) dump(a, 'sub2') a.press(a.B.TRIANGLE, 6) end)
  at(250, function(a, n) dump(a, 'top2') a.shot('top2') a.press(a.B.LEFT, 6) end)
  at(270, function(a, n) dump(a, 'top3') a.press(a.B.UP, 6) end)
  at(300, function(a, n) dump(a, 'panel') a.shot('panel') end)
end
if SCEN == 'quick' then
  local function hp(a, v) a.w8(0x800c51ac, v % 256) a.w8(0x800c51ad, math.floor(v / 256)) end
  local function info(a, n, tag) a.L(string.format('%s F%d eq=%02x wpn=%02x hp=%d inv=%02x%02x %02x%02x %02x%02x %02x%02x pick=%02x cur=%02x menu90f0=%02x t0=%d t1=%d', tag, n,
      a.r8(0x800c8689), a.r8(0x800c5126), a.r16(0x800c51ac), a.r8(0x800c8784), a.r8(0x800c8785), a.r8(0x800c8786), a.r8(0x800c8787), a.r8(0x800c8788), a.r8(0x800c8789), a.r8(0x800c878a), a.r8(0x800c878b),
      a.r8(tonumber(os.getenv('HK_PICK'),16)), a.r8(0x800b90f3), a.r8(0x800b90f0), a.r16(0x801fec24), a.r16(0x801feca4))) end
  at(60, function(a, n) info(a, n, 'START') a.press(a.B.L2, 30) end)
  at(66, function(a, n) a.press(a.B.DOWN, 6) end)
  at(150, function(a, n) info(a, n, 'EQUIP_DOWN') hp(a, 40) end)
  at(160, function(a, n) info(a, n, 'HURT') a.press(a.B.L2, 30) end)
  at(166, function(a, n) a.press(a.B.LEFT, 6) end)
  at(210, function(a, n) info(a, n, 'HEAL_LEFT') a.press(a.B.START, 6) end)
  at(300, function(a, n) info(a, n, 'MENU') a.shot('arrows') a.press(a.B.SQUARE, 6) end)
  at(330, function(a, n) info(a, n, 'PICKED') a.shot('picked') a.press(a.B.RIGHT, 6) end)
  at(360, function(a, n) a.press(a.B.SQUARE, 6) end)
  at(390, function(a, n) info(a, n, 'SWAPPED') a.shot('swapped') a.press(a.B.START, 6) end)
  at(520, function(a, n) info(a, n, 'BACK') a.press(a.B.L2, 30) end)
  at(526, function(a, n) a.press(a.B.DOWN, 6) end)
  at(620, function(a, n) info(a, n, 'FINAL') a.shot('final') end)
end
if SCEN == 'draw' then
  local Z = tonumber(os.getenv('HK_ZADDR'), 16)
  at(45, function(a, n) DRAWBP = PCSX.addBreakpoint(tonumber(os.getenv('HK_DRAW'),16), 'Exec', 4, 'draw', function() HITS.draw = (HITS.draw or 0) + 1 end) end)
  at(60, function(a, n) a.press(a.B.START, 6) end)
  at(200, function(a, n) a.press(a.B.SQUARE, 6) end)
  at(230, function(a, n) a.shot('picked') end)
  local zs = {3}
  at(50, function(a, n) a.w32(tonumber(os.getenv('HK_PREADDR'),16), tonumber(os.getenv('HK_PREVAL') or '1')) end)
  for k, z in ipairs(zs) do
    at(140 + k*20, function(a, n)
      local fr = a.r8(0x800c3010); local od = 0x800c88a0 + fr*20
      a.L(string.format('Z%d F%d draws=%d pkt=%08x od=%08x ot=%08x zoff=%d', z, n, HITS.draw or 0, a.r32(0x800b7978), a.r32(od), a.r32(od+4), a.r32(od+8)))
      a.w32(Z, z) end)
    at(150 + k*20, function(a, n) a.shot('z'..z) end)
  end
end
if SCEN == 'edge' then
  local function info(a, n, tag) a.L(string.format('%s F%d eq=%02x wpn=%02x hp=%d inv=%02x%02x %02x%02x %02x%02x %02x%02x pick=%02x t0=%d t1=%d', tag, n,
      a.r8(0x800c8689), a.r8(0x800c5126), a.r16(0x800c51ac), a.r8(0x800c8784), a.r8(0x800c8785), a.r8(0x800c8786), a.r8(0x800c8787), a.r8(0x800c8788), a.r8(0x800c8789), a.r8(0x800c878a), a.r8(0x800c878b),
      a.r8(tonumber(os.getenv('HK_PICK'),16)), a.r16(0x801fec24), a.r16(0x801feca4))) end
  at(60, function(a, n) info(a, n, 'FULLHP') a.press(a.B.L2, 30) end)
  at(66, function(a, n) a.press(a.B.LEFT, 6) end)
  at(120, function(a, n) info(a, n, 'AFTER_HEAL_FULL') a.press(a.B.L2, 30) end)
  at(126, function(a, n) a.press(a.B.RIGHT, 6) end)
  at(170, function(a, n) info(a, n, 'AFTER_EMPTY') a.press(a.B.START, 6) end)
  at(250, function(a, n) a.press(a.B.SQUARE, 6) end)
  at(275, function(a, n) info(a, n, 'PICK') a.press(a.B.SQUARE, 6) end)
  at(300, function(a, n) info(a, n, 'CANCEL') a.press(a.B.SQUARE, 6) end)
  at(325, function(a, n) info(a, n, 'PICK2') a.press(a.B.START, 6) end)
  at(440, function(a, n) info(a, n, 'EXITED') end)
end
if SCEN == 'stripes' then
  -- VRAM before / after a quick-slot weapon swap (L2 + down)
  at(56, function(a, n) a.vram('v_before') a.dump('r_before') a.shot('before') end)
  at(60, function(a, n) st(a, n, 'PRE') a.press(a.B.L2, 30) end)
  at(66, function(a, n) a.press(a.B.DOWN, 6) end)
  at(200, function(a, n) st(a, n, 'POST') a.vram('v_after') a.dump('r_after') a.shot('after') end)
end
if SCEN == 'reload' then
  -- Beretta with 5 rounds, clips of 8 and 10: equip, then R1 + Circle -> 15, clips 0 (removed) and 8
  local function inv(a, n, tag) local t = {} for k = 0, 7 do t[#t+1] = string.format('%02x%02x', a.r8(0x800c8784+2*k), a.r8(0x800c8785+2*k)) end
    a.L(string.format('%s F%d eq=%02x count=%d inv=%s', tag, n, a.r8(0x800c8689), a.r8(0x800c8667), table.concat(t, ' '))) end
  at(30, function(a, n)
    a.w8(0x800c8787, 5) a.w8(0x800c878a, 0x0b) a.w8(0x800c878b, 8) a.w8(0x800c878c, 0x0b) a.w8(0x800c878d, 10) a.w8(0x800c8667, 5) end)
  at(60, function(a, n) inv(a, n, 'START') a.press(a.B.L2, 30) end)
  at(66, function(a, n) a.press(a.B.DOWN, 6) end)
  at(200, function(a, n) inv(a, n, 'EQUIPPED') a.press(a.B.R1, 60) end)
  at(230, function(a, n) a.press(a.B.CIRCLE, 6) end)
  at(280, function(a, n) inv(a, n, 'RELOADED') a.shot('reloaded') end)
  at(300, function(a, n) a.press(a.B.CIRCLE, 6) end)
  at(330, function(a, n) inv(a, n, 'AGAIN') end)
end
if SCEN == 'ammo' then
  -- reserve ammo next to the loaded ammo: two clips in slots 3 and 4, equip the Beretta
  at(30, function(a, n)
    a.w8(0x800c878a, 0x0b) a.w8(0x800c878b, 30) a.w8(0x800c878c, 0x0b) a.w8(0x800c878d, 15) a.w8(0x800c8667, 5) end)
  at(60, function(a, n) a.press(a.B.L2, 30) end)
  at(66, function(a, n) a.press(a.B.DOWN, 6) end)
  at(200, function(a, n) a.shot('ammo') end)
end
if SCEN == 'items' then
  -- ITEMS="0b,0c,0d,0e,0f": put these ids in the inventory slots 3.. and look
  at(30, function(a, n)
    local k = 3
    for id in (os.getenv('ITEMS') or ''):gmatch('%x+') do
      a.w8(0x800c8784 + 2 * k, tonumber(id, 16)) a.w8(0x800c8785 + 2 * k, 7) k = k + 1 end
    a.w8(0x800c8667, k)
  end)
  at(60, function(a, n) a.press(a.B.START, 6) end)
  at(170, function(a, n) a.shot('inv') end)
  -- cursor to slots 3..7, Cross (sub-menu with the name), shot, Triangle
  local moves = {{'DOWN', 'RIGHT'}, {'LEFT', 'DOWN'}, {'RIGHT'}, {'LEFT', 'DOWN'}, {'RIGHT'}}
  local f = 180
  for k, mv in ipairs(moves) do
    for _, b in ipairs(mv) do at(f, function(a, n) a.press(a.B[b], 4) end) f = f + 15 end
    at(f, function(a, n) a.press(a.B.CROSS, 4) end) f = f + 25
    at(f, function(a, n) a.press(a.B.DOWN, 4) end) f = f + 15
    at(f, function(a, n) a.press(a.B.CROSS, 4) end) f = f + 60
    at(f, function(a, n) a.shot('inv' .. k) end) f = f + 5
    at(f, function(a, n) a.press(a.B.TRIANGLE, 4) end) f = f + 40
    at(f, function(a, n) a.press(a.B.TRIANGLE, 4) end) f = f + 30
  end
end
if SCEN == 'optmenu' then
  -- options menu, two levels: every theme opened, options switched in two of them, back to the game
  local C = tonumber(os.getenv('HK_CONFIG'), 16)
  local function cfg(a, tag) local s = '' for i = 0, 11 do s = s .. a.r8(C + i) end a.L(tag .. ' ' .. s) end
  at(60, function(a, n) cfg(a, 'START') a.press(a.B.SELECT, 340) end)
  local keys = {'=1themes', 'CROSS', '=2weapons', 'UP', 'CROSS', 'UP', 'CROSS', '=3knife', 'TRIANGLE', '=4back', 'DOWN', 'CROSS', '=5screen',
                'START', 'DOWN', 'RIGHT', '=6moves', 'DOWN', 'CROSS', '=7doors', 'SELECT', 'DOWN', '=8wrap', 'START'}
  for i, k in ipairs(keys) do
    at(430 + i * 12, function(a, n) if k:sub(1, 1) == '=' then a.shot('m' .. k:sub(2)) cfg(a, k) else a.press(a.B[k], 4) end end)
  end
  at(860, function(a, n) a.shot('m9game') cfg(a, 'END') a.L(string.format('back t0=%04x t1=%04x', a.r16(0x801fec24), a.r16(0x801feca4))) a.quit() end)
end
if SCEN == 'opts' then
  -- in-game options menu: hold Select, switch "quick slots" off, back to the game
  local CFG = tonumber(os.getenv('HK_BASE'), 16) + 8
  local function info(a, n, tag) a.L(string.format('%s F%d t0=%04x t1=%04x cfg=%02x%02x%02x%02x%02x%02x%02x', tag, n,
      a.r16(0x801fec24), a.r16(0x801feca4), a.r8(CFG), a.r8(CFG+1), a.r8(CFG+2), a.r8(CFG+3), a.r8(CFG+4), a.r8(CFG+5), a.r8(CFG+6))) end
  at(56, function(a, n) a.shot('o_before') a.vram('o_before') end)
  -- 5 s of Select: 250 vsyncs in PAL, 300 in NTSC (hold 340)
  at(60, function(a, n) info(a, n, 'START') a.press(a.B.SELECT, 340) end)
  at(240, function(a, n) info(a, n, 'NOT_YET') end)
  at(410, function(a, n) info(a, n, 'OPEN') a.shot('o_menu') a.vram('o_menu') end)
  at(440, function(a, n) a.press(a.B.CROSS, 4) end)             -- first theme, first option
  at(465, function(a, n) a.press(a.B.CROSS, 4) end)
  at(490, function(a, n) info(a, n, 'SWITCHED') a.shot('o_switched') end)
  at(505, function(a, n) a.press(a.B.START, 4) end)
  at(520, function(a, n) a.press(a.B.START, 4) end)
  at(600, function(a, n) info(a, n, 'CLOSED') a.shot('o_after') a.vram('o_after') end)
  at(610, function(a, n) a.press(a.B.L2, 30) end)
  at(616, function(a, n) a.press(a.B.DOWN, 6) end)
  at(700, function(a, n) info(a, n, 'L2DOWN_OFF') a.L(string.format('eq=%02x', a.r8(0x800c8689))) end)
end
if SCEN == 'dbg' then
  local FH = tonumber(os.getenv('HK_FRAMEHOOK'), 16); local HD = tonumber(os.getenv('HK_HUD'), 16)
  C = {fh=0, hd=0}
  at(14, function(a, n)
    PCSX.settings.emulator.Debug.Debug = true
    B1 = PCSX.addBreakpoint(FH, 'Exec', 4, 'fh', function() C.fh = C.fh + 1 end)
    B2 = PCSX.addBreakpoint(HD, 'Exec', 4, 'hd', function() C.hd = C.hd + 1 end)
  end)
  for k = 20, 160, 10 do at(k, function(a, n) a.L(string.format('D F%d fh=%d hd=%d t0=%04x t1=%04x e0=%08x cab00=%04x jal=%08x', n, C.fh, C.hd, a.r16(0x801fec24), a.r16(0x801feca4), a.r32(0x801fec28), a.r16(0x800cab00), a.r32(0x80032740))) end) end
  at(100, function(a, n) a.press(a.B.L2, 10) end)
end
if SCEN == 'doors' then
  -- chain of doors picked at random (SEED), as the door event does it; SKIP=0: option off.
  -- one line per room change: frames until the player has control again, player state, tasks
  local CFG, AOT = tonumber(os.getenv('HK_CONFIG'), 16), tonumber(os.getenv('HK_AOT'), 16)
  local seed, max = tonumber(os.getenv('SEED') or '1'), tonumber(os.getenv('DOORS') or '8')
  local t0, count, from, free, idle, seen, door = nil, 0, 0, 0, 0, {}, ''
  local function rnd(k) seed = (seed * 1103515245 + 12345) % 2147483648; return math.floor(seed / 65536) % k end
  local function room(a) return a.r8(0x800c8660) * 256 + a.r8(0x800c8661) end
  T0 = os.time()
  if os.getenv('PURE') then at(14, function(a, n)      -- the game without the mod
    for site, ins in os.getenv('HK_ORIG'):gmatch('(%x+):(%x+)') do a.w32(tonumber(site, 16), tonumber(ins, 16)) end end) end
  at(20, function(a, n)
    local t = '' for site in os.getenv('HK_SITES'):gmatch('(%x+):') do t = t .. string.format(' %08x', a.r32(tonumber(site, 16))) end
    a.L('SITES' .. t .. string.format(' block=%08x', a.r32(0x8000e800)))
    if (os.getenv('HK_INJECT') or '') ~= '' then a.w8(CFG + 8, tonumber(os.getenv('SKIP') or '1')) end
  end)
  if os.getenv('CLOSEMENU') then at(30, function(a, n) a.press(a.B.START, 6) end) end    -- state saved in the inventory (dining_chris)
  local pausedAt
  EACH = function(a, n)
    if n < 60 then return end
    if pausedAt then if n == pausedAt + 100 then a.quit() end return end   -- the state is written in the background
    a.w8(0x800c51ac, 96)                                     -- the zombies must not end the walk
    if t0 then
      if a.r8(0x800c845b) == 0 then
        a.L(string.format('DOOR %d %03x -> %03x type %s %d frames w=%d hp=%d div=%d flags=%08x st_door=%d', count, from, room(a), door, n - t0,
          a.r8(0x800c5126), a.r16(0x800c51ac), a.r8(0x800c301c), a.r32(0x800c3000), a.r8(HKT + 7)))
        seen[room(a)] = (seen[room(a)] or 0) + 1
        t0, free, idle = nil, 0, 0
      elseif n - t0 == 1500 then a.L(string.format('STUCK %03x', from)) a.shot('stuck') a.quit() end
      return
    end
    -- in control (or in a cutscene: wait up to 20 s, pressing Cross) for 40 frames
    if bit.band(a.r16(0x800cab00), 0x0100) ~= 0 and a.r8(0x800c51a8) == 1 and a.r16(0x801feca4) == 0 then free = free + 1 else free, idle = 0, idle + 1 end
    if free == 0 and idle % 40 == 1 then a.press(a.B.CROSS, 4) end
    if idle == 1200 then a.L(string.format('EVENT room %03x cab00=%04x st=%02x t1=%04x', room(a), a.r16(0x800cab00), a.r8(0x800c51a8), a.r16(0x801feca4))) a.shot('event') a.quit() end
    if os.getenv('KNIFE') == '1' and free == 5 and not cut then cut = n a.press(a.B.L1, 6) end          -- a quick slash in every room
    local READY = os.getenv('KNIFE') and 75 or 40        -- the slash must be over
    if cut and free == READY then a.L(string.format('SLASH %03x in %d frames w%d frames %08x', room(a), n - cut, a.r8(0x800c5126), a.r32(0x800c5280))) end
    if free == READY then
      cut = nil
      a.shot(string.format('r%02d_%03x', count, room(a)))
      if os.time() - T0 >= tonumber(os.getenv('MAXT') or '9999') then a.save('next') a.L('PAUSED') pausedAt = n return end   -- resume with --state
      if count >= max then a.L('DONE') a.quit() return end
      local d = {}
      local last = a.r32(tonumber(os.getenv('HK_AOTEND'), 16))        -- entries after it are the previous room's
      for e = AOT, last, 12 do if a.r8(e) == 1 then
        local r = a.r32(e + 8)
        local to = a.r8(r + 13) if to < 32 then to = a.r8(0x800c8660) * 256 + to else to = (math.floor(to / 32) - 1) * 256 + to % 32 end
        if (to ~= 0x006 or room(a) ~= 0x005) and (to ~= 0x010 or os.getenv('TO')) then d[#d + 1] = {r, seen[to] or 0} end   -- 006 from 005: story scene; 010: never opens at this point, original game too
      end end
      table.sort(d, function(x, y) return x[2] < y[2] or x[2] == y[2] and x[1] < y[1] end)
      local m = 0 for _, x in ipairs(d) do if x[2] == d[1][2] then m = m + 1 end end       -- least visited rooms first
      if #d == 0 then a.L('NODOOR') a.quit() return end
      local r = d[rnd(m) + 1][1]
      door = string.format('%02x%02x%02x/%02x', a.r8(r + 8), a.r8(r + 9), a.r8(r + 10), a.r8(r + 11))
      for _, x in ipairs(d) do if a.r8(x[1] + 13) == tonumber(os.getenv('TO') or '-1') then r = x[1] end end   -- TO: this door if there is one
      count, from, t0 = count + 1, room(a), n

      a.L(string.format('TRY %d %03x rec=%08x to=%02x type %s events=%d frame=%d t=%ds', count, from, r, a.r8(r + 13), door, #d, n, os.time() - T0))
      a.w8(0x800cab00, 0) a.w8(0x800cab01, 0) a.w32(0x800caafc, r) a.w8(0x800c845b, 1)
      a.w32(0x800c3000, bit.bor(a.r32(0x800c3000), 0x02000000))
    end
  end
end
if SCEN == 'knife' then
  -- quick knife: Beretta in hand (L2 + down), first enemy put next to the player (DX, DZ; ANG = player angle),
  -- L1 at 180 (loads the knife file), again at 480 and 560, then a normal shot at 660.
  -- LOW=1: with down held. CHRIS=1: Beretta put in slot 3 (Chris has the spray and the knife). OPT=1: options menu opened and closed at 330.
  -- HAND=1: the knife itself in hand (L2 + up).
  -- INV=1: Start pressed during the 2nd slash. BITE=1: player hurt state during the 2nd slash. SHOTS=1
  local Z, QK = 0x800c52a4, tonumber(os.getenv('HK_QK'), 16)
  local function s16(v) if v > 32767 then return v - 65536 end return v end
  local function num(k, d) return tonumber(os.getenv(k) or d) end
  local last = ''
  local function enemies(a) local r = '' for e = 0, 3 do r = r .. ' ' .. a.r16(Z + e * 0x18c + 0x88) end return r end
  local function bring(a)
    if not os.getenv('NOBRING') then
      local px, pz = s16(a.r16(0x800c5158)), s16(a.r16(0x800c5160))
      for _, o in ipairs{0x34, 0x6c} do a.w32(Z + o, px + num('DX', 1300)) end
      for _, o in ipairs{0x3c, 0x70} do a.w32(Z + o, pz + num('DZ', 0)) end
    end
    if os.getenv('ANG') then local g = num('ANG'); a.w8(0x800c5198, g % 256) a.w8(0x800c5199, math.floor(g / 256)) end
  end
  local function slash(a) if os.getenv('LOW') then a.press(a.B.DOWN, 10) end a.press(a.B.L1, 6) end
  local function knife(a) return string.format('w%d frames %08x anims %08x model %08x', a.r8(0x800c5126), a.r32(0x800c5280), a.r32(0x800c5284), a.r32(a.r32(0x800c51bc) + 14 * 124 + 20)) end
  at(20, function(a, n) local c = tonumber(os.getenv('HK_CONFIG'), 16)        -- POWER=1, SPEED=1: knife options
    if os.getenv('POWER') then a.w8(c + 10, 1) end if os.getenv('SPEED') then a.w8(c + 11, 1) end end)
  if os.getenv('CLOSEMENU') then at(30, function(a, n) a.press(a.B.START, 6) end) end
  if os.getenv('CHRIS') then at(150, function(a, n) a.w8(0x800c8788, 2) a.w8(0x800c8789, 15) end) end
  local T = os.getenv('CLOSEMENU') and 120 or 0
  at(60 + T, function(a, n) a.press(a.B.L2, 20) end)
  at(64 + T, function(a, n) a.press(os.getenv('CHRIS') and a.B.LEFT or os.getenv('HAND') and a.B.UP or a.B.DOWN, 6) end)
  at(170 + T, function(a, n) a.shot('armed') a.L(string.format('ROOM %x%02x char %d inv %02x%02x %02x%02x enemies%s', a.r8(0x800c8660), a.r8(0x800c8661), a.r8(0x800c5125) % 4, a.r8(0x800c8784), a.r8(0x800c8785), a.r8(0x800c8786), a.r8(0x800c8787), enemies(a))) a.L('ARMED ' .. knife(a)) bring(a) end)
  at(180 + T, function(a, n) slash(a) end)
  if os.getenv('OPT') then
    at(330 + T, function(a, n) a.press(a.B.SELECT, 320) end)
    at(690 + T, function(a, n) a.shot('menu') a.press(a.B.START, 6) end)
    T2 = 440
  else T2 = 0 end
  T2 = T2 + T
  at(478 + T2, function(a, n) a.L('CACHED ' .. knife(a)) bring(a) a.shot('before') end)
  at(480 + T2, function(a, n) slash(a) end)
  if os.getenv('INV') then at(492 + T2, function(a, n) a.press(a.B.START, 6) end) end
  if os.getenv('BITE') then at(492 + T2, function(a, n) a.w32(0x800c51a8, 0x0002) end) end
  at(558 + T2, function(a, n) bring(a) end)
  at(560 + T2, function(a, n) slash(a) end)
  at(640 + T2, function(a, n) a.shot('back') a.L('BACK ' .. knife(a) .. ' ammo ' .. a.r8(0x800c8787)) end)
  at(660 + T2, function(a, n) a.press(a.B.R1, 60) end)
  at(695 + T2, function(a, n) a.press(a.B.CROSS, 8) end)
  at(702 + T2, function(a, n) a.shot('fire') end)
  at(740 + T2, function(a, n) a.shot('last') a.L('SHOT_DONE ' .. knife(a) .. ' ammo ' .. a.r8(0x800c8787)) a.quit() end)
  if os.getenv('EHP') then at(171 + T, function(a, n) a.w8(Z + 0x88, tonumber(os.getenv('EHP')) % 256) a.w8(Z + 0x89, math.floor(tonumber(os.getenv('EHP')) / 256)) end) end
  -- MASH=k: from 480, L1 every k frames (REAL=1: R1 held, Cross every k frames), the enemy staying close; stops at 740
  if os.getenv('MASH') then
    local k = tonumber(os.getenv('MASH'))
    for _, f in ipairs{558, 560, 640, 660, 695, 702} do at(f + T2, nil) end
    at(480 + T2, nil)
    if os.getenv('REAL') then at(440 + T2, function(a, n) a.press(a.B.R1, 300) end) end
    for f = 480, 720, k do at(f + T2, function(a, n) bring(a) a.press(os.getenv('REAL') and a.B.CROSS or a.B.L1, 4) end) end
  end
  EACH = function(a, n)
    if n < 60 then return end
    a.w8(0x800c51ac, 96)
    -- AWAKE=1: the enemy can be aimed at (byte 0, bits 0xE0; not set for the sleeping zombies of room 00e)
    if os.getenv('AWAKE') and n > 172 then a.w8(Z, 0xe1) end
    -- PIN=dist: the enemy stays at that distance (x) from 540 to 720
    if os.getenv('PIN') and n >= 540 and n <= 720 then for _, o in ipairs{0x34, 0x6c} do a.w32(Z + o, s16(a.r16(0x800c5158)) + num('PIN')) end end
    -- FREE=1: the enemy never ignores the 2nd slash (as if its protection had ended just before), until it is hit
    if os.getenv('FREE') and n >= 525 and n <= 640 then
      HP0 = HP0 or a.r16(Z + 0x88) if a.r16(Z + 0x88) == HP0 then a.w8(Z + 0x8a, 0) end end
    local s = string.format('st %02x/%02x/%02x a%03x p%02x w%d anim %d t0 %02x t1 %02x qk %02x%02x%02x%02x z %d:%02x:%02x hit %02x d %d,%d e0 %02x ehp%s', a.r8(0x800c51a8), a.r8(0x800c51a9), a.r8(0x800c51aa), a.r16(0x800c5198), a.r8(0x800c5124), a.r8(0x800c5126), a.r8(0x800c51e1),
      a.r16(0x801fec24), a.r16(0x801feca4), a.r8(QK), a.r8(QK + 1), a.r8(QK + 2), a.r8(QK + 3), a.r8(Z + 1), a.r8(Z + 0x84), a.r8(Z + 0x8a), a.r8(0x800c529a), s16(a.r16(Z + 0x34)) - s16(a.r16(0x800c5158)), s16(a.r16(Z + 0x3c)) - s16(a.r16(0x800c5160)), a.r8(Z), enemies(a))
    if s ~= last then a.L('F' .. n .. ' ' .. s) last = s end
    if os.getenv('SHOTS') and n >= 482 + T2 and n <= 522 + T2 and n % 6 == 0 then a.shot('s' .. (n - T2)) end
  end
end
if SCEN == 'door' then
  at(60, function(a, n) a.press(a.B.UP, 50) end)
  at(112, function(a, n) a.press(a.B.CROSS, 6) end)
  for k = 0, 14 do at(120 + k*25, function(a, n) a.shot(string.format('d%02d', k)) a.L(string.format('DOOR F%d c845b=%02x cab00=%04x c3000=%08x t0=%04x e0=%08x', n, a.r8(0x800c845b), a.r16(0x800cab00), a.r32(0x800c3000), a.r16(0x801fec24), a.r32(0x801fec28))) end) end
end
if SCEN == 'otlog' then
  FR = 0
  OTC = {}
  at(30, function(a, n)
    PCSX.settings.emulator.Debug.Debug = true
    B1 = PCSX.addBreakpoint(0x80066dac, 'Exec', 4, 'ot', function()
      local r = PCSX.getRegisters(); local k = string.format('%08x', r.GPR.n.a1)
      OTC[k] = (OTC[k] or 0) + 1 end)
    B2 = PCSX.addBreakpoint(tonumber(os.getenv('HK_FRAMEHOOK'), 16), 'Exec', 4, 'fh', function()
      local parts = {} for k, v in pairs(OTC) do parts[#parts+1] = k..'x'..v end OTC = {}
      a.L(string.format('FH vs=%d frame=%d pkt=%08x c301c=%d ot: %s', FR, a.r8(0x800c3010), a.r32(0x800b7978), a.r8(0x800c301c), table.concat(parts, ' '))) end)
  end)
end
if SCEN == 'dbg2' then
  C = {tile=0, link=0}
  at(14, function(a, n)
    PCSX.settings.emulator.Debug.Debug = true
    B1 = PCSX.addBreakpoint(tonumber(os.getenv('HK_PUTTILE'), 16), 'Exec', 4, 'pt', function()
      C.tile = C.tile + 1
      if C.tile % 20 == 1 then local r = PCSX.getRegisters()
        a.L(string.format('TILE #%d F%d pkt=%08x s4=%08x frame=%d od0=%08x od1=%08x', C.tile, n, a.r32(0x800b7978), r.GPR.n.s4, a.r8(0x800c3010), a.r32(r.GPR.n.s4), a.r32(r.GPR.n.s4+4))) end
    end)
  end)
  at(100, function(a, n) a.vram('v100') a.shot('s100') end)
  at(101, function(a, n) a.vram('v101') a.shot('s101') end)
  at(102, function(a, n) a.vram('v102') end)
end
if SCEN == 'hp' then
  local function hp(a, v) a.w8(0x800c51ac, v % 256) a.w8(0x800c51ad, math.floor(v / 256)) end
  local vals = {96, 60, 40, 15}
  for k, v in ipairs(vals) do
    at(60 + k*20, function(a, n) hp(a, v) end)
    at(70 + k*20, function(a, n) a.shot('hp'..v) end)
  end
  at(160, function(a, n) a.press(a.B.L2, 40) end)
  at(190, function(a, n) a.shot('l2') end)
  at(230, function(a, n) a.shot('l2after') end)
end
if SCEN == 'feat' then
  -- new features: HUD, L2 overlay, quick turn
  local function info(a, n, tag) a.L(string.format('%s F%d ang=%04x st=%02x/%02x hp=%d eq=%02x', tag, n,
      a.r16(0x800c5198), a.r8(0x800c51a9), a.r8(0x800c51aa), a.r16(0x800c51ac), a.r8(0x800c8689))) end
  at(70, function(a, n) info(a, n, 'START') a.shot('hud') a.press(a.B.L2, 40) end)
  at(100, function(a, n) a.shot('overlay') end)
  at(120, function(a, n) a.press(a.B.L2, 30) end)
  at(124, function(a, n) a.press(a.B.DOWN, 6) end)
  at(220, function(a, n) info(a, n, 'EQUIP') a.shot('hud_eq') a.press(a.B.L2, 40) end)
  at(240, function(a, n) a.shot('overlay_eq') end)
  at(270, function(a, n) info(a, n, 'PRETURN') a.press(a.B.SQUARE, 20) a.press(a.B.DOWN, 20) end)
  for k = 271, 286 do at(k, function(a, n) info(a, n, 'T') end) end
  at(300, function(a, n) info(a, n, 'TURNED') a.shot('turned') end)
  at(330, function(a, n) info(a, n, 'AFTER') a.shot('after') end)
end
if SCEN == 'invbg' then
  -- who rewrites the room background copy (0x801D10EC) around the inventory?
  local seen = {}
  at(50, function(a, n)
    PCSX.settings.emulator.Debug.Debug = true
    BGW = PCSX.addBreakpoint(0x801d10ec, 'Write', 0x25800, 'bg', function()
      local r = PCSX.getRegisters()
      local k = string.format('%08x/%08x', r.pc, r.GPR.n.ra)
      if not seen[k] then seen[k] = true a.L(string.format('BGWRITE pc=%s F%d sp=%08x', k, FR, r.GPR.n.sp)) end
    end)
    LDBP = PCSX.addBreakpoint(0x80014b1c, 'Exec', 4, 'ld', function()
      local r = PCSX.getRegisters()
      a.L(string.format('LOADFILE a0=%08x a1=%08x ra=%08x F%d', r.GPR.n.a0, r.GPR.n.a1, r.GPR.n.ra, FR)) end)
    SIBP = PCSX.addBreakpoint(0x80064408, 'Exec', 4, 'si', function()
      local r = PCSX.getRegisters()
      a.L(string.format('STOREIMAGE a1=%08x ra=%08x F%d', r.GPR.n.a1, r.GPR.n.ra, FR)) end)
  end)
  at(60, function(a, n) a.L('OPEN') a.press(a.B.START, 6) end)
  at(160, function(a, n) a.L('CLOSE') a.press(a.B.START, 6) end)
end
if SCEN == 'padmap' then
  local seq = {'SQUARE','DOWN','UP','LEFT','RIGHT','CROSS','R1','TRIANGLE','CIRCLE','L1','R2','L2'}
  for k, b in ipairs(seq) do
    at(50 + k*20, function(a, n) a.press(a.B[b], 8) end)
    at(54 + k*20, function(a, n) a.L(string.format('PAD %s raw=%08x new=%08x map=%04x mapnew=%04x', b, a.r32(0x800cfc04), a.r32(0x800cfc08), a.r16(0x800c8680), a.r16(0x800c8682))) end)
  end
end
if SCEN == 'turn' then
  local function snap(a, tag) local t = {} for i = 0, 0x1ff, 2 do t[i] = a.r16(0x800c5124 + i) end SNAP[tag] = t end
  SNAP = {}
  at(58, function(a, n) snap(a, 'a') a.press(a.B.RIGHT, 20) end)
  at(100, function(a, n) snap(a, 'b') a.press(a.B.RIGHT, 20) end)
  at(140, function(a, n) snap(a, 'c')
    for i = 0, 0x1ff, 2 do local x, y, z = SNAP.a[i], SNAP.b[i], SNAP.c[i]
      if x ~= y or y ~= z then a.L(string.format('OFF +%03x %04x %04x %04x', i, x, y, z)) end end end)
end
if SCEN == 'menuvram' then
  at(58, function(a, n) a.press(a.B.START, 6) end)
  at(160, function(a, n) a.vram('v_menu') a.dump('r_menu') a.shot('menu') a.press(a.B.START, 6) end)
  at(300, function(a, n) a.vram('v_back') a.dump('r_back') a.shot('back') end)
end
if SCEN == 'fire2' then
  -- quick-slot Beretta (slot 2), aim, fire: ammo must drop, sound bank loaded
  local function info(a, n, tag) a.L(string.format('%s F%d eq=%02x wpn=%02x ammo=%d vab=%02x vh=%08x', tag, n,
      a.r8(0x800c8689), a.r8(0x800c5126), a.r8(0x800c8787), a.r8(0x800cf9e9), a.r32(0x800f5400))) end
  at(58, function(a, n) info(a, n, 'START') end)
  at(60, function(a, n) a.press(a.B.L2, 30) end)
  at(66, function(a, n) a.press(a.B.DOWN, 6) end)
  at(180, function(a, n) info(a, n, 'EQUIPPED') a.shot('equipped') a.press(a.B.R1, 90) end)
  at(215, function(a, n) a.shot('aim') a.press(a.B.CROSS, 6) end)
  at(222, function(a, n) a.shot('fire') end)
  at(290, function(a, n) info(a, n, 'FIRED') a.shot('after') end)
end
if SCEN == 'cdlog' then
  -- log every CD sector DMA (dest, caller) around a quick-slot swap
  local cnt = 0
  at(50, function(a, n)
    PCSX.settings.emulator.Debug.Debug = true
    CDBP = PCSX.addBreakpoint(0x8007a5a0, 'Exec', 4, 'cd', function()
      local r = PCSX.getRegisters()
      cnt = cnt + 1
      if cnt < 400 then a.L(string.format('CD #%d dest=%08x len=%08x ra=%08x', cnt, r.GPR.n.a0, r.GPR.n.a1, r.GPR.n.ra)) end
    end)
    STK = PCSX.addBreakpoint(0x80014b1c, 'Exec', 4, 'ld', function()
      local r = PCSX.getRegisters()
      a.L(string.format('LOADFILE a0=%08x a1=%08x ra=%08x', r.GPR.n.a0, r.GPR.n.a1, r.GPR.n.ra))
    end)
  end)
  at(60, function(a, n) a.L('PRESS') a.press(a.B.L2, 30) end)
  at(66, function(a, n) a.press(a.B.DOWN, 6) end)
end
if SCEN == 'wbp' then
  -- who writes into the room background buffer during a quick-slot swap?
  local seen = {}
  at(58, function(a, n)
    PCSX.settings.emulator.Debug.Debug = true
    WBP = PCSX.addBreakpoint(tonumber(os.getenv('WBP_ADDR') or '801d10ec', 16), 'Write', 4, 'bg', function()
      local r = PCSX.getRegisters()
      local k = string.format('%08x/%08x', r.pc, r.GPR.n.ra)
      if not seen[k] then seen[k] = true a.L('WRITE pc='..k..string.format(' F%d', n)) end
    end)
  end)
  at(60, function(a, n) a.press(a.B.L2, 30) end)
  at(66, function(a, n) a.press(a.B.DOWN, 6) end)
end
-- DEAD_RANGES="a:b,a:b" : exec + write breakpoints over code believed dead
if (os.getenv('DEAD_RANGES') or '') ~= '' then
  DEADBP = {}
  at(15, function(a, n)
    PCSX.settings.emulator.Debug.Debug = true
    for r in os.getenv('DEAD_RANGES'):gmatch('[^,]+') do
      local lo, hi = r:match('(%x+):(%x+)'); lo = tonumber(lo, 16); hi = tonumber(hi, 16)
      for _, kind in ipairs({'Exec', 'Write'}) do
        DEADBP[#DEADBP + 1] = PCSX.addBreakpoint(lo, kind, hi - lo, 'dead', function()
          local rg = PCSX.getRegisters()
          a.L(string.format('DEADHIT %s pc=%08x ra=%08x range=%08x', kind, rg.pc, rg.GPR.n.ra, lo)) end)
      end
    end
    a.L('DEAD watch on')
  end)
end
local LAST = tonumber(os.getenv('HK_LAST') or '340')
return { step = function(n, a)
  FR = n
  if steps[n] then steps[n](a, n) end
  if EACH then EACH(a, n) return end
  if n >= 55 and n <= LAST and (n % 2 == 0) then st(a, n, 'S') end
  if n == LAST then a.quit() end
end }
