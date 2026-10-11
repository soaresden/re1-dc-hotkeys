// node tools/test_chd.js <image.chd> <orig.bin> <first sector> <count> : the
// browser CHD reader must give the same sectors as the .bin
const fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..');
require(path.join(root, 'src', 'patcher', 'core.js'));
require(path.join(root, 'src', 'patcher', 'chd.js'));
const [chdPath, binPath, first, count] = process.argv.slice(2);
const file = (p) => ({ size: fs.statSync(p).size, slice(a, b) { return { arrayBuffer: async () => {
  const fd = fs.openSync(p, 'r'), u = Buffer.alloc(b - a); fs.readSync(fd, u, 0, b - a, a); fs.closeSync(fd);
  return u.buffer.slice(u.byteOffset, u.byteOffset + u.length); } }; } });
(async () => {
  const t0 = Date.now();
  const chd = await globalThis.RE1Chd.open(file(chdPath));
  const got = await chd.readSectors(+first, +count);
  const ms = Date.now() - t0;
  const fd = fs.openSync(binPath, 'r'), ref = Buffer.alloc(+count * 2352);
  fs.readSync(fd, ref, 0, ref.length, +first * 2352); fs.closeSync(fd);
  console.log('codecs', chd.codecs.join(','), 'hunks', chd.hunks, '| identical:', Buffer.compare(Buffer.from(got), ref) === 0, '|', ms, 'ms');
})().catch(e => { console.log('ERROR', e.message); process.exit(1); });
