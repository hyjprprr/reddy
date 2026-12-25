package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 值页动作字形：ArkTS 参考版用 sys.symbol（eye / pencil_line / trash / plus / xmark），
 * 但仓颉 ArkUI 绑定没有 SymbolGlyph 组件，这里用 Canvas 按同样的线性造型自绘。
 * 线条收细到 1.4，形状按常见图标比例（杏仁形眼睛 + 实心瞳孔、铅笔 + 底部纸张横线、规范垃圾桶）。
 */
@Component
public class ActionGlyph {
    @Prop
    var kind: String
    @Prop
    var size: Int64
    @Prop
    var color: Int64

    private let ctx: CanvasRenderingContext2D = CanvasRenderingContext2D(RenderingContextSettings(antialias: true))

    private func draw(): Unit {
        let s = Float64(this.size)
        let c = s / 2.0
        this.ctx.clearRect(0.0, 0.0, s, s)
        this.ctx.lineWidth = 1.4
        this.ctx.lineCap = "round"
        this.ctx.strokeStyle = this.color
        this.ctx.fillStyle = this.color
        if (this.kind == "plus") {
            this.drawPlus(s, c)
        } else if (this.kind == "xmark") {
            this.drawXmark(s)
        } else if (this.kind == "pencil") {
            this.drawPencil(s, c)
        } else if (this.kind == "trash") {
            this.drawTrash(s)
        } else if (this.kind == "chevronDown") {
            this.drawChevronDown(s)
        } else {
            this.drawEye(s, c)
        }
    }

    /** 加号：横竖两条等长线。 */
    private func drawPlus(s: Float64, c: Float64): Unit {
        this.ctx.lineWidth = 1.7
        this.ctx.beginPath()
        this.ctx.moveTo(s * 0.22, c)
        this.ctx.lineTo(s * 0.78, c)
        this.ctx.stroke()
        this.ctx.beginPath()
        this.ctx.moveTo(c, s * 0.22)
        this.ctx.lineTo(c, s * 0.78)
        this.ctx.stroke()
    }

    /** 关闭叉：两条对角线。 */
    private func drawXmark(s: Float64): Unit {
        this.ctx.lineWidth = 1.5
        this.ctx.beginPath()
        this.ctx.moveTo(s * 0.27, s * 0.27)
        this.ctx.lineTo(s * 0.73, s * 0.73)
        this.ctx.stroke()
        this.ctx.beginPath()
        this.ctx.moveTo(s * 0.73, s * 0.27)
        this.ctx.lineTo(s * 0.27, s * 0.73)
        this.ctx.stroke()
    }

    /** 眼睛：上下两段弧拼成杏仁形外框 + 实心瞳孔。 */
    private func drawEye(s: Float64, c: Float64): Unit {
        let a = s * 0.44
        let h = s * 0.25
        let steps: Int64 = 18
        this.ctx.lineWidth = 1.35
        this.ctx.beginPath()
        var i: Int64 = 0
        while (i <= steps) {
            let u = -1.0 + 2.0 * Float64(i) / Float64(steps)
            let x = c + u * a
            let y = c - h * (1.0 - u * u)
            if (i == 0) {
                this.ctx.moveTo(x, y)
            } else {
                this.ctx.lineTo(x, y)
            }
            i += 1
        }
        i = steps - 1
        while (i >= 0) {
            let u = -1.0 + 2.0 * Float64(i) / Float64(steps)
            let x = c + u * a
            let y = c + h * (1.0 - u * u)
            this.ctx.lineTo(x, y)
            i -= 1
        }
        this.ctx.stroke()
        // 瞳孔：实心小圆，比空心环在小尺寸下更清楚。
        this.ctx.beginPath()
        this.ctx.arc(c, c, s * 0.11, 0.0, 6.283185307179586, counterclockwise: false)
        this.ctx.fill()
    }

