# PandaCoinStake Frontend Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a multi-page staking dApp with user staking interface and admin panel for PandaCoinStake contract.

**Architecture:** Next.js App Router with sidebar layout, ethers.js v6 for contract interaction via React Context, shadcn/ui components on Tailwind CSS, dark DeFi theme.

**Tech Stack:** Next.js 14+ (App Router), TypeScript, ethers.js v6, Tailwind CSS, shadcn/ui, React Context + useReducer

**Design Spec:** `docs/superpowers/specs/2026-05-27-pandacoin-stake-frontend-design.md`

---

### Task 1: Project Scaffolding

**Files:**
- Create: `panda-stake-frontend/` (entire Next.js project)
- Modify: `panda-stake-frontend/tailwind.config.ts`
- Modify: `panda-stake-frontend/src/app/globals.css`

- [ ] **Step 1: Create Next.js project**

```bash
cd /home/warms/workspace/stake-contract
npx create-next-app@latest panda-stake-frontend --typescript --tailwind --eslint --app --src-dir --no-import-alias --use-npm
cd panda-stake-frontend
```

- [ ] **Step 2: Install dependencies**

```bash
npm install ethers@6
npx shadcn@latest init -d --style=default --base-color=slate --css-variables
npx shadcn@latest add button card input tabs dialog toast table badge separator tooltip
```

- [ ] **Step 3: Configure dark mode Tailwind**

Read `tailwind.config.ts`, then add `darkMode: 'class'` and configure the dark color palette matching DeFi aesthetic.

Edit `tailwind.config.ts`:

```ts
import type { Config } from "tailwindcss";

const config: Config = {
  darkMode: "class",
  content: [
    "./src/pages/**/*.{js,ts,jsx,tsx,mdx}",
    "./src/components/**/*.{js,ts,jsx,tsx,mdx}",
    "./src/app/**/*.{js,ts,jsx,tsx,mdx}",
  ],
  theme: {
    extend: {
      colors: {
        background: "hsl(224 10% 10%)",
        foreground: "hsl(210 40% 98%)",
        card: "hsl(224 10% 14%)",
        "card-hover": "hsl(224 10% 18%)",
        border: "hsl(224 10% 20%)",
        accent: "hsl(217 91% 60%)",
        "accent-foreground": "hsl(210 40% 98%)",
        muted: "hsl(224 10% 40%)",
        "muted-foreground": "hsl(224 10% 60%)",
        destructive: "hsl(0 62% 50%)",
        success: "hsl(142 71% 40%)",
      },
    },
  },
  plugins: [],
};
export default config;
```

- [ ] **Step 4: Write dark DeFi global CSS**

Write `src/app/globals.css`:

```css
@tailwind base;
@tailwind components;
@tailwind utilities;

@layer base {
  :root {
    --background: 224 10% 10%;
    --foreground: 210 40% 98%;
    --card: 224 10% 14%;
    --card-foreground: 210 40% 98%;
    --popover: 224 10% 14%;
    --popover-foreground: 210 40% 98%;
    --primary: 217 91% 60%;
    --primary-foreground: 210 40% 98%;
    --secondary: 224 10% 18%;
    --secondary-foreground: 210 40% 98%;
    --muted: 224 10% 18%;
    --muted-foreground: 224 10% 60%;
    --accent: 217 91% 60%;
    --accent-foreground: 210 40% 98%;
    --destructive: 0 62% 50%;
    --destructive-foreground: 210 40% 98%;
    --border: 224 10% 20%;
    --input: 224 10% 20%;
    --ring: 217 91% 60%;
    --radius: 0.5rem;
    --success: 142 71% 40%;
    --warning: 38 92% 50%;
  }

  * {
    @apply border-border;
  }

  body {
    @apply bg-background text-foreground;
    font-feature-settings: "rlig" 1, "calt" 1;
  }
}
```

- [ ] **Step 5: Verify project builds**

```bash
npm run build
```

Expected: Successful build with Next.js output.

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "feat: scaffold Next.js project with ethers.js, shadcn/ui, dark DeFi theme"
```

---

### Task 2: Types, ABI, and Chain Configuration

**Files:**
- Create: `panda-stake-frontend/src/types/pool.ts`
- Create: `panda-stake-frontend/src/contracts/abi.ts`
- Create: `panda-stake-frontend/src/contracts/addresses.ts`
- Create: `panda-stake-frontend/src/lib/chains.ts`

- [ ] **Step 1: Write TypeScript types for Pool and UserState**

Write `src/types/pool.ts`:

```ts
export interface PoolData {
  poolId: number;
  stTokenAddress: string;
  rewardRate: bigint;
  lockBlocks: bigint;
  startBlock: bigint;
  endBlock: bigint;
  lastRewardBlock: bigint;
  accPandaCoinPerST: bigint;
  stTokenAmount: bigint;
  exists: boolean;
  paused: boolean;
}

export interface UserStakeState {
  stakedBalance: bigint;
  pendingReward: bigint;
  lockedAmount: bigint;
  withdrawableAmount: bigint;
}

export interface PoolMeta {
  poolId: number;
  tokenSymbol: string;
  tokenDecimals: number;
}

export type PoolStatus = "upcoming" | "active" | "ended" | "paused";
```

- [ ] **Step 2: Copy and export contract ABIs**

Write `src/contracts/abi.ts`:

```ts
export const PandaCoinStakeABI = [
  "function poolLength() view returns (uint256)",
  "function getPool(uint256 poolId) view returns (tuple(address stTokenAddress, uint256 rewardRate, uint256 lockBlocks, uint256 startBlock, uint256 endBlock, uint256 lastRewardBlock, uint256 accPandaCoinPerST, uint256 stTokenAmount, bool exists, bool paused))",
  "function stakingBalance(uint256 poolId, address userAddr) view returns (uint256)",
  "function pendingReward(uint256 poolId, address userAddr) view returns (uint256)",
  "function withdrawAmount(uint256 poolId, address userAddr) view returns (uint256 locked, uint256 withdrawable)",
  "function pandaCoin() view returns (address)",
  "function OPERATOR_ROLE() view returns (bytes32)",
  "function hasRole(bytes32 role, address account) view returns (bool)",
  "function paused() view returns (bool)",
  "function stake(uint256 poolId, uint256 amount)",
  "function stakeETH() payable",
  "function unstake(uint256 poolId, uint256 amount)",
  "function withdraw(uint256 poolId)",
  "function claim(uint256 poolId)",
  "function createPool(address stToken, uint256 rewardRate, uint256 lockBlocks, uint256 startBlock, uint256 endBlock)",
  "function setRewardRate(uint256 poolId, uint256 newRate)",
  "function setLockBlocks(uint256 poolId, uint256 newLockBlocks)",
  "function setPoolBlocks(uint256 poolId, uint256 startBlock, uint256 endBlock)",
  "function pausePool(uint256 poolId)",
  "function unpausePool(uint256 poolId)",
  "function globalPause()",
  "function globalUnpause()",
  "event CreatePool(uint256 indexed poolId, address indexed stToken, uint256 rewardRate, uint256 lockBlocks, uint256 startBlock, uint256 endBlock)",
  "event Stake(address indexed user, uint256 indexed poolId, uint256 amount)",
  "event RequestUnstake(address indexed user, uint256 indexed poolId, uint256 amount, uint256 unlockBlock)",
  "event Withdraw(address indexed user, uint256 indexed poolId, uint256 amount)",
  "event Claim(address indexed user, uint256 indexed poolId, uint256 reward)",
  "event SetRewardRate(uint256 indexed poolId, uint256 newRate)",
  "event SetLockBlocks(uint256 indexed poolId, uint256 newLockBlocks)",
  "event SetPoolBlocks(uint256 indexed poolId, uint256 startBlock, uint256 endBlock)",
  "event PoolPaused(uint256 indexed poolId)",
  "event PoolUnpaused(uint256 indexed poolId)",
  "event GlobalPaused()",
  "event GlobalUnpaused()",
] as const;

