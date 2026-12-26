# Pang 大师隐私政策 / Pang Focus Privacy Policy

更新日期 / Last updated: 2026-12-26

## 简体中文

### 本机数据

Pang 大师无需注册账号。任务和预设、专注时长和成果笔记、呼吸放松及冥想记录、心情和文字、统计所用的记录、提醒和其他偏好设置都保存在你的 Mac 上。应用不会将这些记录上传到开发者服务器，也不提供云同步。应用没有广告，不集成第三方广告或分析 SDK，也不追踪你。

如启用专注守护，应用会在本机保存你通过系统文件选择器选中的 App 的名称、标识、路径，以及沙盒版的安全范围书签。专注时，应用通过 macOS 提供的接口识别所选 App 的运行和显示状态，并尝试隐藏其窗口。应用不会读取所选 App 中的文档、聊天或屏幕内容。应用使用本机计时信息处理长按和点击间隔。通知由 macOS 管理，你可以在系统设置中关闭通知。本机诊断日志可能包含通知状态、错误代码和 App 技术标识，应用不会上传这些日志。

### 主动提交的反馈

只有点击「设置 → 意见反馈 → 提交反馈」，应用才会通过 HTTPS 将反馈发送给开发者的反馈服务。提交内容包括反馈类型、正文和随机生成的反馈编号。你可以填写联系方式，也可以关闭默认勾选的「附上应用和 macOS 版本」。应用不会自动附带任务、专注记录、心情文字或日志。开发者使用反馈来处理问题、改进应用，以及在你留下联系方式时回复你。开发者在需要登录的管理页面查看反馈。未提交的草稿暂存在设置窗口内存中。

反馈服务由 Cloudflare Workers 和 D1 托管。数据库位于亚太地区，网络处理和存储可能涉及跨境传输。Cloudflare 在处理请求时会接收到 IP 地址。反馈服务使用按小时轮换的 IP 哈希计数来限制滥用，不把原始 IP 存入反馈数据库。限流计数最迟约 25 小时清理。Cloudflare 按自身政策处理基础设施和安全数据。 [Cloudflare 隐私政策](https://www.cloudflare.com/privacypolicy/)

### 保留、查阅与删除

你可以在「设置 → 隐私与数据」分别删除本机的专注记录及成果笔记、心情记录、冥想完成记录、保存的任务，或清空守护名单和访问书签。清空名单会关闭守护。删除需要确认，且无法在应用内撤销。进行中的计时或冥想结束后才能删除。系统通知、系统日志和已有备份由 macOS 或你使用的备份服务管理。

服务端反馈保留 180 天，到期后从管理列表移除，由每日任务清理。你可以通过「设置 → 意见反馈」申请查阅或删除之前提交的反馈。请提供原反馈编号及必要的核验信息，避免填写密码。开发者核验后处理。删除本机记录不会删除服务端反馈。删除的反馈可能在受限的数据库恢复副本中再保留最多 7 天。

你可以在应用内阅读隐私政策。隐私问题请通过「设置 → 意见反馈」联系开发者。 [支持页面](https://pang-feedback.maxwithcoconut.workers.dev/support)

## English

### Data on your Mac

Pang Focus works without an account. Your tasks and presets, focus history and notes, breathing and meditation history, moods and journal entries, records used to calculate statistics, reminders, and other preferences stay on your Mac. The app does not upload those records to the developer's server or offer cloud sync. The app contains no ads or third-party advertising or analytics SDKs, and it does not track you.

When you enable Focus Guard, the app stores the name, identifier, and path of the apps you choose in the macOS file picker. The sandboxed version also stores a security-scoped bookmark. During a focus session, the app uses macOS APIs to check whether selected apps are running or visible and attempts to hide their windows. The app does not read documents, conversations, or screen contents from those apps. Pang Focus uses local timing information to measure presses and clicks. macOS manages notifications, which you can turn off in System Settings. Local diagnostic logs may contain notification status, error codes, and technical app identifiers. Pang Focus does not upload these logs.

### Feedback you choose to send

The app sends your feedback over HTTPS when you select Settings → Feedback → Submit. The submission includes the category, message, and a randomly generated feedback ID. You can leave your contact details blank and turn off the option to include app and macOS versions, which is selected by default. The app does not attach tasks, focus history, journal entries, or logs automatically. The developer uses feedback to address problems and improve the app, and can reply if you provide contact details. The developer views feedback through a sign-in-protected page. Unsubmitted drafts stay in memory while the settings window is open.

Cloudflare Workers and D1 host the feedback service. The database is in the Asia-Pacific region. Network processing and storage may involve transfers across borders. Cloudflare receives your IP address when it handles a request. To limit abuse, the feedback service counts requests using an hourly rotating hash of the IP address. It does not store the raw IP address in the feedback database. Rate-limit entries are cleared within about 25 hours. Cloudflare handles infrastructure and security data under its own policy. [Cloudflare Privacy Policy](https://www.cloudflare.com/privacypolicy/)

### Retention, access, and deletion

In Settings → Privacy & Data, you can delete focus history and notes, mood entries, meditation completions, or saved tasks, or clear the Focus Guard list and its bookmarks. Clearing that list turns off Focus Guard. Deletion requires confirmation and cannot be undone in the app. First finish any active timer or meditation. macOS or your backup provider manages system notifications, system logs, and existing backups.

The feedback service retains submissions for 180 days. Expired submissions stop appearing in the admin list, and a daily job removes them. To request access to or deletion of a submission, contact the developer through Settings → Feedback. Include the original feedback ID and any details needed to verify the request. Avoid including passwords. Deleting records from your Mac does not delete submitted feedback. Deleted feedback may remain in restricted database recovery copies for up to seven additional days.

You can read the privacy policy in the app. To contact the developer about privacy, use Settings → Feedback. [Support page](https://pang-feedback.maxwithcoconut.workers.dev/support)
