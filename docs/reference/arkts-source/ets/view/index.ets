import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
/**
 * view 层入口。
 *
 * 视图层只负责布局与交互，不直接访问协议层或持久化；所有数据经 vm 层提供。
 * 具体子模块（shell / keys / value / server / console / settings / about）随任务逐步建立。
 */
export const VIEW_LAYER: string = 'view';
