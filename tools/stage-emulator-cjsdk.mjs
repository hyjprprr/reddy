// Extract Cangjie compatibility libraries from a HarmonyOS emulator system.img (ext4).
// Usage: node tools/stage-emulator-cjsdk.mjs --image <system.img> --out <dir>
// Produces the layout expected under entry/libs/x86_64/runtime for emulators that
// lack /system/lib64/platformsdk/cjsdk (e.g. MateBook Pro 2in1 image).

import fs from 'node:fs';
import path from 'node:path';

const args = process.argv.slice(2);
let imagePath = '';
let outDir = '';
for (let i = 0; i < args.length; i++) {
  if (args[i] === '--image') imagePath = args[++i] || '';
  else if (args[i] === '--out') outDir = args[++i] || '';
}
if (!imagePath || !outDir) {
  console.error('Usage: node tools/stage-emulator-cjsdk.mjs --image <system.img> --out <dir>');
  process.exit(2);
}
if (!fs.existsSync(imagePath)) {
  console.error('Image not found: ' + imagePath);
  process.exit(1);
}

const fd = fs.openSync(imagePath, 'r');
function readAt(buf, len, pos) { fs.readSync(fd, buf, 0, len, pos); }

const sb = Buffer.alloc(1024);
readAt(sb, 1024, 1024);
const blocksCount = sb.readUInt32LE(4);
const firstDataBlock = sb.readUInt32LE(20);
const blockSize = 1024 << sb.readUInt32LE(24);
const blocksPerGroup = sb.readUInt32LE(32);
const inodesPerGroup = sb.readUInt32LE(40);
const inodeSize = sb.readUInt16LE(88);
const descSize = sb.readUInt16LE(254) || 32;
const featIncompat = sb.readUInt32LE(96);
const is64 = (featIncompat & 0x80) !== 0;
const gdtStart = (firstDataBlock + 1) * blockSize;

function groupDesc(g) {
  const buf = Buffer.alloc(descSize);
  readAt(buf, descSize, gdtStart + g * descSize);
  const lo = buf.readUInt32LE(8);
  const hi = descSize >= 64 ? buf.readUInt32LE(40) : 0;
  return lo + (is64 ? hi * 0x100000000 : 0);
}

function inode(ino) {
  const g = Math.floor((ino - 1) / inodesPerGroup);
  const idx = (ino - 1) % inodesPerGroup;
  const buf = Buffer.alloc(inodeSize);
  readAt(buf, inodeSize, groupDesc(g) * blockSize + idx * inodeSize);
  return buf;
}

function inodeMode(buf) { return buf.readUInt16LE(0); }
function inodeSizeBytes(buf) { return buf.readUInt32LE(4) + buf.readUInt32LE(108) * 0x100000000; }
function inodeFlags(buf) { return buf.readUInt32LE(32); }

function parseExtentNode(node, out, depthLeft) {
  if (node.readUInt16LE(0) !== 0xf30a) return;
  const depth = node.readUInt16LE(6);
  const entries = node.readUInt16LE(2);
  if (depth === 0) {
    for (let i = 0; i < entries; i++) {
      const off = 12 + i * 12;
      const logical = node.readUInt32LE(off);
      let len = node.readUInt16LE(off + 4);
      if (len > 32768) len -= 32768;
      const start = node.readUInt16LE(off + 6) * 0x100000000 + node.readUInt32LE(off + 8);
      out.push({ logical, physical: start, len });
    }
  } else if (depthLeft > 0) {
    for (let i = 0; i < entries; i++) {
      const off = 12 + i * 12;
      const block = node.readUInt32LE(off + 4) + node.readUInt16LE(off + 8) * 0x100000000;
      const child = Buffer.alloc(blockSize);
      readAt(child, blockSize, block * blockSize);
      parseExtentNode(child, out, depthLeft - 1);
    }
  }
}

