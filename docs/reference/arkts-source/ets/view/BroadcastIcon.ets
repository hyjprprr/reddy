/**
 * 订阅入口图标：对称广播信号——中心圆点 + 左右各两层对称波纹。
 *
 * 改用系统 SymbolGlyph，与 dock 的齿轮图标同款渲染：
 * - 自绘 Shape/Path 曾在 17vp 画布里画「空心圆环 + 双侧双层弧线」，
 *   圆环直径仅 4vp、描边 1.2vp 几乎填成实心点，内弧又与圆环描边重叠，
 *   真机上糊成「一个小点 + 一条弧」，反复调坐标/描边都无法可辨。
 * - 系统矢量符号逻辑分辨率渲染，任意尺寸清晰，颜色随激活态自动着色，
 *   视觉重量与相邻齿轮一致，不必再手工维护 Path 坐标。
 *
 * 造型语义沿用设计定稿：中心圆点 + 左右对称波纹 = 广播/发布订阅。
 * 尺寸随全局字号倍率微调，保持与其他视图同一套字号约定。
 */
import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';

@Component
export struct BroadcastIcon {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop iconSize: number = 17;
  @Prop active: boolean = false;

  private fontColor(): Resource {
    return this.active ? $r('app.color.accent') : $r('app.color.text_secondary');
  }

  build() {
    SymbolGlyph($r('sys.symbol.dot_radiowaves_left_and_right'))
      .fontSize(scaledFont(this.iconSize + 2, this.fontScale))
      .fontColor([this.fontColor()])
      .height(scaledFont(this.iconSize + 4, this.fontScale))
  }
}
