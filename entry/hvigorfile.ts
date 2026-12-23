import { hapTasks } from '@ohos/hvigor-ohos-plugin';
import { getNode } from '@ohos/hvigor';
import { mkdirSync, readFileSync, writeFileSync } from 'fs';
import { resolve } from 'path';

/**
 * 关于页的构建信息在构建期注入到 rawfile/build_info.json，避免源码里硬编码
 * 一个迟早会过期的构建号。每次构建覆盖 BUILD_TIME / BUILD_ID，BUILD_ID 可由 CI
 * 通过环境变量 BUILD_ID 指定提交号。写入失败不阻断构建，关于页显示「未注入」。
 */
const entryNode = getNode(__filename);
const entryRoot = __dirname;
const buildInfoDir = resolve(entryRoot, 'src/main/resources/rawfile');
const buildInfoPath = resolve(buildInfoDir, 'build_info.json');

function readAppVersion(): string {
  try {
    const app = readFileSync(resolve(entryRoot, '../AppScope/app.json5'), 'utf-8');
    const matched = /"versionName"\s*:\s*"([^"]+)"/.exec(app);
    if (matched !== null && matched[1].length > 0) {
      return matched[1];
    }
  } catch (err) {
    // 回落到未注入
  }
  return '未注入';
}

function readTargetApi(): string {
  try {
    const profile = readFileSync(resolve(entryRoot, '../build-profile.json5'), 'utf-8');
    const matched = /"targetSdkVersion"\s*:\s*"(\d+)/.exec(profile);
    if (matched !== null && matched[1].length > 0) {
      return matched[1];
    }
  } catch (err) {
    // 回落到未注入
  }
  return '未注入';
}

function pad(value: number): string {
  return value < 10 ? '0' + value.toString() : value.toString();
}

function writeBuildInfo(): void {
  const now = new Date();
  const buildTime = now.getFullYear().toString() + '-' + pad(now.getMonth() + 1) + '-' +
    pad(now.getDate()) + ' ' + pad(now.getHours()) + ':' + pad(now.getMinutes());
  const envId = process.env.BUILD_ID;
  const buildId = envId !== undefined && envId.length > 0
    ? envId
    : now.getFullYear().toString() + pad(now.getMonth() + 1) + pad(now.getDate()) +
      pad(now.getHours()) + pad(now.getMinutes());
  const payload = {
    APP_VERSION: readAppVersion(),
    BUILD_TIME: buildTime,
    BUILD_ID: buildId,
    TARGET_API: readTargetApi()
  };
  mkdirSync(buildInfoDir, { recursive: true });
  writeFileSync(buildInfoPath, JSON.stringify(payload, null, 2) + '\n', 'utf-8');
}

entryNode.afterNodeEvaluate(() => {
  try {
    writeBuildInfo();
  } catch (err) {
    // hook 失败不应阻断构建：关于页会显示「未注入」
  }
});

export default {
  system: hapTasks, /* Built-in plugin of Hap. It cannot be modified. */
  plugins: []       /* Custom plugin to extend the functionality of Hap. */
}
