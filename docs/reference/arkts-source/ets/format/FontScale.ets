/**
 * 全局字号倍率。
 *
 * 设置页的「等宽字号」小/中/大不只是值页正文——它要作用于整个应用的所有
 * 文字。倍率存进 AppStorage，各视图用 @StorageLink 订阅；改一次设置，所有
 * 界面同帧重绘。这里只放纯函数与常量，不碰 UI，便于单测。
 */
export const FONT_SCALE_KEY: string = 'app.fontScale';

/** 三档倍率：中档为 1，不再缩放；小/大档围绕中档等比缩放。 */
export const FONT_SCALE_SMALL: number = 0.86;
export const FONT_SCALE_MEDIUM: number = 1.0;
export const FONT_SCALE_LARGE: number = 1.16;

/** 把设置档位映射成倍率；未知值一律回落中档。 */
export function fontScaleFor(pref: string): number {
  if (pref === 'small') {
    return FONT_SCALE_SMALL;
  }
  if (pref === 'large') {
    return FONT_SCALE_LARGE;
  }
  return FONT_SCALE_MEDIUM;
}

/**
 * 把基准字号按倍率缩放，保留一位小数。
 *
 * 基准值仍是设计稿原始数字（10 / 11.5 / 12…），只是渲染时乘一次倍率，
 * 所以各视图的视觉层级与间距关系完全不变。
 */
export function scaledFont(base: number, scale: number): number {
  if (scale === FONT_SCALE_MEDIUM || base === 0) {
    return base;
  }
  return Math.round(base * scale * 10) / 10;
}
