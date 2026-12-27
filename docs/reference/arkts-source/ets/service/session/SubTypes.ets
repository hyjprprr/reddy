import { PubMessage } from '../../shell/PubSubModel';

/** 单条消息回调：频道 + 内容。 */
export type MessageListener = (channel: string, payload: string) => void;

/** 工作台用的富消息回调：带时间、模式标记与命中模式。 */
export type RichMessageListener = (message: PubMessage) => void;

/** 连接状态变化回调：connected / closed / failed。 */
export type SubStateListener = (state: string, detail: string) => void;
