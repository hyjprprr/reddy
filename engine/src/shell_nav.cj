package reddy_engine

import std.collection.ArrayList
import reddy_engine.i18n.tr

/**
 * 窄屏导航栈。
 * 只维护「当前看到第几层」，不管怎么用——单栏靠它逐级进出，双栏/三栏
 * 只读它的栈顶来决定选中态。UI 的 NavPathStack 是 UI 对象，而「重复 push」
 * 「返回到某一层」这类顺序问题恰恰是最容易写错的部分。
 */
public class ShellNav {
    private let stack = ArrayList<String>()
    /** 当前选中的连接 id 与键名；切连接时一起清掉。 */
    public var connectionId: String = ""
    public var selectedKey: String = ""

    public init() {
        this.stack.add(SCREEN_CONNS)
    }

    public func reset(screen: String): Unit {
        this.stack.clear()
        this.stack.add(screen)
    }

    public func depth(): Int64 {
        return this.stack.size
    }

    public func current(): String {
        return this.stack[this.stack.size - 1]
    }

    public func root(): String {
        return this.stack[0]
    }

    /** 按层取屏幕标识：桥接层把栈同步回 ArkTS 时使用。 */
    public func at(index: Int64): String {
        if (index < 0 || index >= this.stack.size) {
            return ""
        }
        return this.stack[index]
    }

    /** 栈里是否已有这一层：宽屏同时展示时，返回操作要跳回而不是再叠一层。 */
    public func contains(screen: String): Bool {
        for (item in this.stack) {
            if (item == screen) {
                return true
            }
        }
        return false
    }

    /** 进入某一层；已经在栈里就先截断到那一层再返回。 */
    public func push(screen: String): String {
        let at = this.indexOf(screen)
        if (at >= 0) {
            while (this.stack.size > at + 1) {
                this.stack.remove(at: this.stack.size - 1)
            }
            return this.current()
        }
        this.stack.add(screen)
        return this.current()
    }

    /** 返回上一层；已经在根上则返回空串，调用方据此决定是否退出应用。 */
    public func pop(): String {
        if (this.stack.size <= 1) {
            return ""
        }
        this.stack.remove(at: this.stack.size - 1)
        return this.current()
    }

    func indexOf(screen: String): Int64 {
        var i: Int64 = 0
        while (i < this.stack.size) {
            if (this.stack[i] == screen) {
                return i
            }
            i += 1
        }
        return -1
    }

    /**
     * 选中一个键。
     * 单栏要多进一层值详情；宽屏值栏本来就在旁边，栈不动，只换选中项。
     */
    public func selectKey(key: String, singleColumn: Bool): String {
        this.selectedKey = key
        if (singleColumn) {
            return this.push(SCREEN_VALUE)
        }
        return this.current()
    }

    /**
     * 切换连接：键列表与选中状态必须一起清空，避免跨实例展示错误数据。
     * 栈保持「连接 → 键」两层而不是直接把键当根。
     */
    public func switchConnection(connectionId: String): Unit {
        this.connectionId = connectionId
        this.selectedKey = ""
        this.reset(SCREEN_CONNS)
        this.push(SCREEN_KEYS)
    }

    /** 进入消息工作台：先把栈收回连接列表，再压一层工作台。 */
    public func openWorkbench(): String {
        this.reset(SCREEN_CONNS)
        return this.push(SCREEN_PUBSUB)
    }

    /** 离开消息工作台：栈回到根。 */
    public func closeWorkbench(): String {
        this.reset(SCREEN_CONNS)
        return this.current()
    }

    /** 面包屑文本，例如「prod-cache › 键 › user:1001」。 */
    public func describe(connName: String): String {
        let parts = ArrayList<String>()
        parts.add(if (connName.size > 0) { connName } else { tr("nav.noConnection") })
        if (this.contains(SCREEN_PUBSUB)) {
            parts.add(tr("nav.pubsubFull"))
            return joinText(parts.toArray(), " › ")
        }
        if (this.contains(SCREEN_KEYS)) {
            parts.add(tr("key.tab"))
        }
        if (this.contains(SCREEN_VALUE) && this.selectedKey.size > 0) {
            parts.add(this.selectedKey)
        }
        return joinText(parts.toArray(), " › ")
    }
}