function inodeRuns(buf) {
  const runs = [];
  if (inodeFlags(buf) & 0x80000) {
    const node = Buffer.alloc(blockSize);
    node.set(buf.subarray(40, 100), 0);
    parseExtentNode(node, runs, 4);
  } else {
    const ptrs = buf.subarray(40, 100);
    let logical = 0;
    for (let i = 0; i < 12; i++) {
      const p = ptrs.readUInt32LE(i * 4);
      if (p) runs.push({ logical: logical++, physical: p, len: 1 });
    }
  }
  return runs;
}

function readInodeData(buf) {
  const size = inodeSizeBytes(buf);
  const out = Buffer.alloc(size);
  const runs = inodeRuns(buf).sort((a, b) => a.logical - b.logical);
  for (const r of runs) {
    const start = r.logical * blockSize;
    if (start >= size) continue;
    const lenBytes = Math.min(r.len * blockSize, size - start);
    fs.readSync(fd, out, start, lenBytes, r.physical * blockSize);
  }
  return out;
}

function dirEntries(inoNum) {
  const data = readInodeData(inode(inoNum));
  const result = [];
  let off = 0;
  while (off + 8 <= data.length) {
    const num = data.readUInt32LE(off);
    const recLen = data.readUInt16LE(off + 4);
    const nameLen = data.readUInt8(off + 6);
    if (recLen < 8) break;
    if (num !== 0) {
      result.push({ name: data.subarray(off + 8, off + 8 + nameLen).toString('utf8'), inode: num });
    }
    off += recLen;
  }
  return result;
}

function lookup(p) {
  const parts = p.split('/').filter(Boolean);
  let ino = 2;
  for (const part of parts) {
    const hit = dirEntries(ino).find(e => e.name === part);
    if (!hit) return null;
    ino = hit.inode;
  }
  return ino;
}

function extract(inoNum, outPath) {
  const ib = inode(inoNum);
  const type = inodeMode(ib) & 0xf000;
  if (type === 0x4000) {
    fs.mkdirSync(outPath, { recursive: true });
    for (const e of dirEntries(inoNum)) {
      if (e.name === '.' || e.name === '..') continue;
      extract(e.inode, path.join(outPath, e.name));
    }
  } else if (type === 0x8000) {
    const data = readInodeData(ib);
    fs.mkdirSync(path.dirname(outPath), { recursive: true });
    fs.writeFileSync(outPath, data);
  } else if (type === 0xa000) {
    const size = inodeSizeBytes(ib);
    const target = size <= 60
      ? ib.subarray(40, 40 + size).toString('utf8')
      : readInodeData(ib).toString('utf8');
    const real = path.join(path.dirname(outPath), target);
    if (fs.existsSync(real)) fs.copyFileSync(real, outPath);
  }
}

const cjsdkIno = lookup('/system/lib64/platformsdk/cjsdk');
if (!cjsdkIno) {
  console.error('No /system/lib64/platformsdk/cjsdk in image: ' + imagePath);
  process.exit(1);
}
const utf16Ino = lookup('/system/lib64/platformsdk/libutf16string.z.so');
if (!utf16Ino) {
  console.error('No /system/lib64/platformsdk/libutf16string.z.so in image: ' + imagePath);
  process.exit(1);
}

fs.rmSync(outDir, { recursive: true, force: true });
fs.mkdirSync(outDir, { recursive: true });
extract(cjsdkIno, outDir);

const runtimeSub = path.join(outDir, 'runtime');
if (fs.existsSync(runtimeSub)) {
  for (const entry of fs.readdirSync(runtimeSub)) {
    const src = path.join(runtimeSub, entry);
    if (fs.statSync(src).isFile()) {
      fs.copyFileSync(src, path.join(outDir, entry));
    }
  }
}
const utf16Data = readInodeData(inode(utf16Ino));
fs.writeFileSync(path.join(outDir, 'libutf16string.z.so'), utf16Data);

let count = 0;
let bytes = 0;
for (const entry of fs.readdirSync(outDir)) {
  const st = fs.statSync(path.join(outDir, entry));
  if (st.isFile()) {
    count++;
    bytes += st.size;
  }
}
fs.closeSync(fd);
console.log(`staged ${count} files (${(bytes / 1024 / 1024).toFixed(1)} MB) -> ${outDir}`);
