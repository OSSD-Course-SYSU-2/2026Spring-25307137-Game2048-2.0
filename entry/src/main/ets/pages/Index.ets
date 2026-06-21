import { deviceInfo } from '@kit.BasicServicesKit';
import { display } from '@kit.ArkUI';

// 定义移动结果类型
interface MoveResult {
  row: number[];
  scoreAdded: number;
}

// 关卡配置
interface LevelConfig {
  name: string;
  target: number;
  gridSize: number;
  shape: string;
  description: string;
}

@Entry
@Component
struct Index {
  // 页面状态
  @State showMenu: boolean = true
  @State showLevelSelect: boolean = false
  @State showGame: boolean = false

  // 游戏状态
  @State gameMode: string = 'normal'
  @State currentLevel: number = 1
  @State grid: number[][] = [
    [2, 0, 0, 0],
    [0, 4, 0, 0],
    [0, 0, 8, 0],
    [0, 0, 0, 16]
  ];
  @State score: number = 0;
  @State highScore: number = 0;
  @State levelHighScores: number[] = [0, 0, 0, 0];
  @State unlockedLevels: number = 1;

  // 触摸相关状态
  @State startX: number = 0;
  @State startY: number = 0;
  @State endX: number = 0;
  @State endY: number = 0;

  // 根据设备类型判断是否为手表设备
  private isWearable: boolean = deviceInfo.deviceType === 'wearable';
  // 是否为平板设备（通过组件渲染宽度动态判断）
  @State isTablet: boolean = false

  // 关卡配置
  private levels: LevelConfig[] = [
    { name: '第1关', target: 2048, gridSize: 4, shape: 'normal', description: '标准棋盘' },
    { name: '第2关', target: 1024, gridSize: 5, shape: 'corners', description: '四角棋盘' },
    { name: '第3关', target: 1024, gridSize: 5, shape: 'diamond', description: '菱形棋盘' },
    { name: '第4关', target: 512, gridSize: 5, shape: 'cross', description: '十字棋盘' }
  ]

  // 判断是否为障碍物
  isObstacle(row: number, col: number): boolean {
    const level: LevelConfig = this.levels[this.currentLevel - 1]
    const size = level.gridSize
    const center = Math.floor(size / 2)

    switch (level.shape) {
      case 'cross':
        // 十字：只有中间行和中间列可用（9格）
        return !(row === center || col === center)
      case 'corners':
        // 四角：四个3x3区域可用，仅中心格为障碍（24格）
        return (row === center && col === center)
      case 'diamond':
        // 菱形：曼哈顿距离<=2的格子可用（13格）
        return (Math.abs(row - center) + Math.abs(col - center) > 2)
      case 'ring':
        // 环形：只有外圈可用（16格）
        return !(row === 0 || row === size - 1 || col === 0 || col === size - 1)
      case 'diagonal':
        // 对角：只有两条对角线可用（9格）
        return !(row === col || row + col === size - 1)
      default:
        return false
    }
  }

  // 初始化游戏
  initGame(): void {
    if (this.gameMode === 'challenge') {
      const level = this.levels[this.currentLevel - 1]
      const size = level.gridSize

      this.grid = []
      for (let i = 0; i < size; i++) {
        const row: number[] = []
        for (let j = 0; j < size; j++) {
          row.push(this.isObstacle(i, j) ? -1 : 0)
        }
        this.grid.push(row)
      }
    } else {
      this.grid = [
        [0, 0, 0, 0],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
        [0, 0, 0, 0]
      ];
    }
    this.score = 0;
    this.addRandomTile();
    this.addRandomTile();
  }

  // 在空白位置随机生成一个新数字（90%概率为2，10%概率为4）
  addRandomTile(): void {
    const emptyCells: Array<[number, number]> = [];
    for (let i = 0; i < this.grid.length; i++) {
      for (let j = 0; j < this.grid[i].length; j++) {
        if (this.grid[i][j] === 0) {
          emptyCells.push([i, j]);
        }
      }
    }
    if (emptyCells.length === 0) {
      return;
    }
    const randomIndex = Math.floor(Math.random() * emptyCells.length);
    const cell = emptyCells[randomIndex];
    const row = cell[0];
    const col = cell[1];
    // 整体重新赋值grid以确保@State状态更新
    const newGrid: number[][] = []
    for (let i = 0; i < this.grid.length; i++) {
      const newRow: number[] = []
      for (let j = 0; j < this.grid[i].length; j++) {
        if (i === row && j === col) {
          newRow.push(Math.random() < 0.9 ? 2 : 4)
        } else {
          newRow.push(this.grid[i][j])
        }
      }
      newGrid.push(newRow)
    }
    this.grid = newGrid
  }

