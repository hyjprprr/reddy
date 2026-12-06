import { hapTasks, OhosHapContext, OhosPluginId } from '@ohos/hvigor-ohos-plugin';
import { getNode } from '@ohos/hvigor';

/**
 * 关于页的构建信息在构建期注入，避免源码里硬编码一个迟早会过期的构建号。
 * 静态默认值写在 build-profile.json5 的 buildProfileFields；这里每次构建
 * 覆盖 BUILD_TIME / BUILD_ID（可由 CI 通过环境变量 BUILD_ID 指定提交号）。
 */
const entryNode = getNode(__filename);
entryNode.afterNodeEvaluate(node => {
  try {
    const ctx = node.getContext(OhosPluginId.OHOS_HAP_PLUGIN) as OhosHapContext;
    const opt = ctx.getBuildProfileOpt();
    const buildOption = opt['buildOption'];
    const arkOptions = buildOption['arkOptions'];
    const fields = arkOptions['buildProfileFields'];
    const now: Date = new Date();
    const pad = (n: number): string => (n < 10 ? '0' : '') + n.toString();
    fields['BUILD_TIME'] = now.getFullYear().toString() + '-' + pad(now.getMonth() + 1) +
      '-' + pad(now.getDate()) + ' ' + pad(now.getHours()) + ':' + pad(now.getMinutes());
    const envId: string | undefined = process.env.BUILD_ID;
    fields['BUILD_ID'] = envId !== undefined && envId.length > 0
      ? envId
      : now.getFullYear().toString() + pad(now.getMonth() + 1) + pad(now.getDate()) +
        pad(now.getHours()) + pad(now.getMinutes());
    ctx.setBuildProfileOpt(opt);
  } catch (err) {
    // hook 失败不应阻断构建：关于页会显示配置中的默认占位符
  }
});

export default {
  system: hapTasks, /* Built-in plugin of Hap. It cannot be modified. */
  plugins: []       /* Custom plugin to extend the functionality of Hap. */
}
