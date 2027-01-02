package reddy_engine

import reddy_engine.core.RespValue
import reddy_engine.i18n.tr

/** 只暴露数据层需要的执行能力，便于用假执行器做单测。 */
public interface BatchExecutor {
    func executeBatch(commands: Array<Array<String>>): Array<RespValue>
}

/**
 * 读取一页内容。
 *
 * 这里不做缓存：详情页可能开着自动刷新，缓存会让「刷新」变成「显示上次的旧值」。
 * 需要减少请求的是「同一行问多个属性」这类场景，那由 `executeBatch` 合并往返解决，
 * 而不是靠缓存牺牲新鲜度。
 */
public class ValueReader {
    private let executor: BatchExecutor
    private let hasJson: Bool

    public init(executor: BatchExecutor, hasJson: Bool) {
        this.executor = executor
        this.hasJson = hasJson
    }

    /**
     * `override` 是用户手动选择的视图类型（空串表示按自动判定）。
     * 手动切换必须绕过自动判定，否则 bitmap 误判时用户永远切不回文本视图。
     *
     * 没有手动选择时优先用 `meta.typeId`：它是 `KeyMetaReader` 拿着值头部样本判定出来的
     * 逻辑类型（HLL / bitmap）。如果在这里用空样本重新推断，`TYPE` 只会说 string，
     * 于是 HLL 会被当成普通字符串读——`PFCOUNT` 的调用被换成了 `GETRANGE`，
     * 界面上出现的是一屏 `HYLL…` 的二进制头。
     */
    public func read(meta: KeyMeta, page: PageRequest, override: String): ValueView {
        // override 是「同族字节的另一种看法」，不是任意改写底层类型的开关。
        // 若与 TYPE 冲突（例如 stale 的偏好让 hash 键走 string），宁可忽略它——
        // 否则会向服务端发 WRONGTYPE 命令，解码层拆错误回复还有越界风险。
        let safeOverride = if (override.size > 0 && canSwitchView(meta.rawType, override)) { override } else { "" }
        let resolved = if (safeOverride.size > 0) {
            safeOverride
        } else if (meta.typeId != meta.rawType) {
            meta.typeId
        } else {
            ""
        }
        let typeId = TypeRegistry(this.hasJson).resolve(meta.rawType, meta.encoding, TypeSample(), resolved)
        match (handlerFor(typeId, this.hasJson)) {
            case Some(handler) =>
                let commands = handler.readPlan(meta.key, page)
                if (commands.size == 0) {
                    let empty = ValueView.empty(handler.id())
                    empty.label = handler.label()
                    empty.note = tr("value.noView")
                    return empty
                }
                let replies = this.executor.executeBatch(commands)
                let view = handler.decode(replies, page)
                view.typeId = handler.id()
                return view
            case None =>
                let missing = ValueView.empty(T_UNKNOWN)
                missing.note = tr("value.noView")
                return missing
        }
    }
}
