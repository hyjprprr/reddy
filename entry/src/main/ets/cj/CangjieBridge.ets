import { cjAdd, cjEcho, cjPing, cjRedisPing, cjRedisTlsPing } from 'libohos_app_cangjie_entry.so';

export function cjAddValue(a: number, b: number): number {
  return cjAdd(a, b);
}

export function cjEchoValue(text: string): string {
  return cjEcho(text);
}

export function cjPingValue(): string {
  return cjPing();
}

export function cjRedisPingValue(host: string, port: number, password: string): string {
  return cjRedisPing(host, port, password);
}

export function cjRedisTlsPingValue(host: string, port: number, verifyName: string, ca: string,
  password: string): string {
  return cjRedisTlsPing(host, port, verifyName, ca, password);
}
