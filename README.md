# 全球影视 HD（Global Cinema HD）

一个从零开始的 Android 影视发现与播放应用。项目独立开发。

## 当前实现
- Flutter Android 应用，简体中文界面。
- 通过用户自己的 TMDB API Read Access Token 获取电影资料、热门内容与搜索结果。
- 本地收藏。
- 网络播放器：支持设备/插件可解码的直接媒体 URL（包括常见 MP4 与 HLS）。
- 首个片源 Provider：Internet Archive。只展示元数据明确声明 Creative Commons BY/BY-SA 或 Public Domain/CC0 许可、且存在可播放视频文件的项目。
- Provider 聚合接口已建立；单个来源失败不会阻断其他来源，结果按播放 URL 去重。
- 片源可用性检测：优先 HEAD，必要时回退到单字节 Range 请求；按可访问状态与响应耗时排序。
- 播放器具备候选线路自动回退：当前线路初始化或播放报错时尝试下一条可用线路。
- GitHub Actions 自动分析、测试并构建 Android APK。

## 片源与版权边界
本应用不会把“全网任何片源都能找到”作为可保证的承诺。未公开索引、需要登录/验证码、受 DRM 或访问控制保护的内容无法保证被发现。当前自动播放源搜索仅覆盖已接入且有明确开放许可的来源；未标注许可或权利状态不明确的内容会被过滤。来源页面上的许可信息仍需以权利人声明及实际适用法律为准。

## 配置影视数据
在 TMDB 创建 API Read Access Token，然后在应用设置中填写。Token 只保存在本机，不提交到仓库。

## 构建
GitHub Actions 工作流 Android APK 会在 push 到 main 后自动构建 APK。构建成功后可在 Actions 对应运行记录的 Artifacts 下载。

## 当前限制
- 尚未接入商业流媒体平台的授权播放 API。
- 尚未完成多来源并发搜索、播放地址健康检测与自动切线的完整闭环。
- 尚未完成真机兼容性与长时间播放验证。
