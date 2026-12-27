import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';

function prependPath(dir: string): void {
  if (!fs.existsSync(dir)) {
    return;
  }
  const current: string = process.env.PATH !== undefined ? process.env.PATH : '';
  const parts: string[] = current.split(path.delimiter);
  if (parts.indexOf(dir) >= 0) {
    return;
  }
  process.env.PATH = dir + path.delimiter + current;
}

function initCangjieEnv(): void {
  const root: string = path.join(os.homedir(), '.cangjie-sdk', '26.0', 'cangjie');
  if (!fs.existsSync(root)) {
    return;
  }
  if (process.env.DEVECO_CANGJIE_PATH === undefined) {
    process.env.DEVECO_CANGJIE_PATH = root;
  }
  if (process.env.DEVECO_CANGJIE_PLUGIN_ENABLED === undefined) {
    process.env.DEVECO_CANGJIE_PLUGIN_ENABLED = 'true';
  }
  if (process.env.CANGJIE_HOME === undefined) {
    process.env.CANGJIE_HOME = path.join(root, 'build-tools');
  }
  prependPath(path.join(root, 'build-tools', 'tools', 'bin'));
  prependPath(path.join(root, 'build-tools', 'bin'));
  prependPath(path.join(root, 'build-tools', 'runtime', 'lib', 'windows_x86_64_cjnative'));
}

initCangjieEnv();
