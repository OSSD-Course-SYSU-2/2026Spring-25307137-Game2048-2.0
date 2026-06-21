这是一个 2048 数字合并游戏，具备以下功能：

3.1 双游戏模式
项目提供两种游戏模式。普通模式（normal） 采用经典 4x4 棋盘，目标是将数字合并达到 2048。闯关模式（challenge） 包含 4 个关卡，每关拥有不同的棋盘形状和目标分数，通过当前关卡才能解锁下一关。
<img width="236" height="502" alt="屏幕截图 2026-06-21 223350" src="https://github.com/user-attachments/assets/fbc12f21-5263-45d7-8330-de6647b712b0" />


3.2 四个闯关关卡
第1关为标准棋盘，4x4 网格，目标分数 2048，无障碍物。
第2关为四角棋盘，5x5 网格，目标分数 1024，仅中心格为障碍物，四个 3x3 区域可用（共 24 格）。
第3关为菱形棋盘，5x5 网格，目标分数 1024，曼哈顿距离不超过 2 的格子可用（共 13 格）。
第4关为十字棋盘，5x5 网格，目标分数 512，仅中间行和中间列可用（共 9 格）。
<img width="229" height="503" alt="屏幕截图 2026-06-21 223414" src="https://github.com/user-attachments/assets/d4c1501a-ed8b-4303-a8bf-a82f3e7578c1" />
<img width="432" height="957" alt="屏幕截图 2026-05-12 170600" src="https://github.com/user-attachments/assets/dc63edf8-7a17-47da-93f6-21993b687e99" />
<img width="226" height="505" alt="屏幕截图 2026-06-21 224110" src="https://github.com/user-attachments/assets/93fcaed9-f54b-4ed6-9095-38e3a5b95102" />
<img width="227" height="506" alt="屏幕截图 2026-06-21 224204" src="https://github.com/user-attachments/assets/f310c672-f7c8-427a-81b0-8f50f4e3b903" />
<img width="236" height="507" alt="屏幕截图 2026-06-21 224547" src="https://github.com/user-attachments/assets/131bd9c6-f41b-4967-a315-b4c83ad50610" />

3.3 一次开发多段部署
手机：竖屏布局，网格 + 下方方向按钮
平板：横屏布局，网格 + 右侧方向按钮（宽度 >= 520vp 自动切换）
手表：极简布局，缩小网格 + 底部按钮行
<img width="609" height="385" alt="屏幕截图 2026-06-21 224732" src="https://github.com/user-attachments/assets/98ca0732-d567-4852-97fc-928867f5ccf0" />
<img width="279" height="230" alt="屏幕截图 2026-06-21 224750" src="https://github.com/user-attachments/assets/7e56f22e-26b7-4db3-8381-6b50705658dd" />
<img width="323" height="250" alt="屏幕截图 2026-06-21 224801" src="https://github.com/user-attachments/assets/79f49ce0-1330-4f91-80ac-087d7051bace" />

3.4 核心游戏机制
滑动操作（触摸手势识别）+ 方向按钮操作
数字合并逻辑（相同数字碰撞合并）
障碍物系统（闯关模式中 -1 表示障碍物，数字不能穿过障碍物）

随机生成新数字（90% 概率为 2，10% 概率为 4）
分数计算与最高分记录
关卡解锁机制（通过当前关卡才能解锁下一关）
游戏结束检测（无空格且无相邻相同数字）
胜利检测（普通模式达到 2048，闯关模式达到目标分数）