export const ERC20ABI = [
  "function symbol() view returns (string)",
  "function decimals() view returns (uint8)",
  "function balanceOf(address) view returns (uint256)",
  "function allowance(address owner, address spender) view returns (uint256)",
  "function approve(address spender, uint256 amount) returns (bool)",
] as const;

export const PandaCoinABI = [
  "function balanceOf(address) view returns (uint256)",
  "function symbol() view returns (string)",
  "function decimals() view returns (uint8)",
] as const;
```

- [ ] **Step 3: Write chain configuration**

Write `src/lib/chains.ts`:

```ts
export interface ChainConfig {
  id: number;
  name: string;
  rpcUrl: string;
  blockExplorerUrl?: string;
  currency: string;
}

export const SUPPORTED_CHAINS: ChainConfig[] = [
  {
    id: 11155111,
    name: "Sepolia",
    rpcUrl: "https://rpc.sepolia.org",
    blockExplorerUrl: "https://sepolia.etherscan.io",
    currency: "SepoliaETH",
  },
  {
    id: 1,
    name: "Ethereum Mainnet",
    rpcUrl: "https://eth.llamarpc.com",
    blockExplorerUrl: "https://etherscan.io",
    currency: "ETH",
  },
];
```

- [ ] **Step 4: Write contract addresses mapping**

Write `src/contracts/addresses.ts`:

```ts
import { SUPPORTED_CHAINS } from "@/lib/chains";

export const CONTRACT_ADDRESSES: Record<number, {
  pandaCoin: string;
  pandaCoinStake: string;
}> = {
  [SUPPORTED_CHAINS[0].id]: {
    pandaCoin: "0x0000000000000000000000000000000000000000",
    pandaCoinStake: "0x0000000000000000000000000000000000000000",
  },
  [SUPPORTED_CHAINS[1].id]: {
    pandaCoin: "0x0000000000000000000000000000000000000000",
    pandaCoinStake: "0x0000000000000000000000000000000000000000",
  },
};
```

- [ ] **Step 5: Verify TypeScript compiles**

```bash
npx tsc --noEmit
```

Expected: No type errors.

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "feat: add types, ABIs, chain config, and contract addresses"
```

---

### Task 3: Wallet Context

**Files:**
- Create: `panda-stake-frontend/src/lib/wallet-context.tsx`

- [ ] **Step 1: Write WalletProvider with ethers.js**

Write `src/lib/wallet-context.tsx`:

```tsx
"use client";

import React, { createContext, useContext, useReducer, useCallback, useEffect, type ReactNode } from "react";
import { ethers } from "ethers";
import { SUPPORTED_CHAINS, type ChainConfig } from "@/lib/chains";
import { CONTRACT_ADDRESSES } from "@/contracts/addresses";

interface WalletState {
  address: string | null;
  chainId: number | null;
  provider: ethers.BrowserProvider | null;
  signer: ethers.Signer | null;
  isConnecting: boolean;
  isCorrectChain: boolean;
}

type WalletAction =
  | { type: "CONNECTING" }
  | { type: "CONNECTED"; address: string; chainId: number; provider: ethers.BrowserProvider; signer: ethers.Signer }
  | { type: "CHAIN_CHANGED"; chainId: number; provider: ethers.BrowserProvider; signer: ethers.Signer }
  | { type: "ACCOUNTS_CHANGED"; address: string | null }
  | { type: "DISCONNECTED" };

function walletReducer(state: WalletState, action: WalletAction): WalletState {
  switch (action.type) {
    case "CONNECTING":
      return { ...state, isConnecting: true };
    case "CONNECTED":
      return {
        ...state,
        isConnecting: false,
        address: action.address,
        chainId: action.chainId,
        provider: action.provider,
        signer: action.signer,
        isCorrectChain: SUPPORTED_CHAINS.some((c) => c.id === action.chainId),
      };
    case "CHAIN_CHANGED":
      return {
        ...state,
        chainId: action.chainId,
        provider: action.provider,
        signer: action.signer,
        isCorrectChain: SUPPORTED_CHAINS.some((c) => c.id === action.chainId),
      };
    case "ACCOUNTS_CHANGED":
      if (!action.address) {
        return { ...state, address: null, signer: null };
      }
      return { ...state, address: action.address };
    case "DISCONNECTED":
      return {
        address: null,
        chainId: null,
        provider: null,
        signer: null,
        isConnecting: false,
        isCorrectChain: false,
      };
    default:
      return state;
  }
}

const initialState: WalletState = {
  address: null,
  chainId: null,
  provider: null,
  signer: null,
  isConnecting: false,
  isCorrectChain: false,
};

interface WalletContextValue {
  state: WalletState;
  connect: () => Promise<void>;
  disconnect: () => void;
  switchChain: (chainId: number) => Promise<void>;
  getStakeContract: () => ethers.Contract | null;
  getPandaCoinContract: () => ethers.Contract | null;
  getTokenContract: (tokenAddress: string) => ethers.Contract | null;
}

const WalletContext = createContext<WalletContextValue | null>(null);

export function WalletProvider({ children }: { children: ReactNode }) {
  const [state, dispatch] = useReducer(walletReducer, initialState);

  const connect = useCallback(async () => {
    if (typeof window === "undefined" || !window.ethereum) {
      alert("请安装 MetaMask 或其他以太坊钱包");
      return;
    }
    dispatch({ type: "CONNECTING" });
    try {
      const provider = new ethers.BrowserProvider(window.ethereum);
      const accounts = await provider.send("eth_requestAccounts", []);
      const network = await provider.getNetwork();
      const signer = await provider.getSigner();
      dispatch({
        type: "CONNECTED",
        address: accounts[0],
        chainId: Number(network.chainId),
        provider,
        signer,
      });
    } catch (err) {
      console.error("Wallet connection failed:", err);
      dispatch({ type: "DISCONNECTED" });
    }
  }, []);

  const disconnect = useCallback(() => {
    dispatch({ type: "DISCONNECTED" });
  }, []);

  const switchChain = useCallback(async (chainId: number) => {
    if (!window.ethereum) return;
    const chain = SUPPORTED_CHAINS.find((c) => c.id === chainId);
    if (!chain) return;
    try {
      await window.ethereum.request({
        method: "wallet_switchEthereumChain",
        params: [{ chainId: "0x" + chainId.toString(16) }],
      });
    } catch (err: any) {
      if (err.code === 4902) {
        await window.ethereum.request({
          method: "wallet_addEthereumChain",
          params: [{
            chainId: "0x" + chainId.toString(16),
            chainName: chain.name,
            rpcUrls: [chain.rpcUrl],
            nativeCurrency: { name: chain.currency, symbol: chain.currency, decimals: 18 },
          }],
        });
      }
    }
  }, []);

  const getStakeContract = useCallback(() => {
    if (!state.signer || state.chainId === null) return null;
    const addr = CONTRACT_ADDRESSES[state.chainId]?.pandaCoinStake;
    if (!addr) return null;
    return new ethers.Contract(addr, PandaCoinStakeABI, state.signer);
  }, [state.signer, state.chainId]);

  const getPandaCoinContract = useCallback(() => {
    if (!state.signer || state.chainId === null) return null;
    const addr = CONTRACT_ADDRESSES[state.chainId]?.pandaCoin;
    if (!addr) return null;
    return new ethers.Contract(addr, PandaCoinABI, state.signer);
  }, [state.signer, state.chainId]);

  const getTokenContract = useCallback((tokenAddress: string) => {
    if (!state.signer) return null;
    return new ethers.Contract(tokenAddress, ERC20ABI, state.signer);
  }, [state.signer]);

  useEffect(() => {
    if (typeof window === "undefined" || !window.ethereum) return;

    const handleAccountsChanged = (accounts: string[]) => {
      dispatch({ type: "ACCOUNTS_CHANGED", address: accounts[0] || null });
    };

    const handleChainChanged = async () => {
      const provider = new ethers.BrowserProvider(window.ethereum);
      const network = await provider.getNetwork();
      const signer = await provider.getSigner();
      dispatch({ type: "CHAIN_CHANGED", chainId: Number(network.chainId), provider, signer });
    };

    window.ethereum.on("accountsChanged", handleAccountsChanged);
    window.ethereum.on("chainChanged", handleChainChanged);

    return () => {
      window.ethereum.removeListener("accountsChanged", handleAccountsChanged);
      window.ethereum.removeListener("chainChanged", handleChainChanged);
    };
  }, []);

  return (
    <WalletContext.Provider value={{ state, connect, disconnect, switchChain, getStakeContract, getPandaCoinContract, getTokenContract }}>
      {children}
    </WalletContext.Provider>
  );
}

export function useWallet() {
  const ctx = useContext(WalletContext);
  if (!ctx) throw new Error("useWallet must be used within WalletProvider");
  return ctx;
}

declare global {
  interface Window {
    ethereum?: any;
  }
}
```

