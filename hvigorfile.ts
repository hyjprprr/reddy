import './cj-env-init';
import { appTasks, OhosAppContext, OhosPluginId } from '@ohos/hvigor-ohos-plugin';
import { getNode } from '@ohos/hvigor';
import * as fs from 'fs';
import * as path from 'path';

/**
 * 签名材料只放本机 local.properties（已在 .gitignore），不写进 build-profile.json5。
 * build-profile.json5 的 signingConfigs 保持为空，构建求值时再注入，
 * 避免明文密码与本机绝对路径进版本库。
 */
const SIGNING_KEYS: string[] = [
  'certpath', 'keyAlias', 'keyPassword', 'profile', 'signAlg', 'storeFile', 'storePassword'
];

function readLocalProperties(file: string): Map<string, string> {
  const result: Map<string, string> = new Map<string, string>();
  if (!fs.existsSync(file)) {
    return result;
  }
  const lines: string[] = fs.readFileSync(file, 'utf8').split(/\r?\n/);
  for (const raw of lines) {
    const line: string = raw.trim();
    if (line.length === 0 || line.startsWith('#') || line.startsWith('!')) {
      continue;
    }
    const eq: number = line.indexOf('=');
    if (eq <= 0) {
      continue;
    }
    result.set(line.substring(0, eq).trim(), line.substring(eq + 1).trim());
  }
  return result;
}

function signingFromLocal(): Record<string, string> | undefined {
  const props: Map<string, string> = readLocalProperties(path.join(__dirname, 'local.properties'));
  const material: Record<string, string> = {};
  for (const key of SIGNING_KEYS) {
    const value: string | undefined = props.get('signing.' + key);
    if (value === undefined || value.length === 0) {
      return undefined; // 缺任一项就保持空签名，交给 IDE/用户处理，不硬塞半成品
    }
    material[key] = value;
  }
  return material;
}

const rootNode = getNode(__filename);
rootNode.afterNodeEvaluate(node => {
  const material: Record<string, string> | undefined = signingFromLocal();
  if (material === undefined) {
    return;
  }
  const appContext = node.getContext(OhosPluginId.OHOS_APP_PLUGIN) as OhosAppContext;
  const buildProfileOpt = appContext.getBuildProfileOpt();
  buildProfileOpt['app']['signingConfigs'] = [
    {
      name: 'default',
      type: 'HarmonyOS',
      material: material
    }
  ];
  appContext.setBuildProfileOpt(buildProfileOpt);
});

export default {
  system: appTasks, /* Built-in plugin of Hvigor. It cannot be modified. */
  plugins: []       /* Custom plugin to extend the functionality of Hvigor. */
}
