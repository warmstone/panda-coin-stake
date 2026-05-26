# PandaCoinStake 合约设计

## 概述

`PandaCoinStake` 是一个基于区块的质押系统合约。支持创建多个质押池，每个池子配置独立的质押代币和奖励速率。用户质押代币后按区块累积 PandaCoin 奖励，奖励以 mint 方式发放。

## 技术选型

| 选项 | 决定 |
|------|------|
| 生态 | EVM / Solidity ^0.8.20 |
| 可升级 | UUPS Proxy |
| 工具链 | Foundry / Forge |
| 依赖 | OpenZeppelin Contracts + Contracts Upgradeable |

## 核心数据结构

```
struct Pool {
    address stTokenAddress;      // 质押代币地址（address(0) 表示 ETH）
    uint256 rewardRate;          // 每质押代币、每区块的 PandaCoin 奖励数量（18 位精度）
    uint256 lockBlocks;          // 锁定期（区块数）
    uint256 startBlock;          // 本池质押开始区块
    uint256 endBlock;            // 本池质押结束区块
    uint256 lastRewardBlock;     // 上次更新奖励的区块号
    uint256 accPandaCoinPerST;   // 累计每质押代币的 PandaCoin 奖励（18 位精度）
    uint256 stTokenAmount;       // 池子总质押量
    bool exists;                 // 池子是否已创建
    bool paused;                 // 池子是否暂停
}

struct UnstakeRequest {
    uint256 amount;              // 解质押数量
    uint256 unlockBlock;         // 可提现区块号
}

struct User {
    uint256 stAmount;            // 质押数量
    uint256 finishedPandaCoin;   // 已结算的 PandaCoin（用于 acc 模式扣减）
    uint256 pendingPandaCoin;    // 待领取的 PandaCoin
    UnstakeRequest[] requests;   // 解质押请求队列
}
```

### 状态变量

```
PandaCoinToken public rewardToken;          // PandaCoin 代币（带 mint 权限）
mapping(uint256 => Pool) public pools;
mapping(uint256 => mapping(address => User)) public users;
uint256 public poolCount;

bool public globalPaused;                    // 全局暂停开关
```

## 奖励计算模型

每个池子独立计算。采用经典的 `accRewardPerToken` + `finishedReward` 模式，Gas 效率高，单次操作只更新受影响用户的 pending 值。

```
// 池子级：每区块奖励
poolRewardPerBlock = rewardRate × stTokenAmount

// 池子级：累计每质押代币奖励
accPandaCoinPerST += (elapsedBlocks × rewardRate × stTokenAmount) / stTokenAmount
                   = elapsedBlocks × rewardRate

// 用户级：待领取奖励
pending = user.stAmount × pool.accPandaCoinPerST - user.finishedPandaCoin + user.pendingPandaCoin
```

区块截断：计算 elapsedBlocks 时，有效结束区块取 `min(block.number, pool.endBlock)`，确保结束后不再累积。

## 权限模型

| 角色 | 权限 |
|------|------|
| DEFAULT_ADMIN_ROLE | 全局暂停/恢复、角色管理、设置 PandaCoin mint 权限 |
| OPERATOR_ROLE | 创建池子、设置 rewardRate、设置 lockBlocks、设置起止区块 |
| UPGRADE_ROLE | UUPS 合约升级 |

## 暂停机制

- **globalPaused**: 暂停所有状态的变更操作（stake、unstake、claim、withdraw 全部禁止）
- **pool.paused**: 仅暂停该池子的 stake、unstake，不影响 withdraw（用户可取回已解锁的本金）

## 核心函数

### 管理函数

| 函数 | 权限 | 说明 |
|------|------|------|
| `initialize(token, owner)` | — | 初始化 PandaCoin 地址、角色授予 |
| `createPool(stToken, rewardRate, lockBlocks, startBlock, endBlock)` | OPERATOR | 创建新质押池 |
| `setRewardRate(poolId, rate)` | OPERATOR | 更新奖励速率 |
| `setLockBlocks(poolId, blocks)` | OPERATOR | 更新锁定期 |
| `setPoolBlocks(poolId, startBlock, endBlock)` | OPERATOR | 更新池子起止区块 |
| `pausePool(poolId)` / `unpausePool(poolId)` | OPERATOR | 池子暂停/恢复 |
| `globalPause()` / `globalUnpause()` | ADMIN | 全局暂停/恢复 |
| `grantOperator(addr)` / `revokeOperator(addr)` | ADMIN | 管理 OPERATOR 角色 |

### 用户函数

| 函数 | 说明 |
|------|------|
| `stake(poolId, amount)` | 质押 ERC-20 代币（需提前 approve） |
| `stakeETH()` | 质押 ETH（poolId=0 且 stTokenAddress=address(0) 的池子） |
| `unstake(poolId, amount)` | 提交解质押请求，锁定 lockBlocks 个区块后可变现 |
| `withdraw(poolId)` | 提取已解锁的质押代币 |
| `claim(poolId)` | 领取待结算的 PandaCoin 奖励（mint 到用户地址） |

### 查询函数

| 函数 | 说明 |
|------|------|
| `pendingReward(poolId, user)` | 查询用户当前可领取奖励 |
| `stakingBalance(poolId, user)` | 查询用户质押余额 |
| `withdrawAmount(poolId, user)` | 查询用户锁定中和可提取的代币数量 |
| `poolLength()` | 返回池子总数 |
| `getPool(poolId)` | 返回池子完整信息 |

## 事件

```
event CreatePool(uint256 indexed poolId, address indexed stToken, uint256 rewardRate, uint256 lockBlocks);
event Stake(address indexed user, uint256 indexed poolId, uint256 amount);
event RequestUnstake(address indexed user, uint256 indexed poolId, uint256 amount, uint256 unlockBlock);
event Withdraw(address indexed user, uint256 indexed poolId, uint256 amount);
event Claim(address indexed user, uint256 indexed poolId, uint256 reward);
event SetRewardRate(uint256 indexed poolId, uint256 newRate);
event SetLockBlocks(uint256 indexed poolId, uint256 newLockBlocks);
event PoolPaused(uint256 indexed poolId);
event PoolUnpaused(uint256 indexed poolId);
event GlobalPaused();
event GlobalUnpaused();
```

## 两阶段解质押流程

```
unstake(poolId, amount)
  → 结算 pending 奖励
  → 减少 user.stAmount
  → 创建 UnstakeRequest{ amount, unlockBlock = block.number + pool.lockBlocks }
  → 减少 pool.stTokenAmount

withdraw(poolId)
  → 遍历 requests 队列
  → 收集所有 unlockBlock <= block.number 的请求
  → 从队列中移除已处理的请求
  → 转账质押代币给用户
```

请求按时间顺序插入，按顺序弹出（FIFO）。

## 测试策略

1. **单元测试**：奖励计算（正常区间、跨 startBlock、跨 endBlock、零质押）、锁定期逻辑
2. **积分测试**：完整质押→解质押→提现→领取流程、追加质押结算
3. **边界测试**：空池子、最大数值、区块号边界
4. **权限测试**：各角色可调用/不可调用的函数
5. **暂停测试**：全局暂停和池子暂停下的操作行为
6. **Fuzz 测试**：随机质押量、随机区块间隔的奖励一致性
7. **升级测试**：UUPS 升级后状态保持
