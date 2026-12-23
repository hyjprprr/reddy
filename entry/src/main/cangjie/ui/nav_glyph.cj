package ohos_app_cangjie_entry.ui

import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

/**
 * 主导航字形：用 Canvas 画出与 ArkTS 参考版一致的「订阅」广播波纹与「设置」线性齿轮。
 * 颜色随选中态/主题变化：以 color 作为 ForEach key，颜色变化时重建 Canvas 并重绘。
 */
@Component
public class NavGlyph {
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
        this.ctx.lineWidth = 2.0
        this.ctx.lineCap = "round"
        this.ctx.strokeStyle = this.color
        this.ctx.fillStyle = this.color
        if (this.kind == "pubsub") {
            this.drawBroadcast(c)
        } else {
            this.drawGear(s, c)
        }
    }

    /** 中心圆点 + 左右各三层同心弧，等价 ArkTS BroadcastIcon 的广播波纹。 */
    private func drawBroadcast(c: Float64): Unit {
        this.ctx.beginPath()
        this.ctx.arc(c, c, 1.4, 0.0, 6.283185307179586, counterclockwise: false)
        this.ctx.fill()
        var i: Int64 = 0
        while (i < 3) {
            let radius = c - 2.1 - Float64(i) * 2.6
            if (radius > 1.8) {
                this.ctx.beginPath()
                this.ctx.arc(c, c, radius, -0.9, 0.9, counterclockwise: false)
                this.ctx.stroke()
                this.ctx.beginPath()
                this.ctx.arc(c, c, radius, 2.241592653589793, 4.041592653589793, counterclockwise: false)
                this.ctx.stroke()
            }
            i += 1
        }
    }

    /** 外环 + 中心孔 + 八根短齿，近似 ArkTS 的单线齿轮。 */
    private func drawGear(s: Float64, c: Float64): Unit {
        let ring = s * 0.30
        this.ctx.beginPath()
        this.ctx.arc(c, c, ring, 0.0, 6.283185307179586, counterclockwise: false)
        this.ctx.stroke()
        this.ctx.beginPath()
        this.ctx.arc(c, c, s * 0.12, 0.0, 6.283185307179586, counterclockwise: false)
        this.ctx.stroke()

        let inner = ring + 0.2
        let outer = s * 0.41
        let diagonal = 0.7071067811865476
        this.drawTooth(c, inner, outer, 0.0, 1.0)
        this.drawTooth(c, inner, outer, 0.0, -1.0)
        this.drawTooth(c, inner, outer, 1.0, 0.0)
        this.drawTooth(c, inner, outer, -1.0, 0.0)
        this.drawTooth(c, inner, outer, diagonal, diagonal)
        this.drawTooth(c, inner, outer, -diagonal, diagonal)
        this.drawTooth(c, inner, outer, diagonal, -diagonal)
        this.drawTooth(c, inner, outer, -diagonal, -diagonal)
    }

    private func drawTooth(c: Float64, inner: Float64, outer: Float64, dx: Float64, dy: Float64): Unit {
        this.ctx.beginPath()
        this.ctx.moveTo(c + dx * inner, c + dy * inner)
        this.ctx.lineTo(c + dx * outer, c + dy * outer)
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
            keyGenerator: { color: Int64, index: Int64 => "glyph-${this.kind}-${this.size}-${color}" })
    }
}
