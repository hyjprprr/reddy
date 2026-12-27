/**
 * dock 滑动光效：ArkUI 官方 Particle 组件的沉浸光感层。
 *
 * 为什么不用手写 Canvas：
 * - 手绘白色圆点 + 描边只是「看得见的点」，没有体积感；官方 Particle
 *   的高斯色场、透明度曲线、缩放曲线和速度场，粒子会像光尘一样先亮起、
 *   再扩散消散，叠出柔和的光晕——这才是沉浸光感。
 * - 粒子由系统合成层渲染，滑动时比 16ms setInterval 逐帧重绘更省 CPU。
 *
 * 双层结构（对应 particles 数组的两项，emitter index 0/1）：
 * - index 0 柔光晕：半径大、色场在 accent 蓝与冰白之间高斯分布，透明度低、
 *   随时间放大淡出，铺出一片朦胧光云。
 * - index 1 亮核：半径小、接近纯白，透明度高、随时间收缩淡出，勾出光尘颗粒。
 *
 * 坐标：emitter 的 position 相对 Particle 组件左上角、单位 vp；宿主传入的
 * emitX/emitY 就是 dock 内局部 vp，无需换算。
 *
 * 空闲：松手（emitting=false）把 emitRate 归零，已发出的粒子走完 lifetime
 * 自然消散，不常驻发射——空闲期零粒子、零合成开销。
 */
import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import { batteryInfo } from '@kit.BasicServicesKit';

@Component
export struct DockParticles {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  /** Canvas 尺寸（vp），由宿主按 dock 实测宽高传入。 */
  @Prop canvasWidth: number = 300;
  @Prop canvasHeight: number = 60;
  /** 宿主是否在滑动中：仅滑动期间发射，松手后已发出的粒子自然消散。 */
  @Prop emitting: boolean = false;
  /** 焦点条目的中心 x/y（vp，dock 内局部坐标）。 */
  @Prop focusX: number = 0;
  @Prop focusY: number = 30;
  /** emit 坐标（vp，dock 内局部），通常等于焦点中心。 */
  @Prop emitX: number = 0;
  @Prop emitY: number = 0;
  /** 宿主方向向量，仅用于 limited 日志与未来方向场扩展。 */
  @Prop emitDx: number = 0;
  @Prop emitDy: number = 0;

  /** emitSeq 递增触发 emitter 位置同步（沿用宿主的 @Watch 驱动模式）。 */
  @Prop @Watch('syncEmitter') emitSeq: number = 0;
  /** emitting 变化时开/关发射器。 */
  @Prop @Watch('syncEmitter') emitActive: boolean = false;
  /** burst 保留接口：焦点切换时把发射器瞬移到新焦点，避免拖尾跳变。 */
  @Prop @Watch('syncEmitter') burstSeq: number = 0;
  @Prop burstToX: number = 0;
  @Prop burstToY: number = 0;

  /**
   * 动态发射器：官方 Particle 通过 .emitter() 更新位置/速率，index 对应
   * particles 数组下标（0 柔光晕、1 亮核）。位置给 negative 值让空闲期
   * 即使误发也落在画布外。
   */
  @State private emitters: Array<EmitterProperty> = [
    { index: 0, emitRate: 0, position: { x: -100, y: -100 }, size: { width: 20, height: 26 } },
    { index: 1, emitRate: 0, position: { x: -100, y: -100 }, size: { width: 13, height: 15 } }
  ];

  /** 低电量/低帧率降级：发射速率减半。 */
  private reduced: boolean = false;

  aboutToAppear(): void {
    this.reduced = this.isLowPower();
  }

  private isLowPower(): boolean {
    try {
      return batteryInfo.batterySOC < 20 &&
        batteryInfo.chargingStatus !== batteryInfo.BatteryChargeState.ENABLE;
    } catch (err) {
      return false;
    }
  }

