# railway-wakeup

在 Railway cloud agent 里定期向外发送少量数据，阻止机器因空闲而自动休眠。

## 一键启动

在要保活的机器里运行：

```bash
curl -fsSL https://raw.githubusercontent.com/myabs666/railway-wakeup/main/start.sh | bash
```

结果只有一行：

- `[成功]`：保活进程已在后台运行，第一批数据已发出。
- `[失败]`：后面写着原因。

脚本下载到 `~/keepawake`，启动后立即退出。重复运行会用最新版本重启。

## 管理

```bash
bash ~/keepawake/keepawake.sh status   # 是否在运行、发送次数
bash ~/keepawake/keepawake.sh log      # 日志
bash ~/keepawake/keepawake.sh stop     # 停止
```

机器重启、手动休眠或额度用完后进程会消失，需要重新运行一键命令。

## 配置

| 环境变量 | 默认值 | 说明 |
|---|---|---|
| `KEEP_URL` | `https://$RAILWAY_PUBLIC_DOMAIN/` | 数据发往的地址，只填你自己的 |
| `KEEP_BYTES` | `10240` | 每次发送字节数，至少 8192 |
| `KEEP_INTERVAL` | `7` | 间隔秒数，1 到 9 |

如果提示没有目标地址（例如当前终端里没有 `RAILWAY_PUBLIC_DOMAIN`）：

```bash
curl -fsSL https://raw.githubusercontent.com/myabs666/railway-wakeup/main/start.sh | KEEP_URL=https://你的域名/ bash
```

## 原理

按 [Railway 文档](https://docs.railway.com/cloud-agents/manage#sleep-wake-and-delete)，机器在以下三点同时持续 5 分钟后自动休眠：

1. 没有 SSH 客户端连接
2. 发送流量低于每 15 秒 8 KiB
3. 没有编码代理在工作或等待回复

本脚本每 7 秒发送 10 KB，让第 2 点不成立。

## 费用

默认配置每月出网约 4 到 5 GB，约 0.2 美元。机器保持唤醒期间内存和 CPU 照常计费，这部分远高于流量费，估计每月 5 到 10 美元。以 [官方价格](https://docs.railway.com/pricing/plans#vm-pricing) 为准。

## 验证情况

在一台机器上连续运行 9 小时未中断。没有做过停用脚本的对照测试，不能完全排除其他连接让机器保持唤醒。

## 依赖

Linux、`bash`、`curl`、`setsid`。

## 许可

见 [LICENSE](LICENSE)。
