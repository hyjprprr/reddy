import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { LogCenter } from '../common/logger/LogCenter';
import { syncSystemBars } from '../theme/ThemeStore';
import { SettingsStore } from '../service/settings/SettingsStore';
import { KEY_THEME } from '../service/settings/SettingsModel';
import { isIntegrationRequest, runIntegrationProbe } from '../cj/CangjieIntegration';
import { cjHostInitValue, cjHostProbeValue, cjHostAdapterProbeValue } from '../cj/CangjieBridge';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
    // 应用日志中心：越早初始化越好，后面的启动日志才能进缓冲与文件
    LogCenter.init(this.context);
    try {
      hilog.info(DOMAIN, 'cjHost', 'W0 host init: %{public}s', cjHostInitValue(this.context));
    } catch (err) {
      hilog.error(DOMAIN, 'cjHost', 'W0 host init failed: %{public}s', (err as Error).message);
    }
    // 设置中心：首帧前同步读取外观偏好（唯一允许阻塞启动的读取），
    // 写入 AppStorage 后 Index 首帧即按最终外观渲染，避免深色冷启动闪白。
    SettingsStore.init(this.context);
    const theme: string = SettingsStore.resolve(KEY_THEME);
    AppStorage.setOrCreate('appThemeMode', theme);
    let mode: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    if (theme === 'dark') {
      mode = ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    } else if (theme === 'light') {
      mode = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
    }
    try {
      this.context.getApplicationContext().setColorMode(mode);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to apply startup theme. Cause: %{public}s', JSON.stringify(err));
    }
    // 集成测试入口：带参数拉起时先跑引擎自检，结果落盘供 hdc 取回。
    if (isIntegrationRequest(want)) {
      // 等主事件循环起来再跑：订阅回调依赖主线程投递，在 onCreate 同步阶段发起的
      // 探针容易错过回调窗口。
      setTimeout(() => {
        runIntegrationProbe(this.context, want).catch((err: Error): void => {
          hilog.error(DOMAIN, 'cjProbe', 'integration probe failed: %{public}s', err.message);
        });
      }, 800);
    }
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
      try {
        hilog.info(DOMAIN, 'cjHost', 'W0 host probe: %{public}s', cjHostProbeValue());
        hilog.info(DOMAIN, 'cjAdapter', 'W1 adapter probe: %{public}s', cjHostAdapterProbeValue());
      } catch (err) {
        hilog.error(DOMAIN, 'cjHost', 'W0 host probe failed: %{public}s', (err as Error).message);
      }
      // 沉浸式系统栏：越早开启越好，避免首帧出现系统默认的白/黑状态栏闪一下。
      // 前景色随应用主题的切换由 applyTheme -> syncSystemBars 负责；这里先把
      // 系统栏背景声明成透明并按浅色给黑字，读偏好前的首帧不会垫系统底色
      // （主题为深色时 applyTheme 会在页面初始化时立刻覆盖为白字）。
      try {
        const win: window.Window = windowStage.getMainWindowSync();
        win.setWindowLayoutFullScreen(true);
        win.setWindowSystemBarProperties({
          statusBarContentColor: '#E6000000',
          navigationBarContentColor: '#E6000000',
          statusBarColor: '#00000000',
          navigationBarColor: '#00000000',
          isStatusBarLightIcon: false,
          isNavigationBarLightIcon: false
        });
      } catch (err2) {
        hilog.error(DOMAIN, 'testTag', 'Failed to set immersive system bars. Cause: %{public}s',
          (err2 as Error).message);
      }
    });

  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }

  /**
   * 系统深浅模式落地后的兜底同步。
   *
   * 「跟随系统」档不能靠切换瞬间读 `context.config.colorMode`——应用
   * setColorMode(NOT_SET) 是异步广播，此刻 config 还报着旧值，会把
   * 深色误判成仍在深色（状态栏白字压在浅色背景上不可见）。等系统把
   * 新配置真正推过来（本回调）再同步一次系统栏前景色。只能调
   * syncSystemBars：applyTheme 里的 setColorMode 会再次触发 config
   * 广播回到本回调，形成死循环（实测应用卡死在启动页）。
   */
  onConfigurationUpdate(newConfig: Configuration): void {
    const dark: boolean = newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    // 缓存广播真值：UIAbility config.colorMode 在 NOT_SET（跟随系统）下
    // 保留上一次显式档位，页面 systemDark() 必须以这里的值为准
    AppStorage.setOrCreate<boolean>('systemColorDark', dark);
    syncSystemBars(this.context, dark);
  }
}