  // 移动并合并行（向左移动），障碍物分隔行，数字不能穿过障碍物
  moveRowLeft(row: number[]): MoveResult {
    let scoreAdded = 0;
    const result: number[] = []

    // 按障碍物将行分割成多个段，每段独立处理
    let segment: number[] = []
    for (let i = 0; i < row.length; i++) {
      if (row[i] === -1) {
        // 先处理当前段
        const merged = this.mergeSegment(segment)
        scoreAdded += merged.scoreAdded
        // 填充回结果
        for (let j = 0; j < segment.length; j++) {
          result.push(j < merged.row.length ? merged.row[j] : 0)
        }
        // 添加障碍物
        result.push(-1)
        segment = []
      } else {
        segment.push(row[i])
      }
    }
    // 处理最后一段
    if (segment.length > 0) {
      const merged = this.mergeSegment(segment)
      scoreAdded += merged.scoreAdded
      for (let j = 0; j < segment.length; j++) {
        result.push(j < merged.row.length ? merged.row[j] : 0)
      }
    }

    return { row: result, scoreAdded: scoreAdded };
  }

  // 合并一个无障碍物的段
  mergeSegment(segment: number[]): MoveResult {
    const filtered = segment.filter(cell => cell > 0)
    let scoreAdded = 0

    for (let i = 0; i < filtered.length - 1; i++) {
      if (filtered[i] === filtered[i + 1]) {
        filtered[i] *= 2
        scoreAdded += filtered[i]
        filtered.splice(i + 1, 1)
      }
    }

    return { row: filtered, scoreAdded: scoreAdded }
  }

  // 反转行
  reverseRow(row: number[]): number[] {
    const reversed: number[] = [];
    for (let i = row.length - 1; i >= 0; i--) {
      reversed.push(row[i]);
    }
    return reversed;
  }

  // 转置网格
  transposeGrid(): number[][] {
    const transposed: number[][] = [];
    for (let i = 0; i < this.grid.length; i++) {
      transposed[i] = [];
      for (let j = 0; j < this.grid[i].length; j++) {
        transposed[i][j] = this.grid[j][i];
      }
    }
    return transposed;
  }

  // 向左移动
  moveLeft(): boolean {
    let moved = false;
    let totalScoreAdded = 0;
    const newGrid: number[][] = []

    for (let i = 0; i < this.grid.length; i++) {
      const result = this.moveRowLeft(this.grid[i]);
      if (JSON.stringify(result.row) !== JSON.stringify(this.grid[i])) {
        moved = true;
      }
      newGrid.push(result.row)
      totalScoreAdded += result.scoreAdded;
    }

    this.grid = newGrid
    this.score += totalScoreAdded;
    return moved;
  }

  // 向右移动
  moveRight(): boolean {
    const reversedGrid: number[][] = []
    for (let i = 0; i < this.grid.length; i++) {
      reversedGrid.push(this.reverseRow(this.grid[i]));
    }
    this.grid = reversedGrid
    const moved = this.moveLeft();
    const resultGrid: number[][] = []
    for (let i = 0; i < this.grid.length; i++) {
      resultGrid.push(this.reverseRow(this.grid[i]));
    }
    this.grid = resultGrid
    return moved;
  }

  // 向上移动
  moveUp(): boolean {
    this.grid = this.transposeGrid();
    const moved = this.moveLeft();
    this.grid = this.transposeGrid();
    return moved;
  }

  // 向下移动
  moveDown(): boolean {
    this.grid = this.transposeGrid();
    const moved = this.moveRight();
    this.grid = this.transposeGrid();
    return moved;
  }

  // 检查闯关模式是否过关（分数达到目标值）
  checkWin(): boolean {
    if (this.gameMode === 'normal') return false
    const target = this.levels[this.currentLevel - 1].target
    return this.score >= target
  }

  // 检查游戏是否结束
  checkGameOver(): boolean {
    for (let i = 0; i < this.grid.length; i++) {
      for (let j = 0; j < this.grid[i].length; j++) {
        if (this.grid[i][j] === 0) {
          return false;
        }
        if (this.grid[i][j] > 0) {
          if (j < this.grid[i].length - 1 && this.grid[i][j] === this.grid[i][j + 1]) return false;
          if (i < this.grid.length - 1 && this.grid[i][j] === this.grid[i + 1][j]) return false;
        }
      }
    }
    return true;
  }

  // 检查是否获胜（普通模式达到2048）
  checkGameWon(): boolean {
    for (let i = 0; i < this.grid.length; i++) {
      for (let j = 0; j < this.grid[i].length; j++) {
        if (this.grid[i][j] === 2048) {
          return true;
        }
      }
    }
    return false;
  }

  // 处理滑动
  handleSwipe(direction: string): void {
    let moved = false;

    switch (direction) {
      case 'left':
        moved = this.moveLeft();
        break;
      case 'right':
        moved = this.moveRight();
        break;
      case 'up':
        moved = this.moveUp();
        break;
      case 'down':
        moved = this.moveDown();
        break;
    }

    if (moved) {
      // 生成新数字
      this.addRandomTile();

      // 更新最高分
      if (this.gameMode === 'challenge') {
        if (this.score > this.levelHighScores[this.currentLevel - 1]) {
          this.levelHighScores[this.currentLevel - 1] = this.score
        }
      } else {
        if (this.score > this.highScore) {
          this.highScore = this.score;
        }
      }

      // 闯关模式检查
      if (this.gameMode === 'challenge' && this.checkWin()) {
        if (this.currentLevel < this.levels.length) {
          this.unlockedLevels = Math.max(this.unlockedLevels, this.currentLevel + 1)
          AlertDialog.show({
            title: '恭喜过关！',
            message: `得分: ${this.score}`,
            primaryButton: {
              value: '下一关',
              action: () => {
                this.currentLevel++
                this.initGame()
              }
            },
            secondaryButton: {
              value: '返回',
              action: () => {
                this.showGame = false
                this.showLevelSelect = true
              }
            }
          })
        } else {
          AlertDialog.show({
            title: '通关成功！',
            message: `总得分: ${this.score}`,
            primaryButton: {
              value: '返回',
              action: () => {
                this.showGame = false
                this.showMenu = true
              }
            }
          })
        }
        return
      }

      // 普通模式检查
      if (this.gameMode === 'normal' && this.checkGameWon()) {
        AlertDialog.show({
          title: '恭喜！',
          message: `你达到了2048！\n得分: ${this.score}\n最高分: ${this.highScore}`,
          primaryButton: {
            value: '继续游戏',
            action: () => {
              // 允许继续游戏
            }
          },
          secondaryButton: {
            value: '重新开始',
            action: () => {
              this.initGame();
            }
          }
        });
      } else if (this.checkGameOver()) {
        AlertDialog.show({
          title: '游戏结束',
          message: `最终得分: ${this.score}\n最高分: ${this.highScore}`,
          primaryButton: {
            value: '重新开始',
            action: () => {
              this.initGame();
            }
          },
          secondaryButton: this.gameMode === 'challenge' ? {
            value: '返回菜单',
            action: () => {
              this.showGame = false
              this.showMenu = true
            }
          } : undefined
        });
      }
    }
  }

  getTileColor(value: number): ResourceColor {
    if (value === -1) return '#8B7355'
    switch (value) {
      case 0: return '#CDC1B4';
      case 2: return '#EEE4DA';
      case 4: return '#EDE0C8';
      case 8: return '#F2B179';
      case 16: return '#F59563';
      case 32: return '#F67C5F';
      case 64: return '#F65E3B';
      case 128: return '#EDCF72';
      case 256: return '#EDCC61';
      case 512: return '#EDC850';
      case 1024: return '#EDC53F';
      case 2048: return '#EDC22E';
      default: return '#3C3A32';
    }
  }

  getTextColor(value: number): ResourceColor {
    return value <= 4 ? '#776E65' : '#F9F6F2';
  }

