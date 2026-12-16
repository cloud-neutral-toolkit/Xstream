# 构建与发布触发规则

`build-and-release.yml` 在 `main`、`release/v*` 分支和 `v*` tag 推送时运行；合并到 `main` 会触发发布构建。针对 `main` 的 PR 在相关源码、脚本或工作流变化时运行构建验证。也可通过 `workflow_dispatch` 指定构建 ref 与发布 tag。定时任务用于清理旧日构建 tag。

正式发布构建 Linux x64、Windows x64、macOS Apple Silicon、iOS arm64 和 Android；发布矩阵不包含 macOS x64。Linux x64 的公开矩阵列出 DEB、RPM 与 TAR.GZ，历史 GitHub Release 仍保留原有产物。

Android 正式构建须读取 `kv/data/prod/services/xconnect/android/play` 的发布签名，发布矩阵须同步到 OSS 和 R2；密钥或镜像凭据缺失时发布失败。PR 验证使用测试签名。