Note: Fix the import paths — `PandaCoinStakeABI`, `PandaCoinABI`, `ERC20ABI` need to be imported from `@/contracts/abi`.

Add this import at the top of the file:

```ts
import { PandaCoinStakeABI, PandaCoinABI, ERC20ABI } from "@/contracts/abi";
```

- [ ] **Step 2: Verify TypeScript compiles**

```bash
npx tsc --noEmit
```

Expected: No type errors.

- [ ] **Step 3: Commit**

```bash
git add -A
git commit -m "feat: add wallet context with ethers.js provider/signer management"
```

---

### Task 4: Utility Hooks

**Files:**
- Create: `panda-stake-frontend/src/hooks/use-block-time.ts`
- Create: `panda-stake-frontend/src/hooks/use-token-meta.ts`
- Create: `panda-stake-frontend/src/hooks/use-panda-balance.ts`
- Create: `panda-stake-frontend/src/lib/format.ts`

- [ ] **Step 1: Write formatting utilities**

Write `src/lib/format.ts`:

```ts
import { ethers } from "ethers";

const BLOCK_TIME_SECONDS = 12;

export function formatToken(amount: bigint, decimals: number = 18): string {
  return ethers.formatUnits(amount, decimals);
}

export function parseToken(amount: string, decimals: number = 18): bigint {
  return ethers.parseUnits(amount, decimals);
}

export function blocksToTimeEstimate(blocks: bigint): string {
  const totalSeconds = Number(blocks) * BLOCK_TIME_SECONDS;
  if (totalSeconds < 60) return `${totalSeconds}s`;
  if (totalSeconds < 3600) return `${Math.floor(totalSeconds / 60)}m`;
  if (totalSeconds < 86400) return `${Math.floor(totalSeconds / 3600)}h`;
  return `${Math.floor(totalSeconds / 86400)}d`;
}

export function rewardRatePerDay(rewardRate: bigint): string {
  const blocksPerDay = 86400 / BLOCK_TIME_SECONDS;
  const perDay = (Number(rewardRate) * blocksPerDay) / 1e18;
  if (perDay < 0.01) return perDay.toFixed(6);
  if (perDay < 1) return perDay.toFixed(4);
  return perDay.toFixed(2);
}

export function formatAddress(addr: string): string {
  return `${addr.slice(0, 6)}...${addr.slice(-4)}`;
}

export function getPoolStatus(
  currentBlock: bigint,
  startBlock: bigint,
  endBlock: bigint,
  paused: boolean
): "upcoming" | "active" | "ended" | "paused" {
  if (paused) return "paused";
  if (currentBlock < startBlock) return "upcoming";
  if (currentBlock >= endBlock) return "ended";
  return "active";
}
```

- [ ] **Step 2: Write useBlockTime hook**

Write `src/hooks/use-block-time.ts`:

```ts
"use client";

import { useState, useEffect, useCallback } from "react";
import { useWallet } from "@/lib/wallet-context";

export function useBlockTime() {
  const { state } = useWallet();
  const [currentBlock, setCurrentBlock] = useState<bigint>(0n);

  const refresh = useCallback(async () => {
    if (!state.provider) return;
    const blockNum = await state.provider.getBlockNumber();
    setCurrentBlock(BigInt(blockNum));
  }, [state.provider]);

  useEffect(() => {
    refresh();
    const interval = setInterval(refresh, 12_000);
    return () => clearInterval(interval);
  }, [refresh]);

  return { currentBlock, refresh };
}
```

- [ ] **Step 3: Write useTokenMeta hook**

Write `src/hooks/use-token-meta.ts`:

```ts
"use client";

import { useState, useEffect } from "react";
import { ethers } from "ethers";
import { ERC20ABI } from "@/contracts/abi";
import { useWallet } from "@/lib/wallet-context";

interface TokenMeta {
  symbol: string;
  decimals: number;
}

const ETH_META: TokenMeta = { symbol: "ETH", decimals: 18 };

export function useTokenMeta(tokenAddress: string): TokenMeta {
  const { state } = useWallet();
  const [meta, setMeta] = useState<TokenMeta>(ETH_META);

  useEffect(() => {
    if (!tokenAddress || tokenAddress === ethers.ZeroAddress) {
      setMeta(ETH_META);
      return;
    }
    if (!state.provider) return;

    let cancelled = false;
    const contract = new ethers.Contract(tokenAddress, ERC20ABI, state.provider);

    Promise.all([
      contract.symbol(),
      contract.decimals(),
    ]).then(([symbol, decimals]) => {
      if (!cancelled) {
        setMeta({ symbol, decimals: Number(decimals) });
      }
    }).catch(() => {
      if (!cancelled) setMeta({ symbol: "???", decimals: 18 });
    });

    return () => { cancelled = true; };
  }, [tokenAddress, state.provider]);

  return meta;
}
```

- [ ] **Step 4: Write usePandaBalance hook**

Write `src/hooks/use-panda-balance.ts`:

```ts
"use client";

import { useState, useEffect, useCallback } from "react";
import { useWallet } from "@/lib/wallet-context";

export function usePandaBalance() {
  const { state, getPandaCoinContract } = useWallet();
  const [balance, setBalance] = useState<bigint>(0n);
  const [loading, setLoading] = useState(false);

  const refresh = useCallback(async () => {
    if (!state.address) {
      setBalance(0n);
      return;
    }
    const contract = getPandaCoinContract();
    if (!contract) return;
    setLoading(true);
    try {
      const bal = await contract.balanceOf(state.address);
      setBalance(BigInt(bal));
    } catch (err) {
      console.error("Failed to fetch PandaCoin balance:", err);
    } finally {
      setLoading(false);
    }
  }, [state.address, getPandaCoinContract]);

  useEffect(() => {
    refresh();
  }, [refresh]);

  return { balance, loading, refresh };
}
```

- [ ] **Step 5: Verify TypeScript compiles**

```bash
npx tsc --noEmit
```

Expected: No type errors.

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "feat: add utility hooks (blockTime, tokenMeta, pandaBalance) and formatting helpers"
```

---

### Task 5: Pool and User State Hooks

**Files:**
- Create: `panda-stake-frontend/src/hooks/use-pool-list.ts`
- Create: `panda-stake-frontend/src/hooks/use-user-stake.ts`

- [ ] **Step 1: Write usePoolList hook**

Write `src/hooks/use-pool-list.ts`:

```ts
"use client";

import { useState, useEffect, useCallback } from "react";
import { ethers } from "ethers";
import { PandaCoinStakeABI } from "@/contracts/abi";
import { useWallet } from "@/lib/wallet-context";
import type { PoolData } from "@/types/pool";

export function usePoolList() {
  const { state } = useWallet();
  const [pools, setPools] = useState<PoolData[]>([]);
  const [loading, setLoading] = useState(false);

  const refresh = useCallback(async () => {
    if (!state.provider || state.chainId === null) {
      setPools([]);
      return;
    }
    setLoading(true);
    try {
      const stakeAddr = (await import("@/contracts/addresses")).CONTRACT_ADDRESSES[state.chainId]?.pandaCoinStake;
      if (!stakeAddr) {
        setPools([]);
        setLoading(false);
        return;
      }

      const contract = new ethers.Contract(stakeAddr, PandaCoinStakeABI, state.provider);
      const count = await contract.poolLength();
      const n = Number(count);

      const poolDatas: PoolData[] = [];
      for (let i = 0; i < n; i++) {
        const p = await contract.getPool(i);
        poolDatas.push({
          poolId: i,
          stTokenAddress: p.stTokenAddress,
          rewardRate: BigInt(p.rewardRate),
          lockBlocks: BigInt(p.lockBlocks),
          startBlock: BigInt(p.startBlock),
          endBlock: BigInt(p.endBlock),
          lastRewardBlock: BigInt(p.lastRewardBlock),
          accPandaCoinPerST: BigInt(p.accPandaCoinPerST),
          stTokenAmount: BigInt(p.stTokenAmount),
          exists: p.exists,
          paused: p.paused,
        });
      }
      setPools(poolDatas);
    } catch (err) {
      console.error("Failed to fetch pool list:", err);
      setPools([]);
    } finally {
      setLoading(false);
    }
  }, [state.provider, state.chainId]);

  useEffect(() => {
    refresh();
  }, [refresh]);

  return { pools, loading, refresh };
}
```

- [ ] **Step 2: Write useUserStake hook**

Write `src/hooks/use-user-stake.ts`:

```ts
"use client";

import { useState, useEffect, useCallback } from "react";
import { ethers } from "ethers";
import { PandaCoinStakeABI } from "@/contracts/abi";
import { useWallet } from "@/lib/wallet-context";
import { CONTRACT_ADDRESSES } from "@/contracts/addresses";
import type { UserStakeState } from "@/types/pool";

const EMPTY: UserStakeState = {
  stakedBalance: 0n,
  pendingReward: 0n,
  lockedAmount: 0n,
  withdrawableAmount: 0n,
};

export function useUserStake(poolId: number) {
  const { state } = useWallet();
  const [userState, setUserState] = useState<UserStakeState>(EMPTY);
  const [loading, setLoading] = useState(false);

  const refresh = useCallback(async () => {
    if (!state.provider || !state.address || state.chainId === null) {
      setUserState(EMPTY);
      return;
    }
    const stakeAddr = CONTRACT_ADDRESSES[state.chainId]?.pandaCoinStake;
    if (!stakeAddr) {
      setUserState(EMPTY);
      return;
    }
    setLoading(true);
    try {
      const contract = new ethers.Contract(stakeAddr, PandaCoinStakeABI, state.provider);
      const [bal, reward, amts] = await Promise.all([
        contract.stakingBalance(poolId, state.address),
        contract.pendingReward(poolId, state.address),
        contract.withdrawAmount(poolId, state.address),
      ]);
      setUserState({
        stakedBalance: BigInt(bal),
        pendingReward: BigInt(reward),
        lockedAmount: BigInt(amts.locked),
        withdrawableAmount: BigInt(amts.withdrawable),
      });
    } catch (err) {
      console.error("Failed to fetch user stake state:", err);
    } finally {
      setLoading(false);
    }
  }, [state.provider, state.address, state.chainId, poolId]);

  useEffect(() => {
    refresh();
  }, [refresh]);

  return { userState, loading, refresh };
}
```

- [ ] **Step 3: Verify TypeScript compiles**

```bash
npx tsc --noEmit
```

Expected: No type errors.

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "feat: add usePoolList and useUserStake hooks"
```

---

### Task 6: Layout — Sidebar, Header, and Providers

**Files:**
- Create: `panda-stake-frontend/src/components/sidebar.tsx`
- Create: `panda-stake-frontend/src/components/header.tsx`
- Modify: `panda-stake-frontend/src/app/layout.tsx`

- [ ] **Step 1: Write sidebar component**

Write `src/components/sidebar.tsx`:

```tsx
"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { cn } from "@/lib/utils";

const NAV_ITEMS = [
  { href: "/", label: "质押", icon: "🏦" },
  { href: "/admin", label: "管理", icon: "⚙️" },
  { href: "/history", label: "记录", icon: "📜" },
];

export function Sidebar() {
  const pathname = usePathname();

  return (
    <aside className="w-48 border-r border-border bg-card flex-shrink-0 flex flex-col">
      <div className="p-4 border-b border-border">
        <span className="font-bold text-lg text-accent">🐼 Panda Stake</span>
      </div>
      <nav className="flex-1 p-3 space-y-1">
        {NAV_ITEMS.map((item) => {
          const isActive = pathname === item.href;
          return (
            <Link
              key={item.href}
              href={item.href}
              className={cn(
                "flex items-center gap-3 px-3 py-2 rounded-md text-sm transition-colors",
                isActive
                  ? "bg-accent/15 text-accent font-semibold"
                  : "text-muted-foreground hover:text-foreground hover:bg-card-hover"
              )}
            >
              <span>{item.icon}</span>
              <span>{item.label}</span>
            </Link>
          );
        })}
      </nav>
    </aside>
  );
}
```

- [ ] **Step 2: Write header component**

Write `src/components/header.tsx`:

```tsx
"use client";

import { useWallet } from "@/lib/wallet-context";
import { SUPPORTED_CHAINS } from "@/lib/chains";
import { formatAddress } from "@/lib/format";
import { Button } from "@/components/ui/button";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { Badge } from "@/components/ui/badge";

export function Header() {
  const { state, connect, disconnect, switchChain } = useWallet();

  const currentChain = SUPPORTED_CHAINS.find((c) => c.id === state.chainId);

  return (
    <header className="h-14 border-b border-border bg-card flex items-center justify-between px-6 flex-shrink-0">
      <div className="flex items-center gap-3">
        {!state.isCorrectChain && state.address && (
          <Badge variant="destructive" className="text-xs">错误网络</Badge>
        )}
      </div>

      <div className="flex items-center gap-3">
        {state.address && (
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <Button variant="outline" size="sm" className="gap-2">
                <span className="h-2 w-2 rounded-full bg-success" />
                {currentChain?.name ?? "未知网络"}
              </Button>
            </DropdownMenuTrigger>
            <DropdownMenuContent align="end">
              {SUPPORTED_CHAINS.map((chain) => (
                <DropdownMenuItem
                  key={chain.id}
                  onClick={() => switchChain(chain.id)}
                  className={state.chainId === chain.id ? "bg-accent/15" : ""}
                >
                  {chain.name}
                  {state.chainId === chain.id && " ✓"}
                </DropdownMenuItem>
              ))}
            </DropdownMenuContent>
          </DropdownMenu>
        )}

        {state.address ? (
          <Button
            variant="outline"
            size="sm"
            onClick={disconnect}
            className="gap-2"
          >
            <span className="h-2 w-2 rounded-full bg-success" />
            {formatAddress(state.address)}
          </Button>
        ) : (
          <Button size="sm" onClick={connect} disabled={state.isConnecting}>
            {state.isConnecting ? "连接中..." : "连接钱包"}
          </Button>
        )}
      </div>
    </header>
  );
}
```