  getFontSize(value: number): number {
    if (this.isWearable) {
      if (value < 100) return 10;
      if (value < 1000) return 8;
      if (value < 10000) return 7;
      return 6;
    } else {
      if (value < 100) return 32;
      if (value < 1000) return 28;
      if (value < 10000) return 24;
      return 20;
    }
  }

  getGridSize(): number {
    if (this.isWearable) {
      return 140
    } else {
      if (!this.showGame) return 280
      const level = this.levels[this.currentLevel - 1]
      return level.gridSize === 4 ? 280 : 320
    }
  }

  // 主菜单构建器
  @Builder
  MenuPage() {
    if (this.isWearable) {
      // 手表极简菜单：只显示标题和两个按钮
      Column() {
        Text('2048')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#776E65')
          .margin({ bottom: 12 })

        Button('普通')
          .width(90)
          .height(36)
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .backgroundColor('#8F7A66')
          .fontColor('#FFFFFF')
          .borderRadius(8)
          .onClick(() => {
            this.gameMode = 'normal'
            this.currentLevel = 1
            this.showMenu = false
            this.showGame = true
            this.initGame()
          })
          .margin({ bottom: 8 })

        Button('闯关')
          .width(90)
          .height(36)
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .backgroundColor('#F67C5F')
          .fontColor('#FFFFFF')
          .borderRadius(8)
          .onClick(() => {
            this.gameMode = 'challenge'
            this.showMenu = false
            this.showLevelSelect = true
          })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor('#FAF8EF')
    } else {
      // 手机/平板菜单
      Column() {
        Text('2048')
          .fontSize(48)
          .fontWeight(FontWeight.Bold)
          .fontColor('#776E65')
          .margin({ top: 20, bottom: 20 })

        Button('普通模式')
          .width(200)
          .height(55)
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .backgroundColor('#8F7A66')
          .fontColor('#FFFFFF')
          .borderRadius(10)
          .onClick(() => {
            this.gameMode = 'normal'
            this.currentLevel = 1
            this.showMenu = false
            this.showGame = true
            this.initGame()
          })
          .margin({ bottom: 15 })

        Button('闯关模式')
          .width(200)
          .height(55)
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .backgroundColor('#F67C5F')
          .fontColor('#FFFFFF')
          .borderRadius(10)
          .onClick(() => {
            this.gameMode = 'challenge'
            this.showMenu = false
            this.showLevelSelect = true
          })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor('#FAF8EF')
    }
  }

  // 关卡选择构建器
  @Builder
  LevelSelectPage() {
    if (this.isWearable) {
      // 手表极简关卡选择：只显示关卡名和目标
      Column() {
        Text('选关')
          .fontSize(16)
          .fontColor('#776E65')
          .fontWeight(FontWeight.Bold)
          .margin({ bottom: 8 })

        ForEach(this.levels, (level: LevelConfig, index: number) => {
          Row() {
            Text(`${level.name}`)
              .fontSize(12)
              .fontColor(index < this.unlockedLevels ? '#FFFFFF' : '#A9A9A9')
              .fontWeight(FontWeight.Bold)
              .margin({ right: 4 })

            Text(`${level.target}`)
              .fontSize(10)
              .fontColor(index < this.unlockedLevels ? '#EEE4DA' : '#A9A9A9')
          }
          .width(110)
          .height(32)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(index < this.unlockedLevels ? '#8F7A66' : '#D3D3D3')
          .borderRadius(6)
          .enabled(index < this.unlockedLevels)
          .onClick(() => {
            this.currentLevel = index + 1
            this.showLevelSelect = false
            this.showGame = true
            this.initGame()
          })
          .margin({ bottom: 5 })
        })

        Button('返回')
          .width(70)
          .height(28)
          .fontSize(12)
          .backgroundColor('#BBADA0')
          .fontColor('#FFFFFF')
          .borderRadius(6)
          .onClick(() => {
            this.showLevelSelect = false
            this.showMenu = true
          })
          .margin({ top: 6 })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor('#FAF8EF')
    } else {
      // 手机/平板关卡选择
      Column() {
        Text('选择关卡')
          .fontSize(32)
          .fontColor('#776E65')
          .fontWeight(FontWeight.Bold)
          .margin({ top: 20, bottom: 20 })

        ForEach(this.levels, (level: LevelConfig, index: number) => {
          Row() {
            Text(`${level.name}`)
              .fontSize(20)
              .fontColor(index < this.unlockedLevels ? '#FFFFFF' : '#A9A9A9')
              .fontWeight(FontWeight.Bold)
              .margin({ right: 8 })

            Text(`${level.description}`)
              .fontSize(16)
              .fontColor(index < this.unlockedLevels ? '#EEE4DA' : '#A9A9A9')

            Text(`目标: ${level.target}`)
              .fontSize(14)
              .fontColor(index < this.unlockedLevels ? '#EEE4DA' : '#A9A9A9')
              .margin({ left: 8 })

            Text(`最高: ${this.levelHighScores[index]}`)
              .fontSize(14)
              .fontColor(index < this.unlockedLevels ? '#EDC22E' : '#A9A9A9')
              .margin({ left: 8 })
          }
          .width(280)
          .height(60)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(index < this.unlockedLevels ? '#8F7A66' : '#D3D3D3')
          .borderRadius(10)
          .enabled(index < this.unlockedLevels)
          .onClick(() => {
            this.currentLevel = index + 1
            this.showLevelSelect = false
            this.showGame = true
            this.initGame()
          })
          .margin({ bottom: 12 })
        })

        Button('返回')
          .width(120)
          .height(45)
          .fontSize(18)
          .backgroundColor('#BBADA0')
          .fontColor('#FFFFFF')
          .borderRadius(10)
          .onClick(() => {
            this.showLevelSelect = false
            this.showMenu = true
          })
          .margin({ top: 15 })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor('#FAF8EF')
    }
  }

  // 游戏界面构建器
  @Builder
  GamePage() {
    if (this.isWearable) {
      // 手表极简游戏界面：分数 + 网格 + 底部左右按钮
      Column() {
        // 分数行（紧凑）
        Row() {
          Text(`${this.score}`)
            .fontSize(12)
            .fontColor('#776E65')
            .fontWeight(FontWeight.Bold)

          if (this.gameMode === 'challenge') {
            Text(` / ${this.levels[this.currentLevel - 1].target}`)
              .fontSize(10)
              .fontColor('#F67C5F')
          }
        }
        .margin({ bottom: 4 })

        // 游戏网格
        Stack() {
          Stack()
            .width(this.getGridSize())
            .height(this.getGridSize())
            .backgroundColor('#BBADA0')
            .borderRadius(6)
            .padding(3)

          Grid() {
            ForEach(this.grid, (row: number[], rowIndex: number) => {
              ForEach(row, (value: number, colIndex: number) => {
                GridItem() {
                  Stack({ alignContent: Alignment.Center }) {
                    Stack()
                      .width('100%')
                      .height('100%')
                      .backgroundColor(this.getTileColor(value))
                      .borderRadius(3)

                    if (value > 0) {
                      Text(value.toString())
                        .fontSize(this.getFontSize(value))
                        .fontColor(this.getTextColor(value))
                        .fontWeight(FontWeight.Bold)
                    }

                    if (value === -1) {
                      Text('✕')
                        .fontSize(8)
                        .fontColor('#5C4033')
                        .fontWeight(FontWeight.Bold)
                    }
                  }
                  .width('100%')
                  .height('100%')
                }
                .backgroundColor('#BBADA0')
                .borderRadius(3)
                .padding(1)
              })
            })
          }
          .columnsTemplate(this.grid[0].map(() => '1fr').join(' '))
          .rowsTemplate(this.grid.map(() => '1fr').join(' '))
          .width(this.getGridSize())
          .height(this.getGridSize())
          .padding(3)
        }
        .onTouch((event: TouchEvent) => {
          if (event.type === TouchType.Down) {
            this.startX = event.touches[0].x;
            this.startY = event.touches[0].y;
          } else if (event.type === TouchType.Up) {
            this.endX = event.touches[0].x;
            this.endY = event.touches[0].y;
            const dx = this.endX - this.startX;
            const dy = this.endY - this.startY;
            if (Math.abs(dx) > Math.abs(dy)) {
              if (Math.abs(dx) > 15) {
                this.handleSwipe(dx > 0 ? 'right' : 'left');
              }
            } else {
              if (Math.abs(dy) > 15) {
                this.handleSwipe(dy > 0 ? 'down' : 'up');
              }
            }
          }
        })

        // 底部按钮行：左箭头 + 重置 + 右箭头 + 返回菜单
        Row() {
          Button('◀')
            .width(40)
            .height(30)
            .fontSize(12)
            .backgroundColor('#8F7A66')
            .fontColor('#FFFFFF')
            .fontWeight(FontWeight.Bold)
            .borderRadius(4)
            .onClick(() => { this.handleSwipe('left'); })

          Button('R')
            .width(30)
            .height(30)
            .fontSize(12)
            .backgroundColor('#BBADA0')
            .fontColor('#FFFFFF')
            .fontWeight(FontWeight.Bold)
            .borderRadius(4)
            .onClick(() => { this.initGame(); })
            .margin({ left: 4, right: 4 })

          Button('▶')
            .width(40)
            .height(30)
            .fontSize(12)
            .backgroundColor('#8F7A66')
            .fontColor('#FFFFFF')
            .fontWeight(FontWeight.Bold)
            .borderRadius(4)
            .onClick(() => { this.handleSwipe('right'); })
            .margin({ right: 4 })

          Button('菜单')
            .width(40)
            .height(30)
            .fontSize(10)
            .backgroundColor('#BBADA0')
            .fontColor('#FFFFFF')
            .fontWeight(FontWeight.Bold)
            .borderRadius(4)
            .onClick(() => {
              this.showGame = false
              this.showMenu = true
            })
        }
        .margin({ top: 4 })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor('#FAF8EF')
    } else {
      // 手机/平板游戏界面
      Column() {
        // 标题
        Text('2048')
          .fontSize(36)
          .fontWeight(FontWeight.Bold)
          .fontColor('#776E65')
          .margin({ top: 10, bottom: 5 })

        // 分数显示
        Row() {
          Column() {
            Text('分数')
              .fontSize(14)
              .fontColor('#EEE4DA')
              .margin({ bottom: 2 })
            Text(this.score.toString())
              .fontSize(20)
              .fontColor('#FFFFFF')
              .fontWeight(FontWeight.Bold)
          }
          .alignItems(HorizontalAlign.Center)
          .width(70)
          .height(70)
          .backgroundColor('#BBADA0')
          .borderRadius(8)
          .padding(6)
          .margin({ right: 10 })

          if (this.gameMode === 'challenge') {
            Column() {
              Text('目标')
                .fontSize(14)
                .fontColor('#EEE4DA')
                .margin({ bottom: 2 })
              Text(this.levels[this.currentLevel - 1].target.toString())
                .fontSize(20)
                .fontColor('#FFFFFF')
                .fontWeight(FontWeight.Bold)
            }
            .alignItems(HorizontalAlign.Center)
            .width(70)
            .height(70)
            .backgroundColor('#F67C5F')
            .borderRadius(8)
            .padding(6)
            .margin({ right: 10 })
          }

          Column() {
            Text('最高分')
              .fontSize(14)
              .fontColor('#EEE4DA')
              .margin({ bottom: 2 })
            Text((this.gameMode === 'challenge' ?
              this.levelHighScores[this.currentLevel - 1] : this.highScore).toString())
              .fontSize(20)
              .fontColor('#FFFFFF')
              .fontWeight(FontWeight.Bold)
          }
          .alignItems(HorizontalAlign.Center)
          .width(70)
          .height(70)
          .backgroundColor('#BBADA0')
          .borderRadius(8)
          .padding(6)
        }
        .margin({ bottom: 8 })

        // 闯关模式显示关卡名称
        if (this.gameMode === 'challenge') {
          Text(`${this.levels[this.currentLevel - 1].name}: ${this.levels[this.currentLevel - 1].description}`)
            .fontSize(16)
            .fontColor('#F67C5F')
            .fontWeight(FontWeight.Bold)
            .margin({ bottom: 5 })
        }

        // 新游戏 + 返回按钮
        Row() {
          Button('新游戏')
            .width(100)
            .height(35)
            .backgroundColor('#8F7A66')
            .fontColor('#FFFFFF')
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .borderRadius(6)
            .onClick(() => {
              this.initGame();
            })
            .margin({ right: 10 })

          Button('返回菜单')
            .width(100)
            .height(35)
            .backgroundColor('#BBADA0')
            .fontColor('#FFFFFF')
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .borderRadius(6)
            .onClick(() => {
              this.showGame = false
              this.showMenu = true
            })
        }
        .margin({ bottom: 12 })

        // 平板：网格 + 右侧方向按钮（左右布局）
        if (this.isTablet) {
          Row() {
            // 游戏网格
            Stack() {
              Stack()
                .width(this.getGridSize())
                .height(this.getGridSize())
                .backgroundColor('#BBADA0')
                .borderRadius(10)
                .padding(6)

              Grid() {
                ForEach(this.grid, (row: number[], rowIndex: number) => {
                  ForEach(row, (value: number, colIndex: number) => {
                    GridItem() {
                      Stack({ alignContent: Alignment.Center }) {
                        Stack()
                          .width('100%')
                          .height('100%')
                          .backgroundColor(this.getTileColor(value))
                          .borderRadius(6)

                        if (value > 0) {
                          Text(value.toString())
                            .fontSize(this.getFontSize(value))
                            .fontColor(this.getTextColor(value))
                            .fontWeight(FontWeight.Bold)
                        }

                        if (value === -1) {
                          Text('✕')
                            .fontSize(18)
                            .fontColor('#5C4033')
                            .fontWeight(FontWeight.Bold)
                        }
                      }
                      .width('100%')
                      .height('100%')
                    }
                    .backgroundColor('#BBADA0')
                    .borderRadius(6)
                    .padding(3)
                  })
                })
              }
              .columnsTemplate(this.grid[0].map(() => '1fr').join(' '))
              .rowsTemplate(this.grid.map(() => '1fr').join(' '))
              .width(this.getGridSize())
              .height(this.getGridSize())
              .padding(6)
            }
            .onTouch((event: TouchEvent) => {
              if (event.type === TouchType.Down) {
                this.startX = event.touches[0].x;
                this.startY = event.touches[0].y;
              } else if (event.type === TouchType.Up) {
                this.endX = event.touches[0].x;
                this.endY = event.touches[0].y;
                const dx = this.endX - this.startX;
                const dy = this.endY - this.startY;
                if (Math.abs(dx) > Math.abs(dy)) {
                  if (Math.abs(dx) > 30) {
                    this.handleSwipe(dx > 0 ? 'right' : 'left');
                  }
                } else {
                  if (Math.abs(dy) > 30) {
                    this.handleSwipe(dy > 0 ? 'down' : 'up');
                  }
                }
              }
            })

            // 右侧方向按钮（十字形排列）
            Column() {
              Row() {
                Column()
                  .width(55)
                  .height(55)
                  .margin({ right: 8 })

                Button('↑')
                  .width(55)
                  .height(55)
                  .backgroundColor('#8F7A66')
                  .fontColor('#FFFFFF')
                  .fontSize(22)
                  .fontWeight(FontWeight.Bold)
                  .borderRadius(8)
                  .onClick(() => { this.handleSwipe('up'); })
                  .margin({ bottom: 8 })

                Column()
                  .width(55)
                  .height(55)
                  .margin({ left: 8 })
              }

              Row() {
                Button('←')
                  .width(55)
                  .height(55)
                  .backgroundColor('#8F7A66')
                  .fontColor('#FFFFFF')
                  .fontSize(22)
                  .fontWeight(FontWeight.Bold)
                  .borderRadius(8)
                  .onClick(() => { this.handleSwipe('left'); })
                  .margin({ right: 8 })

                Button('↓')
                  .width(55)
                  .height(55)
                  .backgroundColor('#8F7A66')
                  .fontColor('#FFFFFF')
                  .fontSize(22)
                  .fontWeight(FontWeight.Bold)
                  .borderRadius(8)
                  .onClick(() => { this.handleSwipe('down'); })
                  .margin({ right: 8 })

                Button('→')
                  .width(55)
                  .height(55)
                  .backgroundColor('#8F7A66')
                  .fontColor('#FFFFFF')
                  .fontSize(22)
                  .fontWeight(FontWeight.Bold)
                  .borderRadius(8)
                  .onClick(() => { this.handleSwipe('right'); })
              }
            }
            .margin({ left: 15 })
            .justifyContent(FlexAlign.Center)
          }
          .alignItems(VerticalAlign.Center)
        }

        // 手机：网格 + 下方方向按钮（上下布局）
        if (!this.isTablet) {
          // 游戏网格
          Stack() {
            Stack()
              .width(this.getGridSize())
              .height(this.getGridSize())
              .backgroundColor('#BBADA0')
              .borderRadius(10)
              .padding(6)

            Grid() {
              ForEach(this.grid, (row: number[], rowIndex: number) => {
                ForEach(row, (value: number, colIndex: number) => {
                  GridItem() {
                    Stack({ alignContent: Alignment.Center }) {
                      Stack()
                        .width('100%')
                        .height('100%')
                        .backgroundColor(this.getTileColor(value))
                        .borderRadius(6)

                      if (value > 0) {
                        Text(value.toString())
                          .fontSize(this.getFontSize(value))
                          .fontColor(this.getTextColor(value))
                          .fontWeight(FontWeight.Bold)
                      }

                      if (value === -1) {
                        Text('✕')
                          .fontSize(18)
                          .fontColor('#5C4033')
                          .fontWeight(FontWeight.Bold)
                      }
                    }
                    .width('100%')
                    .height('100%')
                  }
                  .backgroundColor('#BBADA0')
                  .borderRadius(6)
                  .padding(3)
                })
              })
            }
            .columnsTemplate(this.grid[0].map(() => '1fr').join(' '))
            .rowsTemplate(this.grid.map(() => '1fr').join(' '))
            .width(this.getGridSize())
            .height(this.getGridSize())
            .padding(6)
          }
          .margin({ bottom: 15 })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.startX = event.touches[0].x;
              this.startY = event.touches[0].y;
            } else if (event.type === TouchType.Up) {
              this.endX = event.touches[0].x;
              this.endY = event.touches[0].y;
              const dx = this.endX - this.startX;
              const dy = this.endY - this.startY;
              if (Math.abs(dx) > Math.abs(dy)) {
                if (Math.abs(dx) > 30) {
                  this.handleSwipe(dx > 0 ? 'right' : 'left');
                }
              } else {
                if (Math.abs(dy) > 30) {
                  this.handleSwipe(dy > 0 ? 'down' : 'up');
                }
              }
            }
          })

          // 下方方向按钮
          Column() {
            Row() {
              Column()
                .width(45)
                .height(45)
                .margin({ right: 8 })

              Button('↑')
                .width(45)
                .height(45)
                .backgroundColor('#8F7A66')
                .fontColor('#FFFFFF')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .borderRadius(6)
                .onClick(() => { this.handleSwipe('up'); })
                .margin({ bottom: 8 })

              Column()
                .width(45)
                .height(45)
                .margin({ left: 8 })
            }

            Row() {
              Button('←')
                .width(45)
                .height(45)
                .backgroundColor('#8F7A66')
                .fontColor('#FFFFFF')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .borderRadius(6)
                .onClick(() => { this.handleSwipe('left'); })
                .margin({ right: 8 })

              Button('↓')
                .width(45)
                .height(45)
                .backgroundColor('#8F7A66')
                .fontColor('#FFFFFF')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .borderRadius(6)
                .onClick(() => { this.handleSwipe('down'); })
                .margin({ right: 8 })

              Button('→')
                .width(45)
                .height(45)
                .backgroundColor('#8F7A66')
                .fontColor('#FFFFFF')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .borderRadius(6)
                .onClick(() => { this.handleSwipe('right'); })
            }
          }
          .margin({ top: 5, bottom: 15 })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#FAF8EF')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .padding({ top: 10, bottom: 10 })
    }
  }

  build() {
    Stack() {
      if (this.showMenu) {
        this.MenuPage()
      }

      if (this.showLevelSelect) {
        this.LevelSelectPage()
      }

      if (this.showGame) {
        this.GamePage()
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((oldArea: Area, newArea: Area) => {
      // 通过实际渲染宽度判断是否为平板（>=520vp视为平板）
      const width = Number(newArea.width)
      if (width > 0) {
        this.isTablet = width >= 520
      }
    })
  }
}