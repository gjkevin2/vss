# VPS 选购测试清单（自用版）

> 目标：在**付钱之前**判断这条线路能不能用，避免"白天正常、晚高峰爆炸"。
> 核心结论：**决定体验的不是带宽，是丢包率。**

---

## 0. 三条铁律

1. **绝不买年付** —— 先用按小时计费的机器测，确认后再找便宜长期机。
2. **只在晚高峰测（20:00–23:00）** —— 白天所有线路都好，没有参考价值。
3. **丢包率 > 2% 直接放弃** —— 其余指标再好也救不回来。

---

## 1. 购买前的免费验证（最重要）

| 手段 | 怎么做 | 看什么 |
|---|---|---|
| **Test IP** | 商家产品页底部找 `Test IPv4`，没买就能 ping | 直接跑第 3 节脚本 |
| **Looking Glass** | `lg.商家域名`，可从他们节点反测 | 看路由是否绕路 |
| **ASN 查询** | `curl https://ipinfo.io/<IP>` | `org` 是否为机房直营 |
| **退款政策** | 确认是否 3~7 天无理由 | 不支持退款 = 风险自担 |

**Test IP 数据不好 → 直接放弃这家，不用聊了。**

### 按小时计费的"试水"平台（测地区用）

| 平台 | 起价 | 覆盖 |
|---|---|---|
| Vultr | $0.009/hr | 东京/大阪/首尔/新加坡（地区最全，首选） |
| DigitalOcean | $0.007/hr | 新加坡/东京 |
| AWS Lightsail | $0.0048/hr | 东京/首尔/新加坡 |
| Oracle 永久免费 | $0 | 东京/首尔/大阪（申请难） |

> **认知**：大厂用标准 transit，不是 CN2 GIA。它测出的是"这个**地区**的基线"，不是某家优化线路商的水平。逻辑：
> `Vultr 东京 70ms/丢包4%` → 说明日本方向可行 → `CN2 GIA 日本` 理论上能到 `45ms/0.5%`

---

## 2. 评分卡（照这个打分）

| # | 指标 | 🟢 优秀 | 🟡 可用 | 🔴 放弃 |
|---|---|---|---|---|
| 1 | **丢包率**（晚高峰 200 包） | **< 0.5%** | 0.5–2% | **> 2%** |
| 2 | RTT 均值 | 见下表 | 超表 1.5 倍 | 更差 |
| 3 | RTT 抖动（max−min） | **< 10ms** | 10–30ms | **> 30ms** |
| 4 | 路由 | 直连、跳数少 | 轻微绕路 | 明显绕美/绕日 |
| 5 | 单线程下行带宽 | **> 50 Mbps** | 20–50 | **< 20** |
| 6 | 晚高峰掉速（对比白天） | < 20% | 20–50% | **> 50%** |
| 7 | UDP 丢包（要用 hy2 才看） | < 1% | 1–3% | > 3% |

**权重：1 > 6 > 3 > 5 > 4 > 2 > 7**

### 地区 RTT 参考（晚高峰，国内测）

| 地区 | 普通 BGP | 优化线路（CN2 GIA / CMIN2 / IEPL） |
|---|---|---|
| 香港 | 40–80 ms | **20–40 ms** |
| 日本 | 60–120 ms | **35–60 ms** |
| 韩国 | 50–100 ms | 40–70 ms |
| 新加坡 | 80–150 ms | 55–85 ms |
| 美西 | 160–250 ms | 140–180 ms |
| 美东 | 220–320 ms | 180–240 ms |

---

## 3. 测试脚本（Windows，复制即用）

把 `$ip` 换成目标机 IP。

```powershell
$ip = "1.2.3.4"

Write-Host "`n===== 1. 丢包与 RTT（200 包）=====" -ForegroundColor Cyan
ping.exe -n 200 $ip

Write-Host "`n===== 2. 路由 =====" -ForegroundColor Cyan
tracert.exe -d -h 20 -w 1000 $ip

