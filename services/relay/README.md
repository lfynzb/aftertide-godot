# 归途：雾岸 4.0 ENet 中继

这是独立的房间转发服务。所有游戏客户端向公共中继发起出站 UDP 连接，因此玩家主机不必拥有公网 IPv4 或做端口映射。**玩家主机仍然计算战斗和游戏结果**；中继不持有角色、金币、物品、存档，也不执行游戏消息中的指令。

当前交付包含源码、Docker 配置和本机多进程验证。未租用或部署香港服务器，未获得 Steam AppID，也未使用其他游戏的测试 AppID。需要服务器时，可以将这个包放到自己拥有的 Linux 主机。

## 生成和启动

在游戏源码根目录运行：

```sh
python3 services/relay/make_bundle.py --out /tmp/homeward-relay40
```

会生成独立目录及同名 ZIP。将该目录复制到服务器后，在目录中执行：

```sh
docker compose up --build -d
docker compose logs -f relay
```

防火墙和云安全组放行 **UDP 28740**。该端口是 ENet UDP，HTTP 反向代理不能代替它。可在部署目录 `.env` 写 `RELAY_PORT=其他端口` 改宿主机监听端口。客户端填写服务器域名/IP、对应 UDP 端口；房主创建后分享房间码和入房口令。

Docker 构建下载官方 Godot 4.5.1 Linux 运行程序并核对固定 SHA-256，支持 amd64/arm64。校验值来源为 [Godot 官方 4.5.1 发布资产](https://github.com/godotengine/godot-builds/releases/expanded_assets/4.5.1-stable)。服务以非 root 用户运行，根文件系统只读，临时目录限额，日志轮换；无数据库和持久化卷。服务重启会关闭现有房间。

也可以在独立部署目录使用本地 Godot 4.5.1：

```sh
godot --headless --path . --script res://services/relay/server.gd -- --port=28740 --bind=0.0.0.0
```

若从完整游戏源码运行，同一命令也可用；不会加载 `main.tscn`。看到 `RELAY40_READY` 表示监听成功。进程健康检查只检查服务进程存活；实际连接验证应使用游戏或下述多进程测试。

## 房间和协议

- 每房最多 4 个逻辑成员，房主 ID 固定为 1，其他为 2～4。ENet 真实连接 ID 与逻辑 ID 分离。
- 随机 8 位房间码；口令默认用密码学随机数生成 16 字节，也可自行设置至少 4 字符的密码。中继内存仅保存口令哈希，不提供房间列表。
- 握手版本必须为 `hw-coop-40-1`。入房验证 8 秒超时，已连接但无有效流量 18 秒关闭。客户端每 3 秒发送心跳。
- 主机退出或断连时，中继通知所有剩余成员并关闭房间，不自动迁移主机。
- 客户端只能向主机发消息；主机可以广播或向当前房间的成员定向发送。中继根据真实 ENet 连接注入来源，不信客户端自报的 `sender`。
- 通道 0：可靠握手和成员管理；1：可靠动作；2：有序不可靠输入；3：有序不可靠快照。
- 每包最多 32,768 字节，只允许有界 JSON 字典/数组/字符串/有限数字/布尔/null。禁止 Variant/Object 反序列化，不调用 `get_var`、`bytes_to_var`、RPC、脚本路径或对象方法。
- 最多 32 房、160 物理连接、每 IP 16 连接/4 房；每 IP 每分钟最多 120 次新连接。未认证连接每秒限 16 包 / 64 KiB；认证后普通成员 360 包 / 1 MiB，房主 1200 包 / 2 MiB，支持 1200 字节以内的独立快照分包。身份由实际连接确定，客户端不能自行声明房主限额。超限或身份伪造会断开该连接。
- 房主客户端从中继接收三位队友的汇总流量时，入站预算为 3 MiB/秒、1200 包/秒；中继仍分别限制每位队友 1 MiB/秒，房主向中继发送仍限 2 MiB/秒。
- 房间密码控制加入权限，但此版 ENet 链路**没有传输加密**，不把它用于传送账号密码等敏感凭据。公网运营的 DDoS 防护与带宽策略仍由服务器运营方配置。

## 传输接口

游戏侧 `scripts/net/coop_transport.gd` 是独立 `Node`，自行 `poll()`，不使用场景 RPC。接口为：

```text
host_direct(port, secret="") -> Error
join_direct(address, port, secret) -> Error
host_relay(address, port, secret="") -> Error
join_relay(address, port, room_code, secret) -> Error
send_message(channel, payload:Dictionary, target_id=0) -> bool
room_info() -> {local_id, host_id, members, room_code, join_secret, ready, mode}
close(reason="离开房间")
```

信号：`room_ready(info)`、`member_joined(id)`、`member_left(id, reason)`、`message_received(sender_id, channel, payload)`、`disconnected(reason)`、`connection_failed(reason)`。客户端目标 0/1 都表示主机；主机目标 0 表示其他成员，不向自身回环。

JSON 数字在线上会解析为浮点；逻辑成员 ID 已由传输层规范成整数。游戏层应对动作类型、范围、所有权、频率再次验证，不能仅凭客户端 payload 决定伤害或金币。

`stats().sent_bytes` 与 `received_bytes` 统计编码后的应用包字节（发送成功入队 / 实际收包），不包含 ENet、UDP、IP 头或可靠重传开销。计数属于传输实例的累计值，测量一局或一段时间应取前后差值。

## 测试

完整游戏源码中执行：

```sh
python3 tests/test_transport40.py --output /tmp/homeward-transport40
```

测试启动真实独立 Godot 主机、三客户端及中继进程，仅连接 `127.0.0.1`，不访问玩家存档。包含满员、错误口令、版本不匹配、伪造来源、跨成员发送、超长/Variant 包、重复使用成员槽、主机关闭和异常终止。UDP 代理在 ENet 下实际加入延迟、抖动及丢包，以验证可靠动作重传；不是只用 mock 模拟消息。

`configure_test_impairment(latency_ms, jitter_ms, loss, seed)` 另外提供应用测试接口：延迟和抖动作用于游戏消息，丢包只用于输入/快照，可靠动作仍保序。不要用应用层丢弃可靠消息来冒充 ENet 网络丢包测试。
