# SteamPipe 本地准备模板

此目录不含 Steamworks SDK、AppID、账号或上传脚本。它不会连接 Steam、创建商店页面、上传构建或发布分支。3.3 发行包保留不动；本轮默认只准备 macOS，Windows 模板是可选的未来目标。

1. 在自己的 Steamworks 合作伙伴后台取得真实 AppID 和 macOS DepotID，配置独立 macOS depot、包授权和 `.app` 启动项。SDK 从官方后台下载，不把凭证写入仓库。
2. 将准备发布的完整、签名并公证的 `.app` 放入一个专用 staging 目录。不要把源码、正式存档、调试兑换码资料、服务端密钥或测试结果放入该目录。
3. 本地生成只含文件映射的预览配置：

```sh
python3 services/steam/prepare.py \
  --app-id YOUR_NUMERIC_APP_ID \
  --mac-depot-id YOUR_NUMERIC_DEPOT_ID \
  --mac-content /path/to/staging/mac \
  --output /path/to/steam-local-preview
```

占位字串会被拒绝，必须填写真实数字 ID。程序仅写 `app_mac.vdf`、`depot_mac.vdf` 和 `local-preparation.json`；不会导出游戏。`Preview=1`、`SetLive` 为空。使用自己的 SDK/SteamCMD 做本地 preview 后，人工核查文件清单和已安装副本；只有在另行决定上传时才改 preview，并在 Steamworks 私有 beta 验证。此交付没有执行这一步。[SteamPipe 官方说明](https://partner.steamgames.com/doc/sdk/uploading)

Windows 不会自动构建或声明支持。已有验证过的 Windows staging 后，可额外传 `--windows-depot-id` 与 `--windows-content`；两种平台脚本分开生成，避免一次操作意外发布另一平台。

当前游戏网络为自有直连 / 中继，未接入 Steam 登录、好友邀请、匹配大厅、Steam Datagram Relay、云存档或成就。未来适配应保留现有 `CoopSession` 房间协议，在 transport 边界新增 Steam 连接适配，真实初始化失败时回退到现有入口。不要把普通 ENet / WebSocket 中继标为 SDR。使用 SDR 需要 Steam 网络 API 和相应身份/发布条件；开源传输本身不提供 Valve 中继访问权。[SDR 官方说明](https://partner.steamgames.com/doc/features/multiplayer/steamdatagramrelay)

完整发布缺项见 [4.0 Steam 发布准备](../../docs/4.0Steam发布准备.md)。
