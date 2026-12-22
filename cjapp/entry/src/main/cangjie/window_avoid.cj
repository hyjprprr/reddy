package ohos_app_cangjie_entry

import kit.ArkUI.{AvoidAreaType, Window, WindowCallbackType, getDefaultDisplaySync, getLastWindow}
import kit.PerformanceAnalysisKit.Hilog
import ohos.business_exception.BusinessException
import ohos.callback_invoke.Callback1Argument

/*
 * 窗口避让：底部手势条与键盘。
 *
 * 窗口切成全屏布局后，页面根节点用 expandSafeArea 铺满整屏，底部手势条区域
 * 需要应用自己让位：这里读出避让区高度（px → vp）存成模块级数值，界面构建时
 * 读取——底部导航胶囊按它抬高，列表末尾也按它留白。
 *
 * 之所以用「模块级数值 + 构建时读」而不是 @State/@StorageProp：窗口回调与
 * aboutToAppear 都在组件首次构建之外触发，仓颉这一版里这些路径写不进可观察
 * 状态（实测改 @State 不触发 ForEach 条目重建，@StorageProp 也读不到窗口层写入
 * 的值）。避让高度在窗口生命周期内稳定，构建时读静态值即可。
 *
 * 键盘：仍走系统默认的 RESIZE 避让（仓颉 UIContext 未暴露 setKeyboardAvoidMode），
 * 键盘弹起时窗口收缩、内容整体上移，实测输入框不会被遮挡；这里订阅键盘高度
 * 只为在键盘盖住手势条时把底部留白清零。
 */

var windowInsetTop: Int64 = 0
var windowInsetBottom: Int64 = 0

/** 状态栏高度（vp）：顶栏在构建时用它把内容让到状态栏下方。 */
func currentInsetTop(): Int64 {
    return windowInsetTop
}

/** 底部手势条高度（vp，键盘弹起时为 0）。 */
func currentInsetBottom(): Int64 {
    return windowInsetBottom
}

/** 键盘是否弹起（供日志与后续扩展使用）。 */
var windowKeyboardUp: Bool = false

/** px 换算 vp：避让区给的是 px，界面尺寸用 vp。 */
func pxToVpValue(px: UInt32): Int64 {
    try {
        let density = Float64(getDefaultDisplaySync().densityPixels)
        if (density <= 0.0) {
            return Int64(px)
        }
        return Int64(Float64(px) / density + 0.5)
    } catch (err: Exception) {
        return Int64(px)
    }
}

/** 重读系统栏避让高度。 */
func refreshWindowInsets(win: Window): Unit {
    var top: Int64 = 0
    var bottom: Int64 = 0
    try {
        top = pxToVpValue(win.getWindowAvoidArea(AvoidAreaType.TypeSystem).topRect.height)
        bottom = pxToVpValue(win.getWindowAvoidArea(AvoidAreaType.TypeNavigationIndicator).bottomRect.height)
    } catch (err: Exception) {
        Hilog.warn(1, "ReddyCJ", "避让区读取失败 ${err}")
    }
    if (top < 0) {
        top = 0
    }
    if (bottom < 0) {
        bottom = 0
    }
    windowInsetTop = top
    windowInsetBottom = bottom
    Hilog.info(1, "ReddyCJ", "insets top=${top} bottom=${bottom} keyboard=${windowKeyboardUp}")
}

/** 键盘高度回调（px，0 表示收起）：键盘弹起时手势条被盖住，底部留白清零。 */
class KeyboardHeightObserver <: Callback1Argument<UInt32> {
    private let win: Window

    init(win: Window) {
        this.win = win
    }

    public override func invoke(err: ?BusinessException, arg: UInt32): Unit {
        windowKeyboardUp = arg > 0
        if (arg > 0) {
            windowInsetBottom = 0
        } else {
            refreshWindowInsets(this.win)
        }
        Hilog.info(1, "ReddyCJ", "keyboard=${windowKeyboardUp} bottom=${windowInsetBottom}")
    }
}

/** 从当前 ability 上下文拿主窗口：全屏布局 + 订阅键盘高度变化 + 首次读数。 */
func setupWindowAvoid(): Unit {
    match (appContext) {
        case Some(ctx) =>
            try {
                let win = getLastWindow(ctx)
                win.setWindowLayoutFullScreen(true)
                win.on(WindowCallbackType.KeyboardHeightChange, KeyboardHeightObserver(win))
                refreshWindowInsets(win)
            } catch (err: Exception) {
                Hilog.warn(1, "ReddyCJ", "窗口避让初始化失败 ${err}")
            }
        case None => ()
    }
}
