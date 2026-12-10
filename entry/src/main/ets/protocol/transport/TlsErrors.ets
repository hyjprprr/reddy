/**
 * 把底层 TLS 错误翻成人能看懂的原因。
 *
 * 单独成文件是为了能被单测直接加载：`TlsTransport` 里有 `@ohos.net.socket`，
 * Node 里 import 不进来，而这段文案逻辑恰好最需要逐分支断言。
 *
 * 证书类失败在系统错误里通常只给一句英文（`SSL peer certificate ...`），
 * 直接透传等于让用户去搜。这里统一归成「证书校验不通过」并给出三种常见成因，
 * 让用户知道该查证书而不是查网络。
 */
export function tlsErrorText(err: Error | null | undefined): string {
  if (err === null || err === undefined) {
    return 'TLS 连接失败：未知错误';
  }
  const raw: string = err.message === undefined || err.message === null ? '' : err.message;
  const text: string = raw.length > 0 ? raw : '网络错误';
  const lower: string = text.toLowerCase();
  const certLike: boolean = lower.indexOf('cert') >= 0 || lower.indexOf('ssl') >= 0 ||
    lower.indexOf('tls') >= 0 || lower.indexOf('handshake') >= 0 ||
    text.indexOf('证书') >= 0;
  if (certLike) {
    const base: string = 'TLS 握手失败：证书校验不通过（自签名 / 主机名不匹配 / 证书链不完整）';
    // 底层有时只回一句 `SSL is null`：既没说清是哪类证书问题，又比自诊断文案更难懂，
    // 这种情况只保留归类后的说法；真带着证书细节（`SSL peer certificate ...`）才附上原文
    const hasDetail: boolean = lower.indexOf('cert') >= 0 || text.indexOf('证书') >= 0;
    return hasDetail ? base + ' · ' + text : base;
  }
  if (lower.indexOf('timeout') >= 0 || text.indexOf('超时') >= 0) {
    return 'TLS 连接超时：确认端口是 TLS 端口（rediss://）且网络可达';
  }
  return 'TLS 连接失败：' + text;
}