Write-Host "`n===== 3. TCP 建连稳定性（50 次）=====" -ForegroundColor Cyan
$ok = 0; $fail = 0; $t = @()
1..50 | ForEach-Object {
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $c  = New-Object Net.Sockets.TcpClient
  try   { $c.Connect($ip, 22); $sw.Stop(); $ok++; $t += $sw.Elapsed.TotalMilliseconds }
  catch { $fail++ }
  finally { $c.Close() }
}
"TCP 成功 $ok / 失败 $fail"
if ($t.Count) {
  $min = ($t | Measure-Object -Minimum).Minimum
  $max = ($t | Measure-Object -Maximum).Maximum
  $avg = ($t | Measure-Object -Average).Average
  "RTT min={0:N0} max={1:N0} avg={2:N0} jitter={3:N0} ms" -f $min,$max,$avg,($max-$min)
}
```

> 端口 22 未开就换成任意开放 TCP 端口。

### 带宽（VPS 端先起服务）

```bash
# VPS 上
apt install -y iperf3 && iperf3 -s -p 5201
```

```powershell
# 本地，先放行 5201/TCP
# 单线程下行（看真实单连接质量）
.\iperf3.exe -c <vps_ip> -p 5201 -R -t 20
# 4 线程下行（看总带宽上限）
.\iperf3.exe -c <vps_ip> -p 5201 -R -P 4 -t 20 -O 3
```

### UDP 质量（想用 hysteria2 才测）

```bash
# VPS
iperf3 -s -p 5201
# 本地
.\iperf3.exe -c <vps_ip> -p 5201 -u -b 10M -t 20
# 看 Lost/Total Datagrams
```

---

## 4. 路由识别（tracert 输出对照）

| 看到 | 含义 |
|---|---|
| `59.43.x.x` 只出现 1–2 次 | ✅ **CN2 GIA**（电信顶级） |
| `59.43.x.x` 出现 3+ 次 | 🟡 CN2 GT，晚高峰可能拥塞 |
| `202.97.x.x` | ❌ 163 普通线路，晚高峰必炸 |
| `219.158.x.x` | 联通 9929 / 普通线路 |
| 出国后绕东京/洛杉矶再绕回 | ❌ 绕路，直接放弃 |
| 第 5–10 跳延迟从 30ms 突跳 250ms+ | ❌ 国际出口拥塞 |

---

## 5. 避坑清单

| 陷阱 | 识别方法 |
|---|---|
| 把 **CN2 GT 当 CN2 GIA** 卖 | 必须 tracert 看到 `59.43.x.x` 且仅 1–2 跳 |
| **无限流量 / 1Gbps 共享** | 必然超售，晚高峰掉到个位数 Mbps |
| **超低价年付（$10/年）** | 典型"白天正常、20:00 后丢包 30%+" |
| 宣传图很好看 | 图永远是凌晨测的，无效 |
| 只测一次就付款 | 必须连测 **3 天晚高峰** |
| 不支持退款 | 风险全在你，慎买年付 |
| 未验证就上 UDP 协议（hysteria2） | UDP 易被 QoS，先测第 7 项 |

---

## 6. 决策流程

```
Test IP / 按小时机
      │
      ▼
晚高峰跑脚本（连测 3 天）
      │
      ├── 丢包 < 0.5%，RTT 达表，抖动 <10ms，带宽 >50Mbps
      │        └─→ ✅ 值得买，优先选支持退款的
      │
      ├── 丢包 0.5–2%
      │        └─→ 🟡 可接受，但只买月付，先观察一个月
      │
      └── 丢包 > 2% 或 晚高峰掉速 >50%
               └─→ ❌ 放弃，换一家 / 换地区
```

---

## 7. 买定后的部署基线（已在本机验证有效）

1. **关闭 IPv6**（若机器无全局 IPv6 地址，默认是黑洞，每连接白等 200–300ms）
   ```bash
   cat > /etc/sysctl.d/99-disable-ipv6.conf <<'EOF'
   net.ipv6.conf.all.disable_ipv6=1
   net.ipv6.conf.default.disable_ipv6=1
   EOF
   sysctl -p /etc/sysctl.d/99-disable-ipv6.conf
   ```
   验证：`AF_INET6` 连接应 <1ms 报 `Network is unreachable`，而不是 timed out 3s。

2. **协议优先选 TCP 443**
   | 协议 | 抗封锁 | 备注 |
   |---|---|---|
   | VLESS + Reality + Vision | ⭐⭐⭐⭐⭐ | 首选，无需证书 |
   | Trojan + TLS | ⭐⭐⭐⭐ | 需域名证书 |
   | SS-2022 | ⭐⭐⭐ | 简单，特征稍明显 |
   | hysteria2 / TUIC (UDP) | ⭐⭐ | 易被 QoS，弱网才有优势 |
   | VMess | ⭐ | 可被主动探测，不推荐 |

3. **DNS**：用 UDP 53（`1.1.1.1` / `8.8.8.8`），别用 DoH/DoT；开 `cache_file`。

4. **不用** `domain_strategy`（sing-box 1.12 已废弃），靠系统关 IPv6。

---

## 8. 一句话总结

> **带宽决定"下载多快"，丢包决定"能不能用"。先看丢包，再看 RTT 抖动，最后才看带宽。**
> **测试只在晚高峰做，购买永远先用按小时计费的机器试。**
