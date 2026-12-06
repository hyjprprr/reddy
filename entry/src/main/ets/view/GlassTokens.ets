import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
/**
 * 液态玻璃视觉 token。
 *
 * dock 胶囊、连接列表文件夹头、键树目录节点共用这一组语义 token：
 * 底色、描边、圆角与激活色都从这里取，主题与视觉调整只改一处，避免多个
 * 消费点各写一套色值后逐渐漂移成两种风格。文件夹图标已扁平化，不再取辉光。
 *
 * 取值用静态方法而非 static readonly 字段：$r() 在字段初始化阶段求值在部分
 * SDK 上拿不到资源上下文，方法在 build 时调用最稳（LogView.levelColor 同款）。
 *
 * 注意：颜色值本身仍定义在 base/dark 的 color.json，本文件只做语义归组，
 * 不复制十六进制字面量——双主题切换因此天然生效。
 */
export class GlassTokens {
  /** 玻璃透镜底色：顶部亮面。 */
  static lume(): Resource {
    return $r('app.color.glass_lume');
  }

  /** 玻璃透镜主体：中间半透层。 */
  static body(): Resource {
    return $r('app.color.glass_bg');
  }

  /** 玻璃透镜底色：底部暗面。 */
  static shade(): Resource {
    return $r('app.color.glass_shade');
  }

  /** 玻璃细亮描边（安静态）。 */
  static rim(): Resource {
    return $r('app.color.glass_border');
  }

  /** 玻璃投影。 */
  static shadow(): Resource {
    return $r('app.color.glass_shadow');
  }

  /** 主题色点缀：展开态极淡底、细描边。 */
  static wash(): Resource {
    return $r('app.color.accent_wash');
  }

  static washSoft(): Resource {
    return $r('app.color.accent_soft');
  }

  static washRim(): Resource {
    return $r('app.color.accent_border');
  }

  static accent(): Resource {
    return $r('app.color.accent');
  }

  /** 字形本体的激活辉光（沿 Text/SymbolGlyph 轮廓，不糊在容器边框上）。 */
  static glow(): Resource {
    return $r('app.color.glass_glow');
  }

  /** 文件夹图标自身的结构色（造型归这一组，跟玻璃底分开管理）。 */
  static iconBody(): Resource {
    return $r('app.color.folder_body');
  }

  static iconDeep(): Resource {
    return $r('app.color.folder_deep');
  }

  /** 低对比非激活文字：图标/折线的安静态。 */
  static inert(): Resource {
    return $r('app.color.text_tertiary');
  }

  /** dock 胶囊圆角（60vp 高的半圆）。 */
  static radiusPill(): number {
    return 30;
  }

  /** 文件夹头与键树目录卡的统一圆角。 */
  static radiusCard(): number {
    return 11;
  }

  /** 统一描边宽度。 */
  static stroke(): number {
    return 1;
  }
}
