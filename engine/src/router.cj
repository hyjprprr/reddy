package reddy_engine

import reddy_engine.core.*

import std.convert.Parsable

/**
 * 路由层。
 *
 * 三种拓扑（Standalone / Sentinel / Cluster）对上层暴露同一个接口，
 * 区别只在于「一条命令该发到哪个连接」。上层视图与 ViewModel 永远只持有
 * `CommandRouter`，因此从单机切到集群不需要改任何界面代码。
 */

public const TOPO_STANDALONE: String = "standalone"
public const TOPO_SENTINEL: String = "sentinel"
public const TOPO_CLUSTER: String = "cluster"

public interface RouterExecutor {
    func execute(command: Array<String>): RespValue
}

public interface CommandRouter {
    func topology(): String
    func execute(command: Array<String>): RespValue
    /** 当前生效的库号。集群下恒为 0，因为集群只支持 db0。 */
    func currentDb(): Int64
    /**
     * 显式推进当前库号。切库入口在 SELECT 成功后调用：
     * execute 内部的隐式 observe 在部分会话包装下不会回写到界面持有的 Router，
     * 显式 setter 让事实源的更新不依赖包装链。
     */
    func setCurrentDb(db: Int64): Unit
    /** 连接重建后清掉路由缓存（槽位表、主节点地址等）。 */
    func reset(): Unit
}

/**
 * 单机路由：只有一条连接，没有第二条路可走。
 *
 * 它唯一需要维护的状态是「库号」——用户在控制台敲了 `SELECT 3` 之后，
 * 界面上的当前库必须跟着变，否则后续操作说明与实际数据不在同一个库里。
 * 这个状态只能由路由层记录：`SELECT` 是连接级副作用，不影响回复内容。
 */
public class StandaloneRouter <: CommandRouter {
    private let conn: RouterExecutor
    private var db: Int64

    public init(conn: RouterExecutor) {
        this.conn = conn
        this.db = 0
    }

    public init(conn: RouterExecutor, initialDb: Int64) {
        this.conn = conn
        this.db = initialDb
    }

    public func topology(): String {
        return TOPO_STANDALONE
    }

    public func currentDb(): Int64 {
        return this.db
    }

    public func setCurrentDb(db: Int64): Unit {
        this.db = db
    }

    public func execute(command: Array<String>): RespValue {
        let reply = this.conn.execute(command)
        this.db = nextDbAfter(this.db, command, reply)
        return reply
    }

    /** 单机路由没有缓存可清；保留方法是为了让上层不必判断拓扑类型。 */
    public func reset(): Unit {
    }
}

/**
 * 跟踪 `SELECT` 的结果，返回执行之后的库号。
 *
 * 抽成函数而不是各路由自己写一遍：Sentinel 路由在切换主节点后也要继续跟库，
 * 两份实现只要有一处忘了「失败时不要跟随」，用户就会在界面上看到 db3、
 * 而命令实际落在 db0——这是最危险的一类界面错误。
 *
 * 只在成功时更新：失败的 `SELECT` 并没有切换库。
 */
public func nextDbAfter(currentDb: Int64, command: Array<String>, reply: RespValue): Int64 {
    if (routerIsError(reply)) {
        return currentDb
    }
    if (command.size != 2) {
        return currentDb
    }
    if (command[0].toAsciiLower() != "select") {
        return currentDb
    }
    let target = parseDbIndex(command[1])
    return if (target >= 0) { target } else { currentDb }
}

func routerIsError(reply: RespValue): Bool {
    match (reply) {
        case RespError(_) => return true
        case _ => return false
    }
}

/**
 * 解析库号参数。
 *
 * 只接受纯十进制数字：`SELECT -1`、`SELECT 1.0`、`SELECT 0x10` 在服务端都会被拒，
 * 这里提前判为「不是合法库号」，从而不去污染当前库号。
 */
public func parseDbIndex(text: String): Int64 {
    if (text.size == 0) {
        return -1
    }
    for (r in text.toRuneArray()) {
        if (r < r'0' || r > r'9') {
            return -1
        }
    }
    try {
        return Int64.parse(text)
    } catch (err: Exception) {
        return -1
    }
}

/** 控制台等调用方直接走 router 时的只读护栏：写命令在这里拒掉。 */
public func routerAllows(command: Array<String>, readOnly: Bool): Bool {
    return !readOnly || !isWriteCommandArgs(command)
}
