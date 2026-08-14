# 本地聊记远程管理服务

这是安卓“本地聊记”的配套网页后台。管理员可在网页里编辑本应用的账号资料、联系人、头像和消息，安卓端使用独立设备密钥通过 HTTPS 拉取档案。它不会读取或修改真正的微信数据。

## 本机启动

需要 Node.js 20 或更高版本，无需安装第三方 npm 包。

```powershell
$env:ADMIN_PASSWORD='至少12位的后台管理密码'
$env:DEVICE_TOKEN='至少24位的设备同步密钥'
$env:CHAT_ADMIN_DATA_DIR='D:\local-chat-admin-data'
$env:HOST='127.0.0.1'
$env:PORT='8787'
node .\server.mjs
```

浏览器打开 `http://127.0.0.1:8787`。安卓模拟器可填写 `http://10.0.2.2:8787`；真实手机不要使用这个地址。

## Ubuntu 公网部署

1. 安装 Node.js 20+ 和 Caddy，将 `remote-server` 上传到 `/opt/local-chat-admin/remote-server`。
2. 创建无登录权限的系统用户 `localchat`，并创建仅该用户可读写的 `/var/lib/local-chat-admin`。
3. 参考 `.env.example` 创建 `/etc/local-chat-admin.env`，权限设为 `600`。管理密码与设备密钥必须不同。
4. 复制 `deploy/local-chat-remote.service` 到 `/etc/systemd/system/`，执行 `systemctl daemon-reload` 和 `systemctl enable --now local-chat-remote`。
5. 参考 `deploy/Caddyfile.example` 换成自己的域名。域名解析到服务器后，Caddy 会自动申请 HTTPS 证书。
6. 安卓 App 的“我 → 远程管理配置”只填写 `https://你的域名` 和 `DEVICE_TOKEN`，不要填写后台管理密码。

服务默认仅监听 `127.0.0.1:8787`，应由 Caddy/Nginx 提供公网 HTTPS。不要将 8787 裸端口直接开放到公网，也不要使用公网 HTTP。

## 数据与备份

档案、上传媒体、配置摘要和自动版本备份均位于 `CHAT_ADMIN_DATA_DIR`。每次网页保存都会产生备份。迁移时应整体备份此目录，尤其注意其中包含聊天内容与头像，不应放进公开 Git 仓库。

## 健康检查

```bash
curl https://chat.example.com/health
```

设备同步接口为 `/api/sync/archive`，需要请求头 `Authorization: Bearer <DEVICE_TOKEN>`。管理登录使用独立的 HttpOnly Cookie。
