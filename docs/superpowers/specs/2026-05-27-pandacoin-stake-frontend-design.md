# PandaCoinStake 前端设计

## 概述

为 PandaCoinStake 合约构建的 staking dApp，包含用户质押页面和运营管理面板。支持多链部署，暗色 DeFi 风格。

## 技术栈

| 选项 | 决定 |
|------|------|
| 框架 | Next.js (App Router) + TypeScript |
| 合约交互 | wagmi v2 + viem |
| 样式 | Tailwind CSS |
| 组件库 | shadcn/ui（基于 Radix） |
| 状态管理 | TanStack Query（wagmi 内置） |

## 页面结构

侧边栏导航，三个页面：

```
┌─────────────┬──────────────────────────┐
│ Sidebar     │                          │
│             │                          │
│ 🏦 质押     │  ←── 默认页面             │
│ ⚙️ 管理     │  ←── 仅 OPERATOR_ROLE    │
│ 📜 记录     │  ←── 事件历史             │
│             │                          │
└─────────────┴──────────────────────────┘
```

### 质押页面

左右分栏布局。左侧池子卡片列表，点击选中后右侧展示操作面板。

**左侧 — 池子卡片列表：**
- 每个卡片显示：代币名称、总质押量、奖励速率（换算为每小时/每天）、锁定期、状态标签（进行中/已结束/未开始/暂停）
- 选中态高亮边框

**右侧 — 操作面板（选中池子后展示）：**
- 用户质押余额 + 待领奖励数值（醒目展示）
- Stake 区域：输入框 + 最大按钮 + Stake 按钮。ETH 池直接调 `stakeETH`，ERC-20 池先检查 allowance 再调 `stake`
- Claim 区域：展示 `pendingReward`，点击 Claim 调 `claim`
- Unstake 区域：输入框 + Unstake 按钮
- Withdraw 区域：展示 `locked` 和 `withdrawable` 数量，Withdraw 按钮

### 管理页面

仅对持有 `OPERATOR_ROLE` 的地址可见。表格布局：

- 顶部工具栏：池子数量 + "创建池子"按钮
- 表格列：ID、代币、Reward Rate、锁定期、起止区块、状态、操作
- 内联编辑：点击 Rate/锁定期/区块的 ✏️ 图标弹出小型输入框，确认后调对应 setter
- 暂停/恢复按钮切换
- 创建池子：点击按钮弹出模态框，填写 stToken、rewardRate、lockBlocks、startBlock、endBlock

### 记录页面

拉取合约事件（Stake、RequestUnstake、Withdraw、Claim），以时间线或表格形式展示当前连接钱包的历史操作。

## 数据层设计

### 自定义 Hooks

| Hook | 合约调用 | 说明 |
|------|----------|------|
| `usePoolList()` | `poolLength()` + 遍历 `getPool(i)` | 全量池子数据，TanStack Query 缓存 |
| `useUserStake(poolId)` | `stakingBalance` + `pendingReward` + `withdrawAmount` | 用户在指定池子的状态 |
| `usePandaBalance()` | PandaCoin `balanceOf` | 用户 PandaCoin 余额 |
| `useTokenMeta(tokenAddress)` | ERC20 `symbol` + `decimals` | 质押代币的元数据 |
| `useBlockTime(blocks)` | 最近区块 timestamp | 区块数估算为时间 |

### 数值格式化

- 所有合约返回的 uint256 用 `formatEther` 展示，18 位精度
- `rewardRate` 很小（如 0.01 ether），展示时换算为"每小时"或"每天"的估算值
- 锁定期展示为区块数 + 估算时间（`≈ X 分钟`）

## 钱包与多链

### wagmi 配置

```ts
// 支持 chains: [mainnet, sepolia, ...]
// 每个 chain 配置对应的合约地址
// 通过 useChainId + useAccount 获取当前连接信息
```

- Header 右侧：Chain 下拉切换 + 钱包连接按钮
- 切换链时自动刷新合约数据（TanStack Query 按 chainId 做 cache key）

### 合约地址配置

```ts
const CONTRACT_ADDRESSES: Record<number, {
  pandaCoin: `0x${string}`;
  pandaCoinStake: `0x${string}`;
}> = {
  [sepolia.id]: { pandaCoin: '0x...', pandaCoinStake: '0x...' },
  [mainnet.id]: { pandaCoin: '0x...', pandaCoinStake: '0x...' },
};
```

## 错误处理与边界

- **质押未开始** (`block.number < startBlock`)：显示倒计时，disable Stake 按钮
- **质押已结束** (`block.number >= endBlock`)：隐藏 Stake/Unstake，保留 Withdraw/Claim
- **池子暂停**：disable Stake/Unstake 按钮 + 展示暂停原因
- **全局暂停**：顶部全局 banner 提示
- **allowance 不足**：Stake 前先弹出 Approve 交易确认
- **pendingReward = 0**：Claim 按钮置灰
- **无成熟 unstake 请求**：Withdraw 按钮置灰

## 文件结构

```
panda-stake-frontend/
├── src/
│   ├── app/
│   │   ├── layout.tsx           # wagmi + query + theme providers
│   │   ├── page.tsx              # 质押页面（默认路由）
│   │   ├── admin/
│   │   │   └── page.tsx          # 管理页面
│   │   ├── history/
│   │   │   └── page.tsx          # 记录页面
│   │   └── globals.css
│   ├── components/
│   │   ├── header.tsx            # 连接按钮 + 链切换
│   │   ├── sidebar.tsx           # 侧边栏导航
│   │   ├── pool-card.tsx         # 池子摘要卡片
│   │   ├── pool-list.tsx         # 池子卡片列表容器
│   │   ├── stake-panel.tsx       # 质押/解质押操作面板
│   │   ├── reward-panel.tsx      # 奖励展示 + claim
│   │   ├── admin-table.tsx       # 管理表格
│   │   ├── create-pool-dialog.tsx # 创建池子弹窗
│   │   └── ui/                   # shadcn 组件
│   ├── hooks/
│   │   ├── use-pool-list.ts
│   │   ├── use-user-stake.ts
│   │   ├── use-panda-balance.ts
│   │   ├── use-token-meta.ts
│   │   └── use-block-time.ts
│   ├── contracts/
│   │   ├── abi.ts                # PandaCoinStake + PandaCoin + ERC20 ABI
│   │   └── addresses.ts          # 多链合约地址映射
│   ├── lib/
│   │   ├── wagmi.ts              # wagmi config
│   │   └── format.ts             # formatEther / block-time helpers
│   └── types/
│       └── pool.ts               # Pool, UserState 类型定义
```

## 测试策略

1. 单组件测试：每个 hook 用 mock wagmi provider 测试数据转换
2. 集成测试：完整质押→Claim→Unstake→Withdraw 流程在 Anvil 本地链上验证
3. 多链测试：切换链后验证合约地址和 RPC 切换正确
4. 管理面板测试：创建池子、修改参数、暂停/恢复
