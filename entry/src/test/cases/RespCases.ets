/**
 * 协议层测试用例。
 *
 * 用例与断言实现分离：同一份数据同时被 Hypium 单测（设备/IDE 内）与
 * `tools/verify-resp.mjs`（本地 Node）消费，避免两套期望值各写一遍再各自漂移。
 */

/** 正常解析用例：把 RESP 文本按 chunks 依次喂给解析器，期望得到 expected 描述的单个值。 */
export class ParseCase {
  readonly name: string;
  readonly chunks: string[];
  readonly expected: string;

  constructor(name: string, chunks: string[], expected: string) {
    this.name = name;
    this.chunks = chunks;
    this.expected = expected;
  }
}

/** 二进制解析用例：payload 为完整帧的字节序列。 */
export class BinaryParseCase {
  readonly name: string;
  readonly payload: number[];
  readonly expected: string;

  constructor(name: string, payload: number[], expected: string) {
    this.name = name;
    this.payload = payload;
    this.expected = expected;
  }
}

/** 非法输入用例：期望返回 error 状态，且消息包含 fragment。 */
export class FaultCase {
  readonly name: string;
  readonly bytes: string;
  readonly fragment: string;

  constructor(name: string, bytes: string, fragment: string) {
    this.name = name;
    this.bytes = bytes;
    this.fragment = fragment;
  }
}

/** 编码用例：args 编码后应等于 expected 的完整线格式。 */
export class EncodeCase {
  readonly name: string;
  readonly args: string[];
  readonly expected: string;

  constructor(name: string, args: string[], expected: string) {
    this.name = name;
    this.args = args;
    this.expected = expected;
  }
}

/** 逐字节切分用例：把一个完整帧拆成单字节依次投喂，验证半包处理。 */
export class SplitCase {
  readonly name: string;
  readonly frame: string;
  readonly expected: string;

  constructor(name: string, frame: string, expected: string) {
    this.name = name;
    this.frame = frame;
    this.expected = expected;
  }
}

export const SPLIT_CASES: SplitCase[] = [
  new SplitCase('嵌套结构', '*2\r\n%1\r\n+k\r\n,1.5\r\n~1\r\n+x\r\n', '*2[%1{+k=>,1.5},~1[+x]]'),
  new SplitCase('批量长度被切断', '$12\r\nhello world!\r\n', '$12:hello world!'),
  new SplitCase('嵌套数组含空 bulk', '*2\r\n*2\r\n$3\r\nabc\r\n$0\r\n\r\n:5\r\n',
    '*2[*2[$3:abc,$0:],:5]'),
  new SplitCase('verbatim 含中文', '=13\r\ntxt:你好呀\r\n', '=txt:你好呀')
];

export const PARSE_CASES: ParseCase[] = [
  new ParseCase('简单字符串', ['+OK\r\n'], '+OK'),
  new ParseCase('空简单字符串', ['+\r\n'], '+'),
  new ParseCase('错误响应', ['-ERR unknown command\r\n'], '-ERR unknown command'),
  new ParseCase('整数', [':1000\r\n'], ':1000'),
  new ParseCase('负整数', [':-42\r\n'], ':-42'),
  new ParseCase('批量字符串', ['$5\r\nhello\r\n'], '$5:hello'),
  new ParseCase('空批量字符串', ['$0\r\n\r\n'], '$0:'),
  new ParseCase('空批量（RESP2 null）', ['$-1\r\n'], '_'),
  new ParseCase('空数组（RESP2 null）', ['*-1\r\n'], '_'),
  new ParseCase('空数组', ['*0\r\n'], '*0[]'),
  new ParseCase('数组与整数混合', ['*2\r\n$3\r\nfoo\r\n:42\r\n'], '*2[$3:foo,:42]'),
  new ParseCase('嵌套数组', ['*2\r\n*1\r\n:1\r\n*0\r\n'], '*2[*1[:1],*0[]]'),
  new ParseCase('RESP3 空值', ['_\r\n'], '_'),
  new ParseCase('RESP3 映射', ['%2\r\n+a\r\n:1\r\n+b\r\n:2\r\n'], '%2{+a=>:1,+b=>:2}'),
  new ParseCase('RESP3 集合', ['~2\r\n+a\r\n+b\r\n'], '~2[+a,+b]'),
  new ParseCase('RESP3 双精度', [',3.14\r\n'], ',3.14'),
  new ParseCase('RESP3 无穷大', [',-inf\r\n'], ',-inf'),
  new ParseCase('RESP3 布尔真', ['#t\r\n'], '#t'),
  new ParseCase('RESP3 布尔假', ['#f\r\n'], '#f'),
  new ParseCase('RESP3 大数', ['(123456789012345678901234567890\r\n'], '(123456789012345678901234567890'),
  new ParseCase('RESP3 verbatim', ['=15\r\ntxt:Some string\r\n'], '=txt:Some string'),
  new ParseCase('RESP3 推送', ['>3\r\n+message\r\n+chan\r\n+payload\r\n'], '>3[+message,+chan,+payload]'),
  new ParseCase('RESP3 属性', ['|1\r\n+key\r\n+val\r\n+OK\r\n'], '|{+key=>+val}=>+OK'),
  new ParseCase('中文批量字符串', ['$6\r\n你好\r\n'], '$6:\\xE4\\xBD\\xA0\\xE5\\xA5\\xBD'),
  new ParseCase('四字节字符', ['$4\r\n😀\r\n'], '$4:\\xF0\\x9F\\x98\\x80')
];

