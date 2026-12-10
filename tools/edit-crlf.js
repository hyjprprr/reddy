/**
 * 按 CRLF 精确替换文件里的文本块。
 *
 * 仓库里的 .ets 全是 CRLF 行尾，Edit 工具用 LF 拼 old_string 时匹配不上，
 * 于是改文件这件事本身变成反复试错。这里把换行统一成 LF 再比对、再还原，
 * 让替换只关心内容不关心行尾。
 *
 * 用法：node tools/edit-crlf.js <相对路径> <oldFile> <newFile>
 * oldFile/newFile 里放替换前后的片段（各自 LF 行尾即可）。
 */
const fs = require('fs');
const path = require('path');

const [, , target, oldPath, newPath] = process.argv;
if (!target || !oldPath || !newPath) {
  console.error('usage: node tools/edit-crlf.js <file> <old-snippet> <new-snippet>');
  process.exit(2);
}

const abs = path.resolve(__dirname, '..', target);
const original = fs.readFileSync(abs, 'utf8');
const crlf = original.includes('\r\n');
const norm = (s) => s.replace(/\r\n/g, '\n');

const oldText = norm(fs.readFileSync(oldPath, 'utf8'));
const newText = norm(fs.readFileSync(newPath, 'utf8'));

const haystack = norm(original);
const count = haystack.split(oldText).length - 1;
if (count === 0) {
  console.error('NO MATCH in ' + target);
  process.exit(1);
}
if (count > 1) {
  console.error('AMBIGUOUS (' + count + ' matches) in ' + target);
  process.exit(1);
}

const updated = haystack.replace(oldText, newText);
fs.writeFileSync(abs, crlf ? updated.replace(/\n/g, '\r\n') : updated, 'utf8');
console.log('OK ' + target);
