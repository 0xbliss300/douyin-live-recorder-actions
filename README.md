# Douyin Live Recorder (GitHub Actions -> Google Drive)

每天 **北京时间 00:30 – 06:00** 自动在 GitHub Actions 云端监控录制抖音直播，并将录制完成的视频通过 `rclone` 自动上传至 Google Drive。

## 功能特点
- 100% 免费、无需信用卡（公开仓库 GitHub Actions 无时长限制）
- 所有敏感信息（直播间链接、Google Drive 凭据、抖音 Cookie）均保存在 **GitHub Secrets**，绝不写入代码仓库
- 开启 30 分钟自动分段录制（`ts` 录制防损坏，完成后自动无损转 `mp4`）
- 后台每 3 分钟自动将已完成分段上传到 Google Drive 并删除临时文件，05:55 优雅收尾上传剩余视频
- 支持手动点击 **Run workflow** 测试（可自定义测试分钟数，例如 5 分钟）

## 需要配置的 GitHub Secrets
在仓库的 `Settings -> Secrets and variables -> Actions` 中配置：

| Secret 名称 | 必填 | 说明 |
|---|---|---|
| `DOUYIN_URLS` | 是 | 要监控的抖音直播间链接，每行一个（建议最多 2 个），如 `https://live.douyin.com/123456` |
| `RCLONE_CONF` | 是 | 本机 `rclone config` 生成的完整 `rclone.conf` 内容（remote 名称为 `gdrive`） |
| `GDRIVE_FOLDER` | 否 | Google Drive 目标文件夹路径，默认为 `DouyinRecordings` |
| `DOUYIN_COOKIE` | 否 | 可选，若默认 Cookie 失效触发风控时，在此填入你浏览器里的抖音 Cookie |