    /** 铅笔：斜向笔杆 + 笔尖 + 底部一条纸张横线。 */
    private func drawPencil(s: Float64, c: Float64): Unit {
        let sx = s * 0.34
        let sy = s * 0.62
        let ex = s * 0.66
        let ey = s * 0.30
        // 方向单位向量与法向量（沿 45° 斜线）。
        let dx = 0.7071067811865476
        let dy = -0.7071067811865476
        let nx = 0.7071067811865476
        let ny = 0.7071067811865476
        let half = s * 0.07
        // 笔杆（粗线近似实心杆）。
        this.ctx.lineWidth = half * 2.0
        this.ctx.beginPath()
        this.ctx.moveTo(sx, sy)
        this.ctx.lineTo(ex, ey)
        this.ctx.stroke()
        // 笔尖三角。
        let apexX = ex + dx * s * 0.16
        let apexY = ey + dy * s * 0.16
        this.ctx.beginPath()
        this.ctx.moveTo(apexX, apexY)
        this.ctx.lineTo(ex + nx * half, ey + ny * half)
        this.ctx.lineTo(ex - nx * half, ey - ny * half)
        this.ctx.closePath()
        this.ctx.fill()
        // 尾部笔帽（短横线）。
        this.ctx.lineWidth = 1.4
        this.ctx.beginPath()
        this.ctx.moveTo(sx - nx * half, sy - ny * half)
        this.ctx.lineTo(sx + nx * half, sy + ny * half)
        this.ctx.stroke()
        // 纸张横线：让铅笔像是摆在纸面上。
        this.ctx.beginPath()
        this.ctx.moveTo(s * 0.24, s * 0.82)
        this.ctx.lineTo(s * 0.80, s * 0.82)
        this.ctx.stroke()
    }

    /** 下拉箭头：两段等长斜线拼成 V，线宽与其它图标一致。 */
    private func drawChevronDown(s: Float64): Unit {
        this.ctx.lineWidth = 1.6
        this.ctx.beginPath()
        this.ctx.moveTo(s * 0.25, s * 0.38)
        this.ctx.lineTo(s * 0.5, s * 0.66)
        this.ctx.lineTo(s * 0.75, s * 0.38)
        this.ctx.stroke()
    }

    /** 垃圾桶：盖沿 + 提手 + 桶身 + 两道竖纹。 */
    private func drawTrash(s: Float64): Unit {
        this.ctx.lineWidth = 1.35
        // 盖沿
        this.ctx.beginPath()
        this.ctx.moveTo(s * 0.22, s * 0.30)
        this.ctx.lineTo(s * 0.78, s * 0.30)
        this.ctx.stroke()
        // 提手
        this.ctx.beginPath()
        this.ctx.moveTo(s * 0.40, s * 0.30)
        this.ctx.lineTo(s * 0.42, s * 0.19)
        this.ctx.lineTo(s * 0.58, s * 0.19)
        this.ctx.lineTo(s * 0.60, s * 0.30)
        this.ctx.stroke()
        // 桶身（略收口）
        this.ctx.beginPath()
        this.ctx.moveTo(s * 0.31, s * 0.31)
        this.ctx.lineTo(s * 0.34, s * 0.81)
        this.ctx.lineTo(s * 0.66, s * 0.81)
        this.ctx.lineTo(s * 0.69, s * 0.31)
        this.ctx.stroke()
        // 竖纹
        this.ctx.lineWidth = 1.15
        this.ctx.beginPath()
        this.ctx.moveTo(s * 0.44, s * 0.40)
        this.ctx.lineTo(s * 0.45, s * 0.72)
        this.ctx.stroke()
        this.ctx.beginPath()
        this.ctx.moveTo(s * 0.56, s * 0.40)
        this.ctx.lineTo(s * 0.55, s * 0.72)
        this.ctx.stroke()
    }

    func build() {
        ForEach([this.color],
            itemGenerator: { color: Int64, index: Int64 =>
                Canvas(this.ctx)
                    .width(this.size)
                    .height(this.size)
                    .onReady({ => this.draw() })
            },
            keyGenerator: { color: Int64, index: Int64 => "action-${this.kind}-${this.size}-${color}" })
    }
}