Note: shadcn/ui doesn't include `DropdownMenu` by default. If not installed, install it:

```bash
npx shadcn@latest add dropdown-menu
```

- [ ] **Step 3: Write root layout with providers**

Read `src/app/layout.tsx`, then replace its contents:

```tsx
import type { Metadata } from "next";
import { Inter } from "next/font/google";
import "./globals.css";
import { WalletProvider } from "@/lib/wallet-context";
import { Sidebar } from "@/components/sidebar";
import { Header } from "@/components/header";

const inter = Inter({ subsets: ["latin"] });

export const metadata: Metadata = {
  title: "Panda Stake",
  description: "Multi-pool staking with PandaCoin rewards",
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="zh" className="dark">
      <body className={`${inter.className} antialiased`}>
        <WalletProvider>
          <div className="flex h-screen overflow-hidden">
            <Sidebar />
            <div className="flex-1 flex flex-col overflow-hidden">
              <Header />
              <main className="flex-1 overflow-y-auto p-6">
                {children}
              </main>
            </div>
          </div>
        </WalletProvider>
      </body>
    </html>
  );
}
```

- [ ] **Step 4: Verify project builds**

```bash
npm run build
```

Expected: Successful build.

- [ ] **Step 5: Commit**

```bash
git add -A
git commit -m "feat: add sidebar, header, and root layout with wallet provider"
```

---

### Task 7: Stake Page — Pool List + Stake Panel

**Files:**
- Create: `panda-stake-frontend/src/components/pool-card.tsx`
- Create: `panda-stake-frontend/src/components/pool-list.tsx`
- Create: `panda-stake-frontend/src/components/stake-panel.tsx`
- Modify: `panda-stake-frontend/src/app/page.tsx`

- [ ] **Step 1: Write pool-card component**

Write `src/components/pool-card.tsx`:

```tsx
"use client";

import { cn } from "@/lib/utils";
import { formatToken, rewardRatePerDay, blocksToTimeEstimate, getPoolStatus } from "@/lib/format";
import { useTokenMeta } from "@/hooks/use-token-meta";
import { useBlockTime } from "@/hooks/use-block-time";
import type { PoolData } from "@/types/pool";
import { Badge } from "@/components/ui/badge";

interface PoolCardProps {
  pool: PoolData;
  isSelected: boolean;
  onSelect: () => void;
}

const STATUS_LABELS: Record<string, { text: string; variant: "default" | "secondary" | "destructive" | "outline" }> = {
  active: { text: "进行中", variant: "default" },
  upcoming: { text: "未开始", variant: "secondary" },
  ended: { text: "已结束", variant: "secondary" },
  paused: { text: "已暂停", variant: "destructive" },
};

export function PoolCard({ pool, isSelected, onSelect }: PoolCardProps) {
  const meta = useTokenMeta(pool.stTokenAddress);
  const { currentBlock } = useBlockTime();
  const status = getPoolStatus(currentBlock, pool.startBlock, pool.endBlock, pool.paused);
  const st = STATUS_LABELS[status];

  return (
    <div
      onClick={onSelect}
      className={cn(
        "p-3 rounded-lg border cursor-pointer transition-all",
        isSelected
          ? "border-accent bg-accent/10"
          : "border-border bg-card hover:bg-card-hover"
      )}
    >
      <div className="flex items-center justify-between">
        <span className="font-semibold text-sm">{meta.symbol} 质押池</span>
        <Badge variant={st.variant} className="text-xs">{st.text}</Badge>
      </div>
      <div className="mt-2 flex flex-wrap gap-x-4 gap-y-1 text-xs text-muted-foreground">
        <span>💰 {formatToken(pool.stTokenAmount, meta.decimals)} {meta.symbol}</span>
        <span>⚡ {rewardRatePerDay(pool.rewardRate)}/天</span>
        <span>🔒 {blocksToTimeEstimate(pool.lockBlocks)}</span>
      </div>
      {pool.paused && (
        <p className="mt-1 text-xs text-destructive">暂停中 — 不可质押/解质押</p>
      )}
      {status === "ended" && (
        <p className="mt-1 text-xs text-muted-foreground">质押已结束</p>
      )}
      {status === "upcoming" && (
        <p className="mt-1 text-xs text-muted-foreground">质押尚未开始</p>
      )}
    </div>
  );
}
```

- [ ] **Step 2: Write pool-list component**

Write `src/components/pool-list.tsx`:

```tsx
"use client";

import { usePoolList } from "@/hooks/use-pool-list";
import { PoolCard } from "@/components/pool-card";
import type { PoolData } from "@/types/pool";

interface PoolListProps {
  selectedId: number | null;
  onSelect: (id: number) => void;
}

export function PoolList({ selectedId, onSelect }: PoolListProps) {
  const { pools, loading } = usePoolList();

  if (loading) {
    return (
      <div className="space-y-3">
        {[0, 1, 2].map((i) => (
          <div key={i} className="h-20 rounded-lg bg-card animate-pulse" />
        ))}
      </div>
    );
  }

  if (pools.length === 0) {
    return (
      <div className="text-sm text-muted-foreground text-center py-8">
        暂无质押池
      </div>
    );
  }

  return (
    <div className="space-y-3">
      <h3 className="text-sm font-semibold text-muted-foreground uppercase tracking-wide">
        质押池 ({pools.length})
      </h3>
      {pools.map((pool) => (
        <PoolCard
          key={pool.poolId}
          pool={pool}
          isSelected={selectedId === pool.poolId}
          onSelect={() => onSelect(pool.poolId)}
        />
      ))}
    </div>
  );
}
```

- [ ] **Step 3: Write stake-panel component**

Write `src/components/stake-panel.tsx`:

```tsx
"use client";

import { useState, useCallback } from "react";
import { ethers } from "ethers";
import { useWallet } from "@/lib/wallet-context";
import { useUserStake } from "@/hooks/use-user-stake";
import { useBlockTime } from "@/hooks/use-block-time";
import { useTokenMeta } from "@/hooks/use-token-meta";
import { formatToken, parseToken, getPoolStatus } from "@/lib/format";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import type { PoolData } from "@/types/pool";

interface StakePanelProps {
  pool: PoolData;
}

export function StakePanel({ pool }: StakePanelProps) {
  const { state, getStakeContract, getTokenContract } = useWallet();
  const { userState, refresh: refreshUser } = useUserStake(pool.poolId);
  const { currentBlock } = useBlockTime();
  const meta = useTokenMeta(pool.stTokenAddress);
  const status = getPoolStatus(currentBlock, pool.startBlock, pool.endBlock, pool.paused);
  const isETH = pool.stTokenAddress === ethers.ZeroAddress;

  const [stakeAmount, setStakeAmount] = useState("");
  const [unstakeAmount, setUnstakeAmount] = useState("");
  const [txPending, setTxPending] = useState<string | null>(null);

  const doTx = useCallback(async (label: string, fn: () => Promise<void>) => {
    setTxPending(label);
    try {
      await fn();
      await refreshUser();
    } catch (err: any) {
      console.error(`${label} failed:`, err);
    } finally {
      setTxPending(null);
    }
  }, [refreshUser]);

  const handleStake = useCallback(async () => {
    if (!stakeAmount) return;
    const contract = getStakeContract();
    if (!contract) return;

    await doTx("Stake", async () => {
      if (isETH) {
        await contract.stakeETH({ value: parseToken(stakeAmount, meta.decimals) });
      } else {
        const token = getTokenContract(pool.stTokenAddress);
        if (!token) return;
        const allowance = await token.allowance(state.address!, await contract.getAddress());
        const amount = parseToken(stakeAmount, meta.decimals);
        if (allowance < amount) {
          const tx = await token.approve(await contract.getAddress(), amount);
          await tx.wait();
        }
        const tx = await contract.stake(pool.poolId, amount);
        await tx.wait();
      }
    });
  }, [stakeAmount, isETH, meta.decimals, pool, state.address, getStakeContract, getTokenContract, doTx]);

  const handleUnstake = useCallback(async () => {
    if (!unstakeAmount) return;
    const contract = getStakeContract();
    if (!contract) return;

    await doTx("Unstake", async () => {
      const tx = await contract.unstake(pool.poolId, parseToken(unstakeAmount, meta.decimals));
      await tx.wait();
    });
  }, [unstakeAmount, pool.poolId, meta.decimals, getStakeContract, doTx]);

  const handleWithdraw = useCallback(async () => {
    const contract = getStakeContract();
    if (!contract) return;
    await doTx("Withdraw", async () => {
      const tx = await contract.withdraw(pool.poolId);
      await tx.wait();
    });
  }, [pool.poolId, getStakeContract, doTx]);

  const handleClaim = useCallback(async () => {
    const contract = getStakeContract();
    if (!contract) return;
    await doTx("Claim", async () => {
      const tx = await contract.claim(pool.poolId);
      await tx.wait();
    });
  }, [pool.poolId, getStakeContract, doTx]);

  const canStake = status === "active";
  const canUnstake = status === "active" && userState.stakedBalance > 0n;
  const canWithdraw = userState.withdrawableAmount > 0n;
  const canClaim = userState.pendingReward > 0n;

  return (
    <div className="space-y-4">
      <h3 className="font-semibold text-lg">
        {meta.symbol} 质押池 · 操作
      </h3>

      {/* Balances */}
      <div className="grid grid-cols-2 gap-3">
        <div className="bg-card-hover rounded-lg p-3">
          <div className="text-xs text-muted-foreground">我的质押</div>
          <div className="text-lg font-bold">{formatToken(userState.stakedBalance, meta.decimals)} {meta.symbol}</div>
        </div>
        <div className="bg-card-hover rounded-lg p-3">
          <div className="text-xs text-muted-foreground">待领奖励</div>
          <div className="text-lg font-bold text-accent">{formatToken(userState.pendingReward)} PDC</div>
        </div>
      </div>

      {/* Claim */}
      <div className="bg-card-hover rounded-lg p-3">
        <Button
          className="w-full"
          disabled={!canClaim || txPending !== null}
          onClick={handleClaim}
        >
          {txPending === "Claim" ? "领取中..." : `领取 ${formatToken(userState.pendingReward)} PDC`}
        </Button>
      </div>

      {/* Stake */}
      {canStake && (
        <div className="bg-card-hover rounded-lg p-3 space-y-2">
          <div className="flex gap-2">
            <Input
              type="number"
              placeholder="质押数量"
              value={stakeAmount}
              onChange={(e) => setStakeAmount(e.target.value)}
              disabled={txPending !== null}
              className="flex-1"
            />
            <Button
              onClick={handleStake}
              disabled={!stakeAmount || txPending !== null}
            >
              {txPending === "Stake" ? "质押中..." : "Stake"}
            </Button>
          </div>
        </div>
      )}

      {/* Unstake */}
      {canUnstake && (
        <div className="bg-card-hover rounded-lg p-3 space-y-2">
          <div className="flex gap-2">
            <Input
              type="number"
              placeholder="解质押数量"
              value={unstakeAmount}
              onChange={(e) => setUnstakeAmount(e.target.value)}
              disabled={txPending !== null}
              className="flex-1"
            />
            <Button
              variant="secondary"
              onClick={handleUnstake}
              disabled={!unstakeAmount || txPending !== null}
            >
              {txPending === "Unstake" ? "解质押中..." : "Unstake"}
            </Button>
          </div>
        </div>
      )}

      {/* Withdraw info + button */}
      <div className="bg-card-hover rounded-lg p-3 space-y-2">
        <div className="flex justify-between text-sm">
          <span className="text-muted-foreground">锁定中</span>
          <span>{formatToken(userState.lockedAmount, meta.decimals)} {meta.symbol}</span>
        </div>
        <div className="flex justify-between text-sm">
          <span className="text-muted-foreground">可提取</span>
          <span className="text-success font-semibold">{formatToken(userState.withdrawableAmount, meta.decimals)} {meta.symbol}</span>
        </div>
        <Button
          variant="outline"
          className="w-full"
          disabled={!canWithdraw || txPending !== null}
          onClick={handleWithdraw}
        >
          {txPending === "Withdraw" ? "提取中..." : "提取可提取代币"}
        </Button>
      </div>

      {/* Not connected */}
      {!state.address && (
        <p className="text-sm text-muted-foreground text-center py-4">
          请先连接钱包
        </p>
      )}
    </div>
  );
}
```

Note: The `Input` component needs to be installed from shadcn:

```bash
npx shadcn@latest add input
```

- [ ] **Step 4: Write stake page (main page)**

Write `src/app/page.tsx`:

```tsx
"use client";

import { useState } from "react";
import { usePoolList } from "@/hooks/use-pool-list";
import { PoolList } from "@/components/pool-list";
import { StakePanel } from "@/components/stake-panel";
import { useWallet } from "@/lib/wallet-context";

export default function StakePage() {
  const [selectedId, setSelectedId] = useState<number | null>(null);
  const { pools, loading } = usePoolList();
  const { state } = useWallet();

  const selectedPool = selectedId !== null ? pools.find((p) => p.poolId === selectedId) ?? null : null;

  return (
    <div className="flex gap-6 h-full">
      <div className="w-72 flex-shrink-0 overflow-y-auto">
        <PoolList selectedId={selectedId} onSelect={setSelectedId} />
      </div>
      <div className="flex-1 overflow-y-auto">
        {selectedPool ? (
          <StakePanel pool={selectedPool} />
        ) : (
          <div className="flex items-center justify-center h-full text-muted-foreground text-sm">
            {state.address ? "选择一个质押池开始操作" : "连接钱包并选择质押池"}
          </div>
        )}
      </div>
    </div>
  );
}
```

- [ ] **Step 5: Verify project builds**

```bash
npm run build
```

Expected: Successful build.

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "feat: add stake page with pool list and operation panel"
```

---

### Task 8: Admin Page

**Files:**
- Create: `panda-stake-frontend/src/components/admin-table.tsx`
- Create: `panda-stake-frontend/src/components/create-pool-dialog.tsx`
- Create: `panda-stake-frontend/src/app/admin/page.tsx`

- [ ] **Step 1: Install additional shadcn components if needed**

```bash
npx shadcn@latest add dialog
```

- [ ] **Step 2: Write create-pool-dialog component**

Write `src/components/create-pool-dialog.tsx`:

```tsx
"use client";

