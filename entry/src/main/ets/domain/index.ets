/**
 * domain 层入口。
 *
 * 纯领域逻辑：数据类型处理器、内容探测、写命令与高危命令策略。
 * 该层不依赖 UI 与系统能力，可被单元测试直接覆盖。
 */
export const DOMAIN_LAYER: string = 'domain';
