/**
 * 服务概览的异步出口。
 *
 * INFO / DBSIZE / CLUSTER NODES 的执行与解析都在仓颉引擎内完成；这里只把
 * 返回 JSON 还原成概览页使用的 ServerSnapshot / ClusterNodeView，页面不再发命令。
 */

import { ClusterNodeView, DbDistribution, InfoField, InfoGroup, KeyspaceStat, ServerSnapshot } from './ServerInfo';
import { engineAsync } from '../format/FormatEngine';
import { cjServerProbeValue } from '../cj/CangjieBridge';

interface RawField {
  key: string;
  value: string;
}

interface RawGroup {
  name: string;
  fields: RawField[];
}

interface RawKeyspace {
  db: string;
  keys: number;
  expires: number;
  avgTtl: number;
}

interface RawGroupEntry {
  name: string;
  value: string;
}

interface RawDistribution {
  db: string;
  groups: RawGroupEntry[];
}

interface RawSnapshot {
  version: string;
  mode: string;
  role: string;
  port: string;
  os: string;
  uptimeSeconds: number;
  usedMemory: number;
  maxMemory: number;
  memFragmentation: number;
  hits: number;
  misses: number;
  hitRate: number;
  connectedClients: number;
  replicas: number;
  rdbLastSave: number;
  rdbChanges: number;
  aofEnabled: boolean;
  groups: RawGroup[];
  keyspaces: RawKeyspace[];
  distributions: RawDistribution[];
}

interface RawNode {
  id: string;
  address: string;
  role: string;
  slots: string;
  master: string;
}

interface RawServerReply {
  ok: boolean;
  snapshot?: RawSnapshot;
  nodes?: RawNode[];
  dbSize?: number;
  dbTotal?: number;
  errorCode?: string;
  errorMessage?: string;
}

export class ServerProbeResult {
  ok: boolean = false;
  snapshot: ServerSnapshot = new ServerSnapshot();
  nodes: ClusterNodeView[] = [];
  dbSize: number = -1;
  dbTotal: number = -1;
  errorCode: string = '';
  errorMessage: string = '';
}

export class ServerEngine {
  private static seq: number = 0;

  private static nextId(): string {
    ServerEngine.seq = ServerEngine.seq + 1;
    return 'srv-' + Date.now().toString() + '-' + ServerEngine.seq.toString();
  }

  static async probe(sessionId: string, cluster: boolean): Promise<ServerProbeResult> {
    const result: ServerProbeResult = new ServerProbeResult();
    const requestId: string = ServerEngine.nextId();
    const text: string = await engineAsync(requestId,
      (): string => cjServerProbeValue(requestId, sessionId, cluster), 15000);
    if (text.length === 0) {
      result.errorCode = 'timeout';
      result.errorMessage = '服务概览请求超时';
      return result;
    }
    const raw: RawServerReply = JSON.parse(text) as RawServerReply;
    result.ok = raw.ok === true;
    result.errorCode = raw.errorCode === undefined ? '' : raw.errorCode;
    result.errorMessage = raw.errorMessage === undefined ? '' : raw.errorMessage;
    result.dbSize = raw.dbSize === undefined ? -1 : raw.dbSize;
    result.dbTotal = raw.dbTotal === undefined ? -1 : raw.dbTotal;
    if (raw.snapshot !== undefined) {
      result.snapshot = fillSnapshot(raw.snapshot);
    }
    if (raw.nodes !== undefined) {
      const nodes: ClusterNodeView[] = [];
      for (let i: number = 0; i < raw.nodes.length; i++) {
        const item: RawNode = raw.nodes[i];
        const node: ClusterNodeView = new ClusterNodeView(item.id);
        node.address = item.address;
        node.role = item.role;
        node.slots = item.slots;
        node.master = item.master;
        nodes.push(node);
      }
      result.nodes = nodes;
    }
    return result;
  }
}

function fillSnapshot(raw: RawSnapshot): ServerSnapshot {
  const snapshot: ServerSnapshot = new ServerSnapshot();
  snapshot.version = raw.version;
  snapshot.mode = raw.mode;
  snapshot.role = raw.role;
  snapshot.port = raw.port;
  snapshot.os = raw.os;
  snapshot.uptimeSeconds = raw.uptimeSeconds;
  snapshot.usedMemory = raw.usedMemory;
  snapshot.maxMemory = raw.maxMemory;
  snapshot.memFragmentation = raw.memFragmentation;
  snapshot.hits = raw.hits;
  snapshot.misses = raw.misses;
  snapshot.hitRate = raw.hitRate;
  snapshot.connectedClients = raw.connectedClients;
  snapshot.replicas = raw.replicas;
  snapshot.rdbLastSave = raw.rdbLastSave;
  snapshot.rdbChanges = raw.rdbChanges;
  snapshot.aofEnabled = raw.aofEnabled;
  const groups: InfoGroup[] = [];
  for (let g: number = 0; g < raw.groups.length; g++) {
    const rawGroup: RawGroup = raw.groups[g];
    const group: InfoGroup = new InfoGroup(rawGroup.name);
    for (let f: number = 0; f < rawGroup.fields.length; f++) {
      group.fields.push(new InfoField(rawGroup.fields[f].key, rawGroup.fields[f].value));
    }
    groups.push(group);
  }
  snapshot.groups = groups;
  const keyspaces: KeyspaceStat[] = [];
  for (let k: number = 0; k < raw.keyspaces.length; k++) {
    const item: RawKeyspace = raw.keyspaces[k];
    const stat: KeyspaceStat = new KeyspaceStat(item.db);
    stat.keys = item.keys;
    stat.expires = item.expires;
    stat.avgTtl = item.avgTtl;
    keyspaces.push(stat);
  }
  snapshot.keyspaces = keyspaces;
  const distributions: DbDistribution[] = [];
  for (let d: number = 0; d < raw.distributions.length; d++) {
    const rawDist: RawDistribution = raw.distributions[d];
    const dist: DbDistribution = new DbDistribution(rawDist.db);
    for (let g: number = 0; g < rawDist.groups.length; g++) {
      dist.groups.push(new InfoField(rawDist.groups[g].name, rawDist.groups[g].value));
    }
    distributions.push(dist);
  }
  snapshot.distributions = distributions;
  return snapshot;
}