import { useState } from "react";
import { useWallet } from "@/lib/wallet-context";
import { parseToken } from "@/lib/format";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import {
  Dialog,
  DialogContent,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import { Label } from "@/components/ui/label";

interface CreatePoolDialogProps {
  onCreated: () => void;
}

export function CreatePoolDialog({ onCreated }: CreatePoolDialogProps) {
  const { getStakeContract } = useWallet();
  const [open, setOpen] = useState(false);
  const [stToken, setStToken] = useState("");
  const [rewardRate, setRewardRate] = useState("");
  const [lockBlocks, setLockBlocks] = useState("");
  const [startBlock, setStartBlock] = useState("");
  const [endBlock, setEndBlock] = useState("");
  const [pending, setPending] = useState(false);

  const handleCreate = async () => {
    const contract = getStakeContract();
    if (!contract) return;
    setPending(true);
    try {
      const tx = await contract.createPool(
        stToken || "0x0000000000000000000000000000000000000000",
        parseToken(rewardRate || "0"),
        BigInt(lockBlocks || "0"),
        BigInt(startBlock || "0"),
        BigInt(endBlock || "0")
      );
      await tx.wait();
      setOpen(false);
      onCreated();
    } catch (err) {
      console.error("Create pool failed:", err);
    } finally {
      setPending(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <DialogTrigger asChild>
        <Button size="sm">+ 创建池子</Button>
      </DialogTrigger>
      <DialogContent className="sm:max-w-md">
        <DialogHeader>
          <DialogTitle>创建新质押池</DialogTitle>
        </DialogHeader>
        <div className="space-y-3 py-4">
          <div className="space-y-1">
            <Label>质押代币地址 (address(0) = ETH)</Label>
            <Input value={stToken} onChange={(e) => setStToken(e.target.value)} placeholder="0x..." />
          </div>
          <div className="space-y-1">
            <Label>奖励速率 (wei, 18 decimals)</Label>
            <Input value={rewardRate} onChange={(e) => setRewardRate(e.target.value)} placeholder="10000000000000000 (0.01 ether)" />
          </div>
          <div className="space-y-1">
            <Label>锁定期 (区块数)</Label>
            <Input value={lockBlocks} onChange={(e) => setLockBlocks(e.target.value)} placeholder="100" />
          </div>
          <div className="space-y-1">
            <Label>开始区块</Label>
            <Input value={startBlock} onChange={(e) => setStartBlock(e.target.value)} placeholder="当前区块号" />
          </div>
          <div className="space-y-1">
            <Label>结束区块</Label>
            <Input value={endBlock} onChange={(e) => setEndBlock(e.target.value)} placeholder="开始区块 + 10000" />
          </div>
        </div>
        <Button onClick={handleCreate} disabled={pending} className="w-full">
          {pending ? "创建中..." : "创建"}
        </Button>
      </DialogContent>
    </Dialog>
  );
}
```

Note: The `Label` component needs to be installed:

```bash
npx shadcn@latest add label
```

- [ ] **Step 3: Write admin-table component**

Write `src/components/admin-table.tsx`:

```tsx
"use client";

import { useState, useCallback } from "react";
import { useWallet } from "@/lib/wallet-context";
import { usePoolList } from "@/hooks/use-pool-list";
import { useBlockTime } from "@/hooks/use-block-time";
import { useTokenMeta } from "@/hooks/use-token-meta";
import { formatToken, rewardRatePerDay, blocksToTimeEstimate, getPoolStatus } from "@/lib/format";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import { CreatePoolDialog } from "@/components/create-pool-dialog";
import type { PoolData } from "@/types/pool";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";

function EditableCell({
  value,
  onSave,
  label,
}: {
  value: string;
  onSave: (newValue: string) => Promise<void>;
  label: string;
}) {
  const [editing, setEditing] = useState(false);
  const [draft, setDraft] = useState(value);

  const handleSave = async () => {
    await onSave(draft);
    setEditing(false);
  };

  if (editing) {
    return (
      <div className="flex gap-1 items-center">
        <Input
          className="h-7 w-24 text-xs"
          value={draft}
          onChange={(e) => setDraft(e.target.value)}
          autoFocus
          onKeyDown={(e) => e.key === "Enter" && handleSave()}
        />
        <Button size="sm" variant="ghost" className="h-7 px-2 text-xs" onClick={handleSave}>✓</Button>
        <Button size="sm" variant="ghost" className="h-7 px-2 text-xs" onClick={() => setEditing(false)}>✕</Button>
      </div>
    );
  }

  return (
    <span className="cursor-pointer" onClick={() => { setDraft(value); setEditing(true); }}>
      {value} <span className="text-xs text-muted-foreground">✏️</span>
    </span>
  );
}

// Helper to display inline, no separate component
function PoolRow({
  pool,
  onRefresh,
}: {
  pool: PoolData;
  onRefresh: () => void;
}) {
  const { getStakeContract } = useWallet();
  const { currentBlock } = useBlockTime();
  const meta = useTokenMeta(pool.stTokenAddress);
  const status = getPoolStatus(currentBlock, pool.startBlock, pool.endBlock, pool.paused);

  const doAdminTx = useCallback(async (fn: (c: any) => Promise<any>) => {
    const contract = getStakeContract();
    if (!contract) return;
    const tx = await fn(contract);
    await tx.wait();
    onRefresh();
  }, [getStakeContract, onRefresh]);

  return (
    <TableRow>
      <TableCell className="text-xs">{pool.poolId}</TableCell>
      <TableCell className="text-xs font-medium">{meta.symbol}</TableCell>
      <TableCell className="text-xs">
        <EditableCell
          value={formatToken(pool.rewardRate)}
          label="Reward Rate"
          onSave={async (v) => {
            const { parseToken } = await import("@/lib/format");
            await doAdminTx((c) => c.setRewardRate(pool.poolId, parseToken(v)));
          }}
        />
      </TableCell>
      <TableCell className="text-xs">
        <EditableCell
          value={pool.lockBlocks.toString()}
          label="Lock Blocks"
          onSave={async (v) => {
            await doAdminTx((c) => c.setLockBlocks(pool.poolId, BigInt(v)));
          }}
        />
      </TableCell>
      <TableCell className="text-xs">
        {pool.startBlock.toString()} – {pool.endBlock.toString()}
      </TableCell>
      <TableCell>
        <Badge variant={status === "active" ? "default" : status === "paused" ? "destructive" : "secondary"} className="text-xs">
          {status === "active" ? "活跃" : status === "paused" ? "暂停" : status === "ended" ? "结束" : "未开始"}
        </Badge>
      </TableCell>
      <TableCell>
        {pool.paused ? (
          <Button size="sm" variant="outline" className="h-7 text-xs" onClick={() => doAdminTx((c) => c.unpausePool(pool.poolId))}>恢复</Button>
        ) : (
          <Button size="sm" variant="outline" className="h-7 text-xs" onClick={() => doAdminTx((c) => c.pausePool(pool.poolId))}>暂停</Button>
        )}
      </TableCell>
    </TableRow>
  );
}

export function AdminTable() {
  const { pools, loading, refresh } = usePoolList();

  if (loading) {
    return <div className="text-sm text-muted-foreground py-8 text-center">加载中...</div>;
  }

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <h3 className="text-sm font-semibold text-muted-foreground uppercase tracking-wide">
          池子管理 ({pools.length})
        </h3>
        <CreatePoolDialog onCreated={refresh} />
      </div>

      <div className="rounded-lg border border-border overflow-hidden">
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead className="text-xs">ID</TableHead>
              <TableHead className="text-xs">代币</TableHead>
              <TableHead className="text-xs">Rate</TableHead>
              <TableHead className="text-xs">锁定期</TableHead>
              <TableHead className="text-xs">起止区块</TableHead>
              <TableHead className="text-xs">状态</TableHead>
              <TableHead className="text-xs">操作</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {pools.map((pool) => (
              <PoolRow key={pool.poolId} pool={pool} onRefresh={refresh} />
            ))}
          </TableBody>
        </Table>
      </div>
    </div>
  );
}
```

- [ ] **Step 4: Write admin page**

Write `src/app/admin/page.tsx`:

```tsx
"use client";

import { useWallet } from "@/lib/wallet-context";
import { AdminTable } from "@/components/admin-table";
import { useEffect, useState } from "react";
import { ethers } from "ethers";
import { PandaCoinStakeABI } from "@/contracts/abi";
import { CONTRACT_ADDRESSES } from "@/contracts/addresses";

export default function AdminPage() {
  const { state } = useWallet();
  const [isOperator, setIsOperator] = useState(false);
  const [checking, setChecking] = useState(true);

  useEffect(() => {
    if (!state.provider || !state.address || state.chainId === null) {
      setChecking(false);
      setIsOperator(false);
      return;
    }
    const addr = CONTRACT_ADDRESSES[state.chainId]?.pandaCoinStake;
    if (!addr) {
      setChecking(false);
      return;
    }
    const contract = new ethers.Contract(addr, PandaCoinStakeABI, state.provider);
    contract.OPERATOR_ROLE().then((role: string) => {
      return contract.hasRole(role, state.address!);
    }).then((has: boolean) => {
      setIsOperator(has);
    }).catch(() => {
      setIsOperator(false);
    }).finally(() => {
      setChecking(false);
    });
  }, [state.provider, state.address, state.chainId]);

  if (!state.address) {
    return (
      <div className="flex items-center justify-center h-64 text-muted-foreground text-sm">
        请先连接钱包
      </div>
    );
  }

  if (checking) {
    return (
      <div className="flex items-center justify-center h-64 text-muted-foreground text-sm">
        检查权限中...
      </div>
    );
  }

  if (!isOperator) {
    return (
      <div className="flex items-center justify-center h-64 text-destructive text-sm">
        没有 OPERATOR_ROLE 权限，无法访问管理面板
      </div>
    );
  }

  return <AdminTable />;
}
```

- [ ] **Step 5: Verify project builds**

```bash
npm run build
```

Expected: Successful build.

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "feat: add admin page with table, inline editing, and create pool dialog"
```

---

### Task 9: History Page

**Files:**
- Create: `panda-stake-frontend/src/app/history/page.tsx`

- [ ] **Step 1: Write history page with event log fetching**

Write `src/app/history/page.tsx`:

```tsx
"use client";

import { useState, useEffect, useCallback } from "react";
import { ethers } from "ethers";
import { useWallet } from "@/lib/wallet-context";
import { PandaCoinStakeABI } from "@/contracts/abi";
import { CONTRACT_ADDRESSES } from "@/contracts/addresses";
import { formatToken, formatAddress } from "@/lib/format";
import { Badge } from "@/components/ui/badge";

interface HistoryEntry {
  type: string;
  poolId: number;
  amount: string;
  blockNumber: number;
  txHash: string;
}

const EVENT_NAMES: Record<string, string> = {
  Stake: "质押",
  RequestUnstake: "解质押请求",
  Withdraw: "提取",
  Claim: "领取奖励",
};

export default function HistoryPage() {
  const { state } = useWallet();
  const [entries, setEntries] = useState<HistoryEntry[]>([]);
  const [loading, setLoading] = useState(false);

  const fetchHistory = useCallback(async () => {
    if (!state.provider || !state.address || state.chainId === null) return;
    const stakeAddr = CONTRACT_ADDRESSES[state.chainId]?.pandaCoinStake;
    if (!stakeAddr) return;

    setLoading(true);
    try {
      const contract = new ethers.Contract(stakeAddr, PandaCoinStakeABI, state.provider);

      const userEvents = ["Stake", "RequestUnstake", "Withdraw", "Claim"] as const;
      const allEntries: HistoryEntry[] = [];

      for (const eventName of userEvents) {
        const filter = contract.filters[eventName](state.address);
        const fromBlock = (await state.provider.getBlockNumber()) - 50000;
        const events = await contract.queryFilter(filter, fromBlock > 0 ? fromBlock : 0);
        for (const evt of events) {
          allEntries.push({
            type: eventName,
            poolId: Number(evt.args?.[1] ?? 0),
            amount: evt.args?.[2] ? formatToken(BigInt(evt.args[2])) : "0",
            blockNumber: evt.blockNumber,
            txHash: evt.transactionHash,
          });
        }
      }

      allEntries.sort((a, b) => b.blockNumber - a.blockNumber);
      setEntries(allEntries.slice(0, 100));
    } catch (err) {
      console.error("Failed to fetch history:", err);
    } finally {
      setLoading(false);
    }
  }, [state.provider, state.address, state.chainId]);

  useEffect(() => {
    fetchHistory();
  }, [fetchHistory]);

  if (!state.address) {
    return (
      <div className="flex items-center justify-center h-64 text-muted-foreground text-sm">
        请先连接钱包
      </div>
    );
  }

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <h3 className="text-sm font-semibold text-muted-foreground uppercase tracking-wide">
          操作记录
        </h3>
        <button
          onClick={fetchHistory}
          disabled={loading}
          className="text-xs text-accent hover:underline"
        >
          {loading ? "加载中..." : "刷新"}
        </button>
      </div>

      {entries.length === 0 ? (
        <div className="text-sm text-muted-foreground text-center py-8">
          暂无操作记录
        </div>
      ) : (
        <div className="rounded-lg border border-border overflow-hidden">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-border bg-card-hover">
                <th className="text-left p-3 text-xs text-muted-foreground">类型</th>
                <th className="text-left p-3 text-xs text-muted-foreground">池子</th>
                <th className="text-left p-3 text-xs text-muted-foreground">数量</th>
                <th className="text-left p-3 text-xs text-muted-foreground">区块</th>
                <th className="text-left p-3 text-xs text-muted-foreground">交易</th>
              </tr>
            </thead>
            <tbody>
              {entries.map((entry, i) => (
                <tr key={`${entry.txHash}-${i}`} className="border-b border-border last:border-0">
                  <td className="p-3">
                    <Badge variant="outline" className="text-xs">{EVENT_NAMES[entry.type] ?? entry.type}</Badge>
                  </td>
                  <td className="p-3 text-xs">#{entry.poolId}</td>
                  <td className="p-3 text-xs font-mono">{entry.amount}</td>
                  <td className="p-3 text-xs text-muted-foreground">{entry.blockNumber}</td>
                  <td className="p-3 text-xs font-mono text-muted-foreground">
                    {formatAddress(entry.txHash)}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}
```

- [ ] **Step 2: Verify project builds**

```bash
npm run build
```

Expected: Successful build.

- [ ] **Step 3: Commit**

```bash
git add -A
git commit -m "feat: add history page with on-chain event log viewer"
```

---

### Task 10: Build Verification and Final Testing

**Files:**
- Modify: `panda-stake-frontend/src/contracts/addresses.ts` (fill in actual deployed addresses)

- [ ] **Step 1: Full production build**

```bash
cd /home/warms/workspace/stake-contract/panda-stake-frontend
npm run build
```

Expected: Successful production build with no errors and no warnings.

- [ ] **Step 2: Start dev server and verify manually**

```bash
npm run dev
```

Open `http://localhost:3000` and verify:
- Sidebar renders with 3 navigation items
- Header shows "连接钱包" button
- Clicking connect triggers MetaMask
- After connecting, pool list loads from contract
- Stake panel appears on pool selection
- Admin page checks OPERATOR_ROLE
- History page fetches events

- [ ] **Step 3: Commit**

```bash
git add -A
git commit -m "chore: final build verification and address placeholders"
```

---

### Task 11: Push to Remote

- [ ] **Step 1: Push all commits**

```bash
git push
```
