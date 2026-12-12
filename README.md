# 构建眼 4.0

**只做一件事：让你知道构建卡在哪。**

Minis 在 GitHub Actions 上编 IPA / deb 的时候，这个 App 告诉你：现在第几步、几成、这步平时多久、是不是卡住了。

## 三个页面

| 页面 | 看什么 |
|---|---|
| 总览 | 所有在跑的构建：进度环、当前阶段、已用/预计剩余、最后一行日志；排队中的显示等了多久；下面是最近构建 |
| 详情 | 步骤时间轴（每步实际耗时 vs 平时耗时）、日志、产物下载、GitHub 跳转 |
| 设置 | Token、同步的仓库开关、完成提醒、灵动岛、卡住判定倍数、Bark、外观 |

## 进度是怎么来的（重要）

GitHub 官方 API **不提供**运行中的日志和百分比。所以这里有两套算法：

1. **精确模式（推荐）**：仓库的 workflow 自己上报。`ci/progress.sh` 会往 commit 写一条 status，App 读到的就是真实百分比，还能看到「正在编译哪个文件」。新仓库的模板会自动带上。
2. **估算模式**（没上报的仓库自动用）：用「已完成步骤的实际耗时 + 当前步骤已用时间」÷「历史各步骤平均耗时」。跑过几次之后挺准，第一次只能按步骤数。

## 卡住判定

- 当前步骤 > 平时耗时 × 1.8 → 标黄「比平时慢」
- > 3 倍且多花 3 分钟 → 标红「可能卡住」+ Bark 推送
- 排队 > 10 分钟 → 提醒「还在排队，runner 容量紧张」

## 新仓库自动同步

打开 App 后每 5 分钟拉一次 `GET /user/repos`（带缓存），发现新的、有 Actions 工作流的仓库就自动加入总览，不用手动添加。

## 给新仓库加「精确进度」

在 workflow 里加三行（完整示例见 `ci/progress.sh` 顶部）：

```yaml
permissions:
  contents: read
  statuses: write
```

```yaml
      - name: 安装进度上报
        run: |
          curl -sSL "$PROGRESS_URL" -o /tmp/progress.sh   # 或把 ci/progress.sh 放进仓库
          echo "source /tmp/progress.sh" >> $GITHUB_ENV

      - name: 编译
        run: |
          source ci/progress.sh
          progress 10 "安装依赖" ""
          make_progress 12 12 70 "编译" make package
          progress 85 "打包 DEB" "dpkg-deb --build layout"
          progress 95 "上传产物" ""
```

`progress 42 "编译" "Compiling Tweak.xm (3/5)"` —— 三个参数分别是百分比、阶段名、最后一行日志。

## 构建（GitHub Actions）

推 `main` 自动出未签名 IPA，产物在 Actions 的 Artifacts 里。

```bash
xcodegen generate
xcodebuild -project BuildEye.xcodeproj -scheme BuildEye -configuration Release \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

## 安装

TrollStore 打开 IPA → Install。

## 版本

- **4.0.0** — 重写：只留构建监控；进度环/步骤时间轴/卡住判定；自动同步新仓库；精确进度（workflow 自报）；灵动岛。