  /** 同步发射器位置与速率：滑动中开、松手关；位置每帧跟当前触点。 */
  private syncEmitter(): void {
    // 必须始终用 emitX/emitY（showGlow 每个 Move 帧更新的实时触点）。
    // 早期版本用 burstSeq>0 ? burstToX : emitX，然而 burstSeq 是焦点切换的
    // 累计序号——一旦跨过一次 tab 就永久 >0，发射器被钉死在目标 tab 中心，
    // 之后在同一 tab 内拖动光晕不再跟随手指。burst 只保留给未来的瞬移接口，
    // 不参与位置决策。
    const x: number = this.emitX;
    const y: number = this.emitY;
    const hazeRate: number = this.emitActive && this.emitting ? (this.reduced ? 24 : 48) : 0;
    const coreRate: number = this.emitActive && this.emitting ? (this.reduced ? 36 : 72) : 0;
    const pos: PositionT<number> = { x: x, y: y };
    this.emitters = [
      { index: 0, emitRate: hazeRate, position: pos, size: { width: 20, height: 26 } },
      { index: 1, emitRate: coreRate, position: pos, size: { width: 13, height: 15 } }
    ];
  }

  build() {
    Particle({
      particles: [
        // 层 1：柔光晕——大半径、低透明度、冰蓝到白的高斯色场，往外扩散淡出
        {
          emitter: {
            particle: {
              type: ParticleType.POINT,
              config: { radius: 9 },
              count: -1,
              lifetime: 880,
              lifetimeRange: 200
            },
            emitRate: 0,
            shape: ParticleEmitterShape.ELLIPSE,
            position: [-100, -100],
            size: [20, 26]
          },
          color: {
            range: ['#FFFFFF', '#7DA6FF'],
            distributionType: DistributionType.GAUSSIAN
          },
          opacity: {
            range: [0.16, 0.32],
            updater: {
              type: ParticleUpdater.CURVE,
              config: [
                { from: 0.05, to: 0.32, startMillis: 0, endMillis: 90, curve: Curve.EaseOut },
                { from: 0.32, to: 0, startMillis: 90, endMillis: 880, curve: Curve.EaseIn }
              ]
            }
          },
          scale: {
            range: [0.7, 1.1],
            updater: {
              type: ParticleUpdater.CURVE,
              config: [{ from: 0.6, to: 2.8, startMillis: 0, endMillis: 880, curve: Curve.EaseOut }]
            }
          },
          velocity: { speed: [4, 15], angle: [200, 340] },
          acceleration: { speed: { range: [0, 0] }, angle: { range: [0, 0] } }
        },
        // 层 2：亮核——小半径、高透明度、纯白，快速收缩消散
        {
          emitter: {
            particle: {
              type: ParticleType.POINT,
              config: { radius: 3 },
              count: -1,
              lifetime: 600,
              lifetimeRange: 150
            },
            emitRate: 0,
            shape: ParticleEmitterShape.ELLIPSE,
            position: [-100, -100],
            size: [13, 15]
          },
          color: {
            range: ['#FFFFFF', '#D8E6FF'],
            distributionType: DistributionType.GAUSSIAN
          },
          opacity: {
            range: [0.7, 1.0],
            updater: {
              type: ParticleUpdater.CURVE,
              config: [
                { from: 0.1, to: 1.0, startMillis: 0, endMillis: 60, curve: Curve.EaseOut },
                { from: 1.0, to: 0, startMillis: 60, endMillis: 600, curve: Curve.EaseIn }
              ]
            }
          },
          scale: {
            range: [0.8, 1.2],
            updater: {
              type: ParticleUpdater.CURVE,
              config: [{ from: 1.2, to: 0.2, startMillis: 0, endMillis: 600, curve: Curve.EaseIn }]
            }
          },
          velocity: { speed: [13, 40], angle: [200, 340] },
          acceleration: { speed: { range: [0, 0] }, angle: { range: [0, 0] } }
        }
      ]
    })
      .width(this.canvasWidth)
      .height(this.canvasHeight)
      .emitter(this.emitters)
      // 命中穿透：所有触摸/鼠标手势仍落在 glassDock 上，不干扰 tab 选择
      .hitTestBehavior(HitTestMode.None)
  }
}
