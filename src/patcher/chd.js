/* CHD v5 reader for CD images (chdman createcd), browser and Node: reads
   only the hunks holding the requested frames. Codecs: cdlz (LZMA), cdzl
   (deflate), uncompressed and self-referencing hunks; cdfl (FLAC, used for
   audio) is refused. Ported from MAME (chd.cpp, chdcodec.cpp, huffman.cpp,
   bitstrm.h) and the LZMA SDK specification decoder (LzmaSpec.cpp).

   RE1Chd.open(file) -> chd ; chd.readSectors(firstFrame, count) -> Uint8Array
   of count * 2352 bytes (sector data, without subcode). file: something with
   slice(a, b).arrayBuffer() (a browser File, or the Node stand-in of the tests). */
(function (root) {
  'use strict';

  const FRAME = 2448, SECTOR = 2352;               /* CHD CD frame: sector + 96 bytes of subcode */

  /* ---- bit reader, most significant bit first (MAME bitstream_in) ---- */
  class Bits {
    constructor(u8) { this.d = u8; this.pos = 0; this.buf = 0; this.bits = 0; }
    peek(n) {
      while (this.bits < n) {
        const b = this.pos < this.d.length ? this.d[this.pos] : 0;
        this.pos++;
        this.buf = (this.buf << 8 | b) >>> 0;  /* keeps the low 32 bits, enough for n <= 24 */
        this.bits += 8;
      }
      return (this.buf >>> (this.bits - n)) & ((1 << n) - 1);
    }
    read(n) {
      if (n === 0) return 0;
      if (n > 24) { const hi = this.read(n - 16); return hi * 65536 + this.read(16); }
      const v = this.peek(n);
      this.bits -= n;
      return v;
    }
  }

  /* ---- canonical Huffman decoder of the compressed map (16 codes, 8 bits) ---- */
  function huffmanMap(bits) {
    const NUM = 16, MAX = 8, numbits = 4;
    const len = new Array(NUM).fill(0);
    for (let n = 0; n < NUM;) {
      let nb = bits.read(numbits);
      if (nb !== 1) len[n++] = nb;
      else {
        nb = bits.read(numbits);
        if (nb === 1) len[n++] = nb;
        else { let rep = bits.read(numbits) + 3; while (rep--) len[n++] = nb; }
      }
    }
    const histo = new Array(33).fill(0);
    for (const l of len) { if (l > MAX) throw new Error('CHD: bad map tree'); histo[l]++; }
    let start = 0;
    for (let l = 32; l > 0; l--) { const next = (start + histo[l]) >> 1; histo[l] = start; start = next; }
    const lookup = new Array(1 << MAX).fill(-1);
    for (let c = 0; c < NUM; c++) {
      const l = len[c];
      if (!l) continue;
      const code = histo[l]++, shift = MAX - l;
      for (let i = code << shift; i < (code + 1) << shift; i++) lookup[i] = (c << 4) | l;
    }
    return () => {
      const e = lookup[bits.peek(MAX)];
      if (e < 0) throw new Error('CHD: bad map code');
      bits.read(e & 15);
      return e >> 4;
    };
  }

  /* ---- LZMA decoder (raw stream, lc 3 lp 0 pb 2: chdman's settings) ---- */
  function lzma(src, outSize, lc, lp, pb) {
    const out = new Uint8Array(outSize);
    let pos = 1, range = 0xFFFFFFFF, code = 0;      /* first byte of the range coder is 0 */
    for (let i = 0; i < 4; i++) code = ((code << 8) | src[pos++]) >>> 0;
    const norm = () => { if (range < 0x1000000) { range = (range << 8) >>> 0; code = ((code << 8) | (pos < src.length ? src[pos++] : 0)) >>> 0; } };
    const bit = (p, i) => {
      const bound = (range >>> 11) * p[i];
      let b;
      if (code < bound) { range = bound; p[i] += (2048 - p[i]) >> 5; b = 0; }
      else { range -= bound; code -= bound; p[i] -= p[i] >> 5; b = 1; }
      norm();
      return b;
    };
    const direct = (n) => {
      let r = 0;
      while (n--) {
        range >>>= 1;
        let b = 0;
        if (code >= range) { code -= range; b = 1; }
        r = (r << 1 | b) >>> 0;
        norm();
      }
      return r;
    };
    const P = (n) => new Uint16Array(n).fill(1024);
    const tree = (p, base, n) => { let m = 1; for (let i = 0; i < n; i++) m = (m << 1) + bit(p, base + m); return m - (1 << n); };
    const rtree = (p, base, n) => { let m = 1, s = 0; for (let i = 0; i < n; i++) { const b = bit(p, base + m); m = (m << 1) + b; s |= b << i; } return s; };
    const lenDec = () => {
      const choice = P(2), low = P(16 << 3), mid = P(16 << 3), high = P(256);
      return (ps) => bit(choice, 0) === 0 ? tree(low, ps << 3, 3)
        : bit(choice, 1) === 0 ? 8 + tree(mid, ps << 3, 3) : 16 + tree(high, 0, 8);
    };
    const lit = P(0x300 << (lc + lp));
    const isMatch = P(12 << 4), isRep = P(12), isRepG0 = P(12), isRepG1 = P(12), isRepG2 = P(12), isRep0Long = P(12 << 4);
    const posSlot = P(4 << 6), posDec = P(115), align = P(16);
    const matchLen = lenDec(), repLen = lenDec();
    const pbMask = (1 << pb) - 1, lpMask = (1 << lp) - 1;
    let state = 0, rep0 = 0, rep1 = 0, rep2 = 0, rep3 = 0, op = 0;
    while (op < outSize) {
      const ps = op & pbMask;
      if (bit(isMatch, (state << 4) + ps) === 0) {      /* literal */
        const prev = op > 0 ? out[op - 1] : 0;
        const base = 0x300 * (((op & lpMask) << lc) + (prev >> (8 - lc)));
        let s = 1;
        if (state >= 7) {
          let mb = out[op - rep0 - 1];
          do {
            const m = (mb >> 7) & 1;
            mb <<= 1;
            const b = bit(lit, base + ((1 + m) << 8) + s);
            s = (s << 1) | b;
            if (m !== b) break;
          } while (s < 0x100);
        }
        while (s < 0x100) s = (s << 1) | bit(lit, base + s);
        out[op++] = s & 0xFF;
        state = state < 4 ? 0 : state < 10 ? state - 3 : state - 6;
        continue;
      }
      let len;
      if (bit(isRep, state) !== 0) {
        if (bit(isRepG0, state) === 0) {
          if (bit(isRep0Long, (state << 4) + ps) === 0) {   /* short rep */
            state = state < 7 ? 9 : 11;
            out[op] = out[op - rep0 - 1]; op++;
            continue;
          }
        } else {
          let d;
          if (bit(isRepG1, state) === 0) d = rep1;
          else { if (bit(isRepG2, state) === 0) d = rep2; else { d = rep3; rep3 = rep2; } rep2 = rep1; }
          rep1 = rep0; rep0 = d;
        }
        len = repLen(ps);
        state = state < 7 ? 8 : 11;
      } else {
        rep3 = rep2; rep2 = rep1; rep1 = rep0;
        len = matchLen(ps);
        state = state < 7 ? 7 : 10;
        const ls = len < 3 ? len : 3;
        const slot = tree(posSlot, ls << 6, 6);
        if (slot < 4) rep0 = slot;
        else {
          const nd = (slot >> 1) - 1;
          let d = ((2 | (slot & 1)) << nd) >>> 0;
          if (slot < 14) d += rtree(posDec, d - slot, nd);
          else d += direct(nd - 4) * 16 + rtree(align, 0, 4);
          rep0 = d >>> 0;
        }
        if (rep0 === 0xFFFFFFFF) break;                 /* end marker */
      }
      len += 2;
      if (rep0 >= op) throw new Error('CHD: bad LZMA distance');
      for (; len > 0 && op < outSize; len--, op++) out[op] = out[op - rep0 - 1];
    }
    return out;
  }

  /* ---- raw deflate (cdzl) ---- */
  async function inflateRaw(u8) {
    if (typeof process !== 'undefined' && process.versions && process.versions.node) {
      return new Uint8Array(require('zlib').inflateRawSync(u8));
    }
    const ds = new DecompressionStream('deflate-raw');
    const stream = new Blob([u8]).stream().pipeThrough(ds);
    return new Uint8Array(await new Response(stream).arrayBuffer());
  }

  /* ---- CRC-16 CCITT of a decompressed hunk (MAME crc16) ---- */
  function crc16(u8) {
    let c = 0xFFFF;
    for (let i = 0; i < u8.length; i++) {
      c ^= u8[i] << 8;
      for (let k = 0; k < 8; k++) c = c & 0x8000 ? ((c << 1) ^ 0x1021) & 0xFFFF : (c << 1) & 0xFFFF;
    }
    return c;
  }

  const be = (u8, o, n) => { let v = 0; for (let i = 0; i < n; i++) v = v * 256 + u8[o + i]; return v; };
  const fourcc = (u8, o) => String.fromCharCode(u8[o], u8[o + 1], u8[o + 2], u8[o + 3]);

  async function open(file) {
    const rd = async (a, n) => new Uint8Array(await file.slice(a, a + n).arrayBuffer());
    const h = await rd(0, 124);
    if (fourcc(h, 0) + fourcc(h, 4) !== 'MComprHD') throw new Error('not a CHD file');
    if (be(h, 12, 4) !== 5) throw new Error('CHD version ' + be(h, 12, 4) + ' (only v5)');
    const codecs = [0, 1, 2, 3].map(i => fourcc(h, 16 + 4 * i));
    const logical = be(h, 32, 8), mapOff = be(h, 40, 8), hunkBytes = be(h, 56, 4), unitBytes = be(h, 60, 4);
    if (be(h, 104, 20) !== 0) throw new Error('CHD with a parent: not supported');
    if (unitBytes !== FRAME) throw new Error('not a CD CHD');
    const hunks = Math.ceil(logical / hunkBytes);
    /* compressed map */
    const mh = await rd(mapOff, 16);
    const mapBytes = be(mh, 0, 4), firstOff = be(mh, 4, 6);
    const lenBits = mh[12], selfBits = mh[13], parentBits = mh[14];
    const bits = new Bits(await rd(mapOff + 16, mapBytes));
    const decode = huffmanMap(bits);
    const type = new Uint8Array(hunks);
    let last = 0, rep = 0;
    for (let i = 0; i < hunks; i++) {
      if (rep > 0) { type[i] = last; rep--; continue; }
      const v = decode();
      if (v === 7) { type[i] = last; rep = 2 + decode(); }                          /* RLE small */
      else if (v === 8) { type[i] = last; rep = 2 + 16 + (decode() << 4); rep += decode(); }  /* RLE large */
      else type[i] = last = v;
    }
    const off = new Array(hunks), len = new Uint32Array(hunks), crc = new Uint16Array(hunks);
    let cur = firstOff, lastSelf = 0;
    for (let i = 0; i < hunks; i++) {
      let t = type[i];
      if (t <= 3) { off[i] = cur; len[i] = bits.read(lenBits); cur += len[i]; crc[i] = bits.read(16); }
      else if (t === 4) { off[i] = cur; len[i] = hunkBytes; cur += hunkBytes; crc[i] = bits.read(16); }
      else if (t === 5) { off[i] = lastSelf = bits.read(selfBits); }
      else if (t === 9 || t === 10) { if (t === 10) lastSelf++; type[i] = 5; off[i] = lastSelf; }
      else if (t === 6 || t >= 11) { bits.read(t === 6 ? parentBits : 0); off[i] = 0; type[i] = 6; }
      else throw new Error('CHD: bad map entry');
    }
    const frames = hunkBytes / FRAME;
    const cache = new Map();

    async function hunk(i) {
      if (cache.has(i)) return cache.get(i);
      const t = type[i];
      let out;
      if (t === 5) out = await hunk(off[i]);
      else if (t === 6) throw new Error('CHD: parent hunk');
      else if (t === 4) out = await rd(off[i], hunkBytes);
      else {
        const src = await rd(off[i], len[i]);
        const codec = codecs[t];
        if (codec !== 'cdlz' && codec !== 'cdzl') throw new Error('CHD codec ' + codec + ' not supported');
        /* CD codec: ecc flags, base length, base (sectors), subcode (not needed) */
        const eccBytes = (frames + 7) >> 3, lb = hunkBytes < 65536 ? 2 : 3;
        const baseLen = be(src, eccBytes, lb), hdr = eccBytes + lb;
        const comp = src.subarray(hdr, hdr + baseLen);
        const base = codec === 'cdlz' ? lzma(comp, frames * SECTOR, 3, 0, 2) : await inflateRaw(comp);
        const sub = await inflateRaw(src.subarray(hdr + baseLen));   /* subcode: deflate in both codecs */
        out = new Uint8Array(hunkBytes);
        for (let f = 0; f < frames; f++) {
          out.set(base.subarray(f * SECTOR, (f + 1) * SECTOR), f * FRAME);
          out.set(sub.subarray(f * 96, (f + 1) * 96), f * FRAME + SECTOR);
          if (src[f >> 3] & (1 << (f & 7))) regenerate(out.subarray(f * FRAME, f * FRAME + SECTOR));
        }
      }
      if (t !== 5 && crc16(out) !== crc[i]) throw new Error('CHD: hunk ' + i + ' damaged (CRC)');
      if (cache.size > 64) cache.clear();
      cache.set(i, out);
      return out;
    }

    async function readSectors(first, count) {
      const res = new Uint8Array(count * SECTOR);
      for (let k = 0; k < count; k++) {
        const fr = first + k, h = await hunk(Math.floor(fr / frames));
        const o = (fr % frames) * FRAME;
        res.set(h.subarray(o, o + SECTOR), k * SECTOR);
      }
      return res;
    }
    return { codecs, hunks, hunkBytes, logical, readSectors };
  }

  /* sync header + ECC put back: the compressor removes them when they can be
     recomputed. Mode 2 (PS1 discs): P and Q are computed with the 4 header
     bytes taken as zero; mode 1: over the sector as it is. */
  const SYNC = [0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x00];
  function regenerate(s) {
    s.set(SYNC, 0);
    const P = root.RE1Patch && root.RE1Patch.eccPQ;
    if (!P) throw new Error('CHD: ECC regeneration needs core.js');
    const mode2 = s[15] === 2, saved = s.slice(12, 16);
    if (mode2) s.fill(0, 12, 16);
    P(s, 86, 24, 2, 86, 0x81C);
    P(s, 52, 43, 86, 88, 0x8C8);
    if (mode2) s.set(saved, 12);
  }

  root.RE1Chd = { open, lzma, crc16 };
})(typeof window !== 'undefined' ? window : globalThis);
