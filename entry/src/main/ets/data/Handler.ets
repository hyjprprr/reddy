import { CangjieWireNode } from '../cj/CangjieBridge';
import { PageRequest, ValueView, WriteOp } from './DataTypes';

/**
 * 一类数据结构的读写契约。
 *
 * 用抽象类而不是 interface：这份代码同时要在 ArkTS 与 Node 的
 * `--experimental-strip-types` 下运行，interface 在类型擦除后不留任何运行时导出，
 * `import { ValueHandler }` 会直接变成「模块没有这个导出」的链接错误。
 * 抽象类既有类型约束又有运行时实体，两边都成立。
 *
 * 刻意只暴露「计划」与「解码」两步，而不是 `read()` 一步到底：
 * - `readPlan` 只拼命令，不发命令，因此可以在单测里逐条断言命令拼得对不对；
 * - `decode` 只吃回复，不碰网络，因此可以用构造的回复验证解错、空值、类型不符等分支。
 *
 * 写入同理：`writePlan` 只产出命令，具体的发送、只读拦截与错误归一在 `ValueWriter` 里做。
 * 这样「要不要写」和「写什么」是两个可以分别验证的问题。
 */
export abstract class ValueHandler {
  /** 逻辑类型标识，同时作为注册表的键。 */
  abstract id(): string;
  /** 界面标签，如 `Hash`、`Bitmap（底层 string）`。 */
  abstract label(): string;
  /** 体积估算的含义：字节或元素个数。 */
  abstract sizeKind(): string;
  /** 成本最低的体积命令；无法估算时返回空数组。 */
  abstract sizeCommand(key: string): string[];
  /** 读一页所需的命令，按顺序发送，解码时按同一顺序取用。 */
  abstract readPlan(key: string, page: PageRequest): string[][];
  /** 把 `readPlan` 的回复解成视图。回复可能含错误，必须自行降级而不是抛异常。 */
  abstract decode(replies: CangjieWireNode[], page: PageRequest): ValueView;
  /** 写入命令；不支持的操作返回空数组，由 `ValueWriter` 转成明确的「不支持」而不是静默成功。 */
  abstract writePlan(op: WriteOp): string[][];
}
