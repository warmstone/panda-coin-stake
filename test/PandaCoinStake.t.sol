// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {PandaCoin} from "../src/PandaCoin.sol";
import {PandaCoinStake, IPandaCoinMint} from "../src/PandaCoinStake.sol";

contract PandaCoinStakeTest is Test {
    PandaCoin public pandaCoin;
    PandaCoinStake public stake;

    address public alice = address(0x1000);
    address public bob = address(0x2000);
    address public operator = address(0x3000);

    uint256 constant INIT_SUPPLY = 1_000_000 ether;
    uint256 constant REWARD_RATE = 0.01 ether;
    uint256 constant LOCK_BLOCKS = 100;

    function setUp() public virtual {
        pandaCoin = new PandaCoin(INIT_SUPPLY);

        // 通过 UUPS 代理部署质押合约
        PandaCoinStake impl = new PandaCoinStake();
        ERC1967Proxy proxy = new ERC1967Proxy(
            address(impl), abi.encodeCall(PandaCoinStake.initialize, IPandaCoinMint(address(pandaCoin)))
        );
        stake = PandaCoinStake(payable(address(proxy)));

        // 质押合约（代理地址）获得 mint 权限
        pandaCoin.transferOwnership(address(stake));

        // 给 alice 和 bob 转币
        pandaCoin.transfer(alice, 1000 ether);
        pandaCoin.transfer(bob, 1000 ether);

        // 授权 operator
        stake.grantRole(stake.OPERATOR_ROLE(), operator);
        vm.startPrank(operator);

        // 创建 pool 0 (ETH) 和 pool 1 (ERC20)
        stake.createPool(address(0), REWARD_RATE, LOCK_BLOCKS, block.number, block.number + 10000);
        stake.createPool(address(pandaCoin), REWARD_RATE, LOCK_BLOCKS, block.number, block.number + 10000);
    }
}

contract PoolManagementTest is PandaCoinStakeTest {
    function test_CreatePool_ETH() public {
        PandaCoinStake.Pool memory pool = stake.getPool(0);
        assertEq(pool.stTokenAddress, address(0));
        assertEq(pool.rewardRate, REWARD_RATE);
        assertEq(pool.lockBlocks, LOCK_BLOCKS);
        assertTrue(pool.exists);
    }

    function test_CreatePool_ERC20() public {
        PandaCoinStake.Pool memory pool = stake.getPool(1);
        assertEq(pool.stTokenAddress, address(pandaCoin));
        assertEq(pool.rewardRate, REWARD_RATE);
        assertEq(pool.lockBlocks, LOCK_BLOCKS);
        assertTrue(pool.exists);
    }

    function test_CreatePool_NewPool() public {
        stake.createPool(address(pandaCoin), REWARD_RATE * 2, LOCK_BLOCKS * 2, block.number, block.number + 20000);

        PandaCoinStake.Pool memory pool = stake.getPool(2);
        assertEq(pool.stTokenAddress, address(pandaCoin));
        assertEq(pool.rewardRate, REWARD_RATE * 2);
        assertTrue(pool.exists);
        assertEq(stake.poolLength(), 3);
    }

    function test_CreatePool_RevertIfNotOperator() public {
        vm.stopPrank();
        vm.prank(alice);
        vm.expectRevert();
        stake.createPool(address(pandaCoin), REWARD_RATE, LOCK_BLOCKS, block.number, block.number + 10000);
    }

    function test_CreatePool_RevertEndBlockBeforeStart() public {
        vm.expectRevert("startBlock must be before endBlock");
        stake.createPool(address(pandaCoin), REWARD_RATE, LOCK_BLOCKS, 100, 50);
    }

    function test_CreatePool_RevertETHNotPool0() public {
        vm.expectRevert("ETH pool only allowed for poolId=0");
        stake.createPool(address(0), REWARD_RATE, LOCK_BLOCKS, block.number, block.number + 10000);
    }
}

contract StakeTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        vm.stopPrank();
    }

    function test_Stake() public {
        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        stake.stake(1, 100 ether);

        assertEq(stake.stakingBalance(1, alice), 100 ether);

        PandaCoinStake.Pool memory pool = stake.getPool(1);
        assertEq(pool.stTokenAmount, 100 ether);
    }

    function test_Stake_RevertIfNoApprove() public {
        vm.prank(alice);
        vm.expectRevert();
        stake.stake(1, 100 ether);
    }

    function test_Stake_RevertIfPaused() public {
        vm.startPrank(operator);
        stake.pausePool(1);
        vm.stopPrank();

        vm.prank(alice);
        vm.expectRevert();
        stake.stake(1, 100 ether);
    }
}