export const BINARY_PARSE_CASES: BinaryParseCase[] = [
  new BinaryParseCase('二进制批量字符串',
    [0x24, 0x33, 0x0D, 0x0A, 0x00, 0xFF, 0x41, 0x0D, 0x0A], '$3:\\x00\\xFFA')
];

export const FAULT_CASES: FaultCase[] = [
  new FaultCase('未知类型字节', 'x\r\n', 'unexpected type byte'),
  new FaultCase('非法批量长度', '$-2\r\n', 'invalid bulk length'),
  new FaultCase('批量长度超上限', '$2000000000\r\n', 'exceeds limit'),
  new FaultCase('聚合长度超上限', '*2000000\r\n', 'exceeds limit'),
  new FaultCase('非数字整数', ':abc\r\n', 'invalid number'),
  new FaultCase('整数尾部脏字符', ':12a\r\n', 'invalid number'),
  new FaultCase('非法布尔', '#x\r\n', 'invalid boolean'),
  new FaultCase('verbatim 过短', '=3\r\ntxt\r\n', 'too short'),
  new FaultCase('批量串缺少 CRLF', '$3\r\nabcX\r\n', 'not terminated by CRLF'),
  new FaultCase('非法双精度', ',abc\r\n', 'invalid double'),
  new FaultCase('空数字', ':\r\n', 'empty number')
];

export const ENCODE_CASES: EncodeCase[] = [
  new EncodeCase('单参数', ['PING'], '*1\r\n$4\r\nPING\r\n'),
  new EncodeCase('含空格的参数', ['SET', 'k', 'a b'],
    '*3\r\n$3\r\nSET\r\n$1\r\nk\r\n$3\r\na b\r\n'),
  new EncodeCase('空字符串参数', ['GET', ''],
    '*2\r\n$3\r\nGET\r\n$0\r\n\r\n'),
  new EncodeCase('含引号的参数', ['SET', 'k', 'he said "hi"'],
    '*3\r\n$3\r\nSET\r\n$1\r\nk\r\n$12\r\nhe said "hi"\r\n'),
  new EncodeCase('中文参数', ['SET', 'name', '值'],
    '*3\r\n$3\r\nSET\r\n$4\r\nname\r\n$3\r\n值\r\n'),
  new EncodeCase('零参数', [], '*0\r\n')
];

/** 生成 levels 层嵌套数组，用于验证深度上限。 */
export function deepNesting(levels: number): string {
  const parts: string[] = [];
  for (let i: number = 0; i < levels; i++) {
    parts.push('*1\r\n');
  }
  parts.push(':1\r\n');
  return parts.join('');
}

/** 二进制参数用例，用于验证编码的二进制安全与往返一致性。 */
export const BINARY_ARGS: Array<string | Uint8Array> =
  ['SET', 'k', new Uint8Array([0x00, 0xFF, 0x41])];
export const BINARY_ARGS_EXPECTED: string = '*3[$3:SET,$1:k,$3:\\x00\\xFFA]';
