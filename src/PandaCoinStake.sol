// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

// PandaCoin mint 所需的最小接口
interface IPandaCoinMint {
    function mint(address to, uint256 amount) external;
}

contract PandaCoinStake is
    Initializable,
    AccessControlUpgradeable,
    UUPSUpgradeable,
    PausableUpgradeable
{
    // ============================
    //         类型定义
    // ============================

    struct Pool {
        address stTokenAddress;      // 质押代币地址，address(0) 表示 ETH
        uint256 rewardRate;          // 每质押代币、每区块的 PandaCoin 奖励（18 位精度）
        uint256 lockBlocks;          // 解质押锁定期（区块数）
        uint256 startBlock;          // 质押开始区块
        uint256 endBlock;            // 质押结束区块（结束后不再累积奖励）
        uint256 lastRewardBlock;     // 最近一次更新奖励的区块号
        uint256 accPandaCoinPerST;   // 累计每质押代币的 PandaCoin 奖励（18 位精度）
        uint256 stTokenAmount;       // 池子总质押量
        bool exists;                 // 是否已创建
        bool paused;                 // 池子级暂停（仅禁止 stake/unstake，不影响 withdraw）
    }

    struct UnstakeRequest {
        uint256 amount;              // 解质押数量
        uint256 unlockBlock;         // 可提现区块号
    }

    struct User {
        uint256 stAmount;            // 当前质押数量
        uint256 finishedPandaCoin;   // 已结算奖励（acc 模式扣减项）
        uint256 pendingPandaCoin;    // 待领取的 PandaCoin
        UnstakeRequest[] requests;   // 解质押请求队列（FIFO）
        uint256 firstRequestIndex;   // 第一个未处理请求的索引
    }

    // ============================
    //       ERC-7201 存储
    // ============================

    /// @custom:storage-location erc7201:pandacoin.stake
    struct StakeStorage {
        IPandaCoinMint pandaCoin;
        mapping(uint256 => Pool) pools;
        mapping(uint256 => mapping(address => User)) users;
        uint256 poolCount;
        bool globalPaused;
    }

    // keccak256(abi.encode(uint256(keccak256("pandacoin.stake")) - 1)) & ~bytes32(uint256(0xff))
    bytes32 private constant STAKE_STORAGE =
        0xcef72f29e615595218b639cd637f901835ed62a7b3efcaaff1c2af9477c3f100;

    function _s() private pure returns (StakeStorage storage $) {
        assembly {
            $.slot := STAKE_STORAGE
        }
    }

    // ============================
    //         角色常量
    // ============================

    // 池子管理：创建池子、设置 rewardRate/lockBlocks/起止区块、池子暂停
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    // UUPS 合约升级
    bytes32 public constant UPGRADE_ROLE = keccak256("UPGRADE_ROLE");

    // ============================
    //           事件
    // ============================

    event CreatePool(
        uint256 indexed poolId,
        address indexed stToken,
        uint256 rewardRate,
        uint256 lockBlocks,
        uint256 startBlock,
        uint256 endBlock
    );
    event Stake(address indexed user, uint256 indexed poolId, uint256 amount);
    event RequestUnstake(address indexed user, uint256 indexed poolId, uint256 amount, uint256 unlockBlock);
    event Withdraw(address indexed user, uint256 indexed poolId, uint256 amount);
    event Claim(address indexed user, uint256 indexed poolId, uint256 reward);
    event SetRewardRate(uint256 indexed poolId, uint256 newRate);
    event SetLockBlocks(uint256 indexed poolId, uint256 newLockBlocks);
    event SetPoolBlocks(uint256 indexed poolId, uint256 startBlock, uint256 endBlock);
    event PoolPaused(uint256 indexed poolId);
    event PoolUnpaused(uint256 indexed poolId);
    event GlobalPaused();
    event GlobalUnpaused();

    // ============================
    //        构造 & 初始化
    // ============================

    constructor() {
        _disableInitializers();
    }

    /// @notice 初始化合约，设置 PandaCoin 地址并授予初始角色
    /// @param _pandaCoin PandaCoin 代币合约地址（需有 mint 权限）
    function initialize(IPandaCoinMint _pandaCoin) public initializer {
        __AccessControl_init();
        __Pausable_init();

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(OPERATOR_ROLE, msg.sender);
        _grantRole(UPGRADE_ROLE, msg.sender);

        _s().pandaCoin = _pandaCoin;
    }

    // ============================
    //        池子管理 (OPERATOR)
    // ============================

    /// @notice 创建新质押池
    /// @param stToken 质押代币地址，address(0) 表示 ETH 池
    /// @param rewardRate 每质押代币每区块的 PandaCoin 奖励（18 位精度）
    /// @param lockBlocks 解质押锁定期（区块数）
    /// @param startBlock 质押开始区块
    /// @param endBlock 质押结束区块（结束后停止累积奖励）
    function createPool(
        address stToken,
        uint256 rewardRate,
        uint256 lockBlocks,
        uint256 startBlock,
        uint256 endBlock
    ) external onlyRole(OPERATOR_ROLE) {
        require(stToken != address(0) || _s().poolCount == 0, "ETH pool must be poolId=0");
        require(block.number < endBlock, "endBlock must be after current block");
        require(startBlock < endBlock, "startBlock must be before endBlock");

        StakeStorage storage $ = _s();
        uint256 poolId = $.poolCount;

        $.pools[poolId] = Pool({
            stTokenAddress: stToken,
            rewardRate: rewardRate,
            lockBlocks: lockBlocks,
            startBlock: startBlock,
            endBlock: endBlock,
            lastRewardBlock: block.number > startBlock ? block.number : startBlock,
            accPandaCoinPerST: 0,
            stTokenAmount: 0,
            exists: true,
            paused: false
        });

        $.poolCount = poolId + 1;

        emit CreatePool(poolId, stToken, rewardRate, lockBlocks, startBlock, endBlock);
    }

    /// @notice 更新池子奖励速率（先结算当前未分配奖励）
    function setRewardRate(uint256 poolId, uint256 newRate) external onlyRole(OPERATOR_ROLE) {
        Pool storage pool = _s().pools[poolId];
        require(pool.exists, "pool not found");
        _updatePool(poolId);
        pool.rewardRate = newRate;
        emit SetRewardRate(poolId, newRate);
    }

    /// @notice 更新池子锁定期
    function setLockBlocks(uint256 poolId, uint256 newLockBlocks) external onlyRole(OPERATOR_ROLE) {
        Pool storage pool = _s().pools[poolId];
        require(pool.exists, "pool not found");
        pool.lockBlocks = newLockBlocks;
        emit SetLockBlocks(poolId, newLockBlocks);
    }

    /// @notice 更新池子起止区块（先结算当前未分配奖励）
    function setPoolBlocks(uint256 poolId, uint256 startBlock, uint256 endBlock) external onlyRole(OPERATOR_ROLE) {
        Pool storage pool = _s().pools[poolId];
        require(pool.exists, "pool not found");
        require(startBlock < endBlock, "startBlock must be before endBlock");
        _updatePool(poolId);
        pool.startBlock = startBlock;
        pool.endBlock = endBlock;
        emit SetPoolBlocks(poolId, startBlock, endBlock);
    }

    /// @notice 暂停指定池子的 stake/unstake（不影响 withdraw 和 claim）
    function pausePool(uint256 poolId) external onlyRole(OPERATOR_ROLE) {
        Pool storage pool = _s().pools[poolId];
        require(pool.exists, "pool not found");
        pool.paused = true;
        emit PoolPaused(poolId);
    }

    /// @notice 恢复指定池子的 stake/unstake
    function unpausePool(uint256 poolId) external onlyRole(OPERATOR_ROLE) {
        Pool storage pool = _s().pools[poolId];
        require(pool.exists, "pool not found");
        pool.paused = false;
        emit PoolUnpaused(poolId);
    }

    // ============================
    //       全局暂停 (ADMIN)
    // ============================

    /// @notice 全局暂停，禁止所有状态变更操作
    function globalPause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _s().globalPaused = true;
        _pause(); // 联动 PausableUpgradeable，触发 whenNotPaused 修饰器
        emit GlobalPaused();
    }

    /// @notice 全局恢复
    function globalUnpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _s().globalPaused = false;
        _unpause(); // 联动 PausableUpgradeable，解除 whenNotPaused 限制
        emit GlobalUnpaused();
    }

    // ============================
    //      内部：奖励结算
    // ============================

    /// @notice 更新池子的累计奖励（在每次操作前调用）
    function _updatePool(uint256 poolId) internal {
        StakeStorage storage $ = _s();
        Pool storage pool = $.pools[poolId];

        if (pool.stTokenAmount == 0) {
            pool.lastRewardBlock = _effectiveCurrentBlock(pool);
            return;
        }

        uint256 effectiveCurrent = _effectiveCurrentBlock(pool);
        if (effectiveCurrent <= pool.lastRewardBlock) return;

        uint256 elapsedBlocks = effectiveCurrent - pool.lastRewardBlock;
        // accPandaCoinPerST += elapsedBlocks * rewardRate（每区块每质押代币的奖励）
        pool.accPandaCoinPerST += elapsedBlocks * pool.rewardRate;
        pool.lastRewardBlock = effectiveCurrent;
    }

    /// @notice 更新用户在指定池子的待领取奖励（在每次操作前调用）
    function _updateUser(uint256 poolId, address userAddr) internal {
        StakeStorage storage $ = _s();
        Pool storage pool = $.pools[poolId];
        User storage user = $.users[poolId][userAddr];

        // pending = stAmount * accPerST / 1e18 - finished + pending
        // accPerST 和 stAmount 均为 18 位精度，乘积需 /1e18 归一化
        uint256 gross = user.stAmount * pool.accPandaCoinPerST / 1e18;
        user.pendingPandaCoin = gross - user.finishedPandaCoin + user.pendingPandaCoin;
        user.finishedPandaCoin = gross;
    }

    /// @notice 当前有效区块号（不超过 endBlock，防止结束后继续累积）
    function _effectiveCurrentBlock(Pool storage pool) internal view returns (uint256) {
        uint256 current = block.number;
        return current > pool.endBlock ? pool.endBlock : current;
    }

    // ============================
    //          质押
    // ============================

    /// @notice 质押 ERC-20 代币
    /// @param poolId 池子 ID
    /// @param amount 质押数量
    function stake(uint256 poolId, uint256 amount) external whenNotPaused {
        _stake(poolId, amount, false);
    }

    /// @notice 质押 ETH（仅 poolId=0 且 stTokenAddress=address(0) 的池子）
    function stakeETH() external payable whenNotPaused {
        _stake(0, msg.value, true);
    }

    function _stake(uint256 poolId, uint256 amount, bool isETH) internal {
        require(amount > 0, "amount must be > 0");

        StakeStorage storage $ = _s();
        Pool storage pool = $.pools[poolId];
        require(pool.exists, "pool not found");
        require(!$.globalPaused && !pool.paused, "staking paused");
        require(block.number >= pool.startBlock, "staking not started");
        require(block.number < pool.endBlock, "staking ended");

        if (isETH) {
            require(poolId == 0, "ETH stake only for poolId=0");
            require(pool.stTokenAddress == address(0), "pool does not accept ETH");
        } else {
            require(pool.stTokenAddress != address(0), "use stakeETH() for ETH pool");
            // 从用户转入质押代币
            require(
                IERC20(pool.stTokenAddress).transferFrom(msg.sender, address(this), amount),
                "transferFrom failed"
            );
        }

        // 先结算奖励再变更质押量
        _updatePool(poolId);
        _updateUser(poolId, msg.sender);

        User storage user = $.users[poolId][msg.sender];
        user.stAmount += amount;
        pool.stTokenAmount += amount;

        // 质押后重新对齐 finished 基准
        user.finishedPandaCoin = user.stAmount * pool.accPandaCoinPerST / 1e18;

        emit Stake(msg.sender, poolId, amount);
    }

    // ============================
    //         解质押（两阶段）
    // ============================

    /// @notice 提交解质押请求，锁定期满后可调用 withdraw() 提现
    /// @param poolId 池子 ID
    /// @param amount 解质押数量
    function unstake(uint256 poolId, uint256 amount) external whenNotPaused {
        require(amount > 0, "amount must be > 0");

        StakeStorage storage $ = _s();
        Pool storage pool = $.pools[poolId];
        require(pool.exists, "pool not found");
        require(!$.globalPaused && !pool.paused, "unstaking paused");

        _updatePool(poolId);
        _updateUser(poolId, msg.sender);

        User storage user = $.users[poolId][msg.sender];
        require(user.stAmount >= amount, "insufficient stake");

        // 创建解质押请求
        uint256 unlockBlock = block.number + pool.lockBlocks;
        user.requests.push(UnstakeRequest({amount: amount, unlockBlock: unlockBlock}));

        user.stAmount -= amount;
        pool.stTokenAmount -= amount;

        // 重新对齐 finished 基准
        user.finishedPandaCoin = user.stAmount * pool.accPandaCoinPerST / 1e18;

        emit RequestUnstake(msg.sender, poolId, amount, unlockBlock);
    }

    // ============================
    //          提现
    // ============================

    /// @notice 提取所有已过锁定期、未处理的解质押请求中的本金
    /// @param poolId 池子 ID
    function withdraw(uint256 poolId) external whenNotPaused {
        StakeStorage storage $ = _s();
        Pool storage pool = $.pools[poolId];
        require(pool.exists, "pool not found");

        User storage user = $.users[poolId][msg.sender];
        uint256 total = _processMatureRequests(user);

        require(total > 0, "no matured unstake requests");

        emit Withdraw(msg.sender, poolId, total);

        // 转账质押代币
        if (pool.stTokenAddress == address(0)) {
            // ETH 池：直接转账 ETH（用 call 避免 2300 gas 限制）
            (bool ok, ) = payable(msg.sender).call{value: total}("");
            require(ok, "ETH transfer failed");
        } else {
            require(IERC20(pool.stTokenAddress).transfer(msg.sender, total), "transfer failed");
        }
    }

    /// @notice 扫描用户解质押请求队列，汇总所有已成熟的请求金额
    function _processMatureRequests(User storage user) internal returns (uint256 total) {
        uint256 len = user.requests.length;
        uint256 idx = user.firstRequestIndex;

        // 从第一个未处理请求开始，收集所有已成熟的请求（FIFO 顺序）
        for (uint256 i = idx; i < len; i++) {
            if (user.requests[i].unlockBlock <= block.number) {
                total += user.requests[i].amount;
                idx = i + 1;
            } else {
                // 后续请求的 unlockBlock 更大，不会已成熟
                break;
            }
        }

        if (total > 0) {
            user.firstRequestIndex = idx;
            // 全部处理完则重置数组节省 gas
            if (idx == len) {
                delete user.requests;
                user.firstRequestIndex = 0;
            }
        }
    }

    // ============================
    //         领取奖励
    // ============================

    /// @notice 领取待结算的 PandaCoin 奖励（mint 到用户地址）
    /// @param poolId 池子 ID
    function claim(uint256 poolId) external whenNotPaused {
        StakeStorage storage $ = _s();
        Pool storage pool = $.pools[poolId];
        require(pool.exists, "pool not found");

        _updatePool(poolId);
        _updateUser(poolId, msg.sender);

        User storage user = $.users[poolId][msg.sender];
        uint256 reward = user.pendingPandaCoin;
        require(reward > 0, "no pending reward");

        user.pendingPandaCoin = 0;
        user.finishedPandaCoin = user.stAmount * pool.accPandaCoinPerST / 1e18;

        $.pandaCoin.mint(msg.sender, reward);

        emit Claim(msg.sender, poolId, reward);
    }

    // ============================
    //          查询函数
    // ============================

    /// @notice 查询用户当前可领取的 PandaCoin 奖励
    function pendingReward(uint256 poolId, address userAddr) public view returns (uint256) {
        StakeStorage storage $ = _s();
        Pool storage pool = $.pools[poolId];
        User storage user = $.users[poolId][userAddr];

        if (user.stAmount == 0) {
            return user.pendingPandaCoin;
        }

        // 模拟当前区块的奖励累积
        uint256 effectiveCurrent = block.number > pool.endBlock ? pool.endBlock : block.number;
        uint256 _accPerST = pool.accPandaCoinPerST;
        if (pool.stTokenAmount > 0 && effectiveCurrent > pool.lastRewardBlock) {
            _accPerST += (effectiveCurrent - pool.lastRewardBlock) * pool.rewardRate;
        }

        return user.stAmount * _accPerST / 1e18 - user.finishedPandaCoin + user.pendingPandaCoin;
    }

    /// @notice 查询用户当前质押余额
    function stakingBalance(uint256 poolId, address userAddr) public view returns (uint256) {
        return _s().users[poolId][userAddr].stAmount;
    }

    /// @notice 查询用户锁定中和可提取的质押代币数量
    /// @return locked 锁定中的数量
    /// @return withdrawable 已解锁可提取的数量
    function withdrawAmount(uint256 poolId, address userAddr) public view returns (uint256 locked, uint256 withdrawable) {
        User storage user = _s().users[poolId][userAddr];
        uint256 len = user.requests.length;

        for (uint256 i = user.firstRequestIndex; i < len; i++) {
            if (user.requests[i].unlockBlock <= block.number) {
                withdrawable += user.requests[i].amount;
            } else {
                locked += user.requests[i].amount;
            }
        }
    }

    /// @notice 返回池子总数
    function poolLength() public view returns (uint256) {
        return _s().poolCount;
    }

    /// @notice 返回池子完整信息
    function getPool(uint256 poolId) public view returns (Pool memory) {
        return _s().pools[poolId];
    }

    /// @notice 获取 PandaCoin 代币地址
    function pandaCoin() public view returns (IPandaCoinMint) {
        return _s().pandaCoin;
    }

    // ============================
    //            UUPS
    // ============================

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(UPGRADE_ROLE) {}

    // ============================
    //        receive ETH
    // ============================

    // 仅在 poolId=0 的 ETH 池已创建时可接收 ETH
    receive() external payable {
        require(_s().pools[0].exists, "ETH pool not created yet");
    }
}