contract UnstakeTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        vm.stopPrank();

        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        stake.stake(1, 100 ether);
    }

    function test_Unstake_CreatesRequest() public {
        vm.prank(alice);
        stake.unstake(1, 50 ether);

        assertEq(stake.stakingBalance(1, alice), 50 ether);

        (uint256 locked, uint256 withdrawable) = stake.withdrawAmount(1, alice);
        assertEq(locked, 50 ether);
        assertEq(withdrawable, 0);
    }

    function test_Unstake_RevertExceedsBalance() public {
        vm.prank(alice);
        vm.expectRevert("insufficient stake");
        stake.unstake(1, 200 ether);
    }
}

contract WithdrawTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        vm.stopPrank();

        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        stake.stake(1, 100 ether);
        vm.prank(alice);
        stake.unstake(1, 50 ether);
    }

    function test_Withdraw_RevertBeforeUnlock() public {
        vm.prank(alice);
        vm.expectRevert("no matured unstake requests");
        stake.withdraw(1);
    }

    function test_Withdraw_AfterUnlock() public {
        vm.roll(block.number + LOCK_BLOCKS + 1);

        uint256 balanceBefore = pandaCoin.balanceOf(alice);
        vm.prank(alice);
        stake.withdraw(1);

        assertEq(pandaCoin.balanceOf(alice), balanceBefore + 50 ether);
    }
}

contract RewardTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        vm.stopPrank();

        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        stake.stake(1, 100 ether);
    }

    function test_PendingReward_Accumulates() public {
        vm.roll(block.number + 10);

        uint256 expected = 100 ether * 10 * REWARD_RATE / 1 ether;
        uint256 actual = stake.pendingReward(1, alice);
        assertApproxEqRel(actual, expected, 1e16);
    }

    function test_Claim() public {
        vm.roll(block.number + 10);

        uint256 totalSupplyBefore = pandaCoin.totalSupply();

        vm.prank(alice);
        stake.claim(1);

        uint256 expected = 100 ether * 10 * REWARD_RATE / 1 ether;
        // Alice 质押了 100 ether，余额只剩 900 ether，claim 后 = 900 + reward
        assertApproxEqRel(pandaCoin.balanceOf(alice), 900 ether + expected, 1e16);
        assertGt(pandaCoin.totalSupply(), totalSupplyBefore);
    }
}

contract PauseTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        vm.stopPrank();
    }

    function test_GlobalPause_BlocksStake() public {
        stake.globalPause();

        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        vm.expectRevert();
        stake.stake(1, 100 ether);
    }

    function test_GlobalUnpause_RestoresStake() public {
        stake.globalPause();
        stake.globalUnpause();

        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        stake.stake(1, 100 ether);

        assertEq(stake.stakingBalance(1, alice), 100 ether);
    }
}

contract StakeETHTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        vm.stopPrank();
    }

    function test_StakeETH() public {
        hoax(alice, 1 ether);
        stake.stakeETH{value: 1 ether}();

        assertEq(stake.stakingBalance(0, alice), 1 ether);

        PandaCoinStake.Pool memory pool = stake.getPool(0);
        assertEq(pool.stTokenAmount, 1 ether);
    }

    function test_StakeETH_RevertIfZeroAmount() public {
        hoax(alice, 0);
        vm.expectRevert("amount must be > 0");
        stake.stakeETH{value: 0}();
    }

    function test_Stake_RevertIfUseStakeOnETHPool() public {
        vm.prank(alice);
        vm.expectRevert("use stakeETH() for ETH pool");
        stake.stake(0, 1 ether);
    }
}

contract UnstakeRequestCapTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        vm.stopPrank();

        vm.prank(alice);
        pandaCoin.approve(address(stake), 1000 ether);
        vm.prank(alice);
        stake.stake(1, 1000 ether);
    }

    function test_Unstake_RevertIfTooManyRequests() public {
        uint256 max = stake.MAX_UNSTAKE_REQUESTS();
        for (uint256 i = 0; i < max; i++) {
            vm.prank(alice);
            stake.unstake(1, 1 ether);
        }

        vm.prank(alice);
        vm.expectRevert("too many unstake requests");
        stake.unstake(1, 1 ether);
    }
}

contract SetPoolBlocksTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        vm.stopPrank();

        // Pool 1 is ERC20 (pandaCoin). Add a staker to make it active.
        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        stake.stake(1, 100 ether);
    }

    function test_SetPoolBlocks_RevertStartBlockFutureForActivePool() public {
        vm.startPrank(operator);
        vm.expectRevert("cannot push startBlock to future for active pool");
        stake.setPoolBlocks(1, block.number + 100, block.number + 200);
        vm.stopPrank();
    }

    function test_SetPoolBlocks_StartBlockCurrentForActivePool() public {
        vm.startPrank(operator);
        stake.setPoolBlocks(1, block.number, block.number + 200);
        vm.stopPrank();
    }

    function test_SetPoolBlocks_StartBlockFutureForEmptyPool() public {
        // Pool 0 (ETH) has no stakers (stTokenAmount == 0), so startBlock can be set to future
        vm.startPrank(operator);
        stake.setPoolBlocks(0, block.number + 100, block.number + 200);
        vm.stopPrank();
    }
}
