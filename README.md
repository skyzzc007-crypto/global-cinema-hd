# 全球影视 HD（Global Cinema HD）

一个从零开始的 Android 影视发现应用。项目与其他仓库完全独立。

## 当前实现路线
- Flutter Android 应用，简体中文界面。
- 通过用户自己的 TMDB API Read Access Token 获取最新上映、热门电影和搜索结果。
- 影片详情展示简介、评分、海报与预告片入口。
- 通过 JustWatch 查询合法观看渠道；不伪造可播放片源或绕过付费/地域限制。
- GitHub Actions 自动构建 Android APK 并上传构建产物。

## 配置影视数据
在 TMDB 创建 API Read Access Token，然后在应用设置中填写。Token 只保存在本机，不提交到仓库。

## 构建
GitHub Actions 工作流 `Android APK` 会在 push 到 main 后自动构建 APK。构建成功后可在 Actions 对应运行记录的 Artifacts 下载。

## 说明
本项目目前处于初始实现阶段。未配置 TMDB Token 时，应用会显示配置提示；不会把示例数据冒充真实片库。
