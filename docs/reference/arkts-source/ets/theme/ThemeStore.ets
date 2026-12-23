import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import ConfigurationConstant from '@ohos.app.ability.ConfigurationConstant';
import { Logger } from '../common/logger/Logger';
import { normalizeThemeMode, resolveDark, THEME_SYSTEM } from './ThemeMode';

/**
 * 界面偏好的持久化。
 *
 * 单独用一个 preferences 文件（`ui_prefs.v1`）而不是塞进连接配置：主题是
 * 应用级设置，用户删掉所有连接之后它还得在；混在一起会让「清空连接配置」
 * 顺带把主题也删了。
 */
const STORE_NAME: string = 'redis_easy_ui';
const KEY_THEME: string = 'theme.mode';

export class ThemeStore {
  private static async open(context: common.UIAbilityContext): Promise<preferences.Preferences> {
    return await preferences.getPreferences(context, STORE_NAME);
  }

  static async load(context: common.UIAbilityContext): Promise<string> {
    try {
      const pref: preferences.Preferences = await ThemeStore.open(context);
      return normalizeThemeMode(pref.getSync(KEY_THEME, THEME_SYSTEM) as string);
    } catch (err) {
      Logger.warn('主题偏好读取失败：' + (err as Error).message, 'ui');
      return THEME_SYSTEM;
    }
  }

  static async save(context: common.UIAbilityContext, mode: string): Promise<void> {
    try {
      const pref: preferences.Preferences = await ThemeStore.open(context);
      await pref.put(KEY_THEME, normalizeThemeMode(mode));
      await pref.flush();
    } catch (err) {
      Logger.warn('主题偏好写入失败：' + (err as Error).message, 'ui');
    }
  }
}

/**
 * 把主题落到系统外观上。
 *
 * 一律走 `setColorMode`：颜色全部来自语义色资源，系统按 colorMode 选
 * base / dark 两套，界面代码里没有任何 if(isDark)。「跟随系统」等价于
 * `COLOR_MODE_NOT_SET`，所以三档最终都收敛到这一个调用。
 *
 * 同时同步系统栏：状态栏与底部智能触控条不再由系统按自己的主题渲染成
 * 独立的纯白/纯黑，而是开启全屏布局让应用背景铺到它们底下（沉浸式），
 * 系统栏的图标前景色跟随应用深浅主题切换，保证对比度。
 */
export function applyTheme(context: common.UIAbilityContext, mode: string, systemDark: boolean,
  syncBars: boolean = true): boolean {
  let colorMode: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
  if (mode === 'light') {
    colorMode = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
  } else if (mode === 'dark') {
    colorMode = ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
  }
  try {
    context.getApplicationContext().setColorMode(colorMode);
  } catch (err) {
    Logger.warn('应用主题失败：' + (err as Error).message, 'ui');
  }
  const dark: boolean = resolveDark(mode, systemDark);
  // 「跟随系统」档点击时跳过立即同步：此刻 systemDark 是滞后的旧值
  // （config.colorMode 在 NOT_SET 下保留上次显式档位），而同步调用经
  // getLastWindow 的 promise 排队后可能晚于 onConfigurationUpdate 的
  // 正确同步执行，把黑字覆盖回白字（深→浅实测复现）。最终颜色由
  // 广播回调按解析后的真值同步。
  if (syncBars) {
    syncSystemBars(context, dark);
  }
  return dark;
}

/**
 * 沉浸式系统栏：全屏布局 + 背景透明 + 前景色随主题。
 *
 * setWindowLayoutFullScreen(true) 之后窗口铺满整个屏幕（包括状态栏和
 * 智能触控条区域），系统栏背景透出应用自身的背景色；内容区由页面按
 * 避让区高度内缩。图标前景色按应用主题选黑/白，而不是跟随系统主题——
 * 系统主题和应用主题可能不一致（例如应用锁深色、系统浅色）。
 *
 * 导出给 EntryAbility.onConfigurationUpdate 复用：那里只能调本函数，
 * 绝不能再走 applyTheme——它内部的 setColorMode 会再次触发 config
 * 广播，回到本回调形成死循环（实测应用直接卡死在启动页）。
 *
 * 两个实测坑：
 * 1. 系统栏背景必须显式声明透明——部分设备/模拟器在全屏布局下仍会用
 *    系统默认的白/黑垫底，和应用背景形成一条色带；
 * 2. 只传 statusBarContentColor 字符串在模拟器上不生效（文字仍是白色），
 *    必须同时给 isStatusBarLightIcon/isNavigationBarLightIcon 布尔开关。
 */
export function syncSystemBars(context: common.UIAbilityContext, dark: boolean): void {
  try {
    window.getLastWindow(context).then((win: window.Window) => {
      try {
        win.setWindowLayoutFullScreen(true);
        // 前景色带 8 位 alpha：系统栏内容色只认 argb 字符串
        const content: string = dark ? '#FFFFFFFF' : '#E6000000';
        const props: window.SystemBarProperties = {
          statusBarContentColor: content,
          navigationBarContentColor: content,
          // 背景透明：透出应用自身的背景，浅色白/深色黑都不再由系统垫底
          statusBarColor: '#00000000',
          navigationBarColor: '#00000000',
          // 布尔开关是部分系统版本上唯一认的前景色通道：深色主题要白色
          // 图标（light），浅色主题要黑色图标
          isStatusBarLightIcon: dark,
          isNavigationBarLightIcon: dark
        };
        win.setWindowSystemBarProperties(props);
      } catch (err) {
        Logger.warn('系统栏同步失败：' + (err as Error).message, 'ui');
      }
    }).catch((err: Error) => {
      Logger.warn('获取主窗口失败：' + err.message, 'ui');
    });
  } catch (err) {
    Logger.warn('系统栏同步异常：' + (err as Error).message, 'ui');
  }
}
