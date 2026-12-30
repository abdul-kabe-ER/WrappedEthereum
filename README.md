# 17 — Wrapped Ethereum (WETH)

## What Is This Topic?

ETH is Ethereum's native currency, but it is **not itself an ERC20 token** —
it does not have standard functions such as `transfer`, `approve`, and
`balanceOf`. DeFi protocols (DEXs such as Uniswap, lending platforms) are
usually built to work only with ERC20 tokens, so using ETH directly in
them is difficult.

**WETH (Wrapped Ether)** is the solution — an ERC20 token backed 1:1 by ETH:

- Send 1 ETH to `deposit()` → 1 WETH is minted.
- Call `withdraw(1 ether)` → 1 WETH is burned and 1 ETH is returned.
- In between, WETH can be transferred and approved like any ERC20 token.

The ETH held in the contract backs all of the WETH, so
`totalSupply == address(weth).balance` must always hold.

## How Does the Contract Work? (`src/WETH.sol`)

- **Metadata:** `name = "Wrapped Ether"`, `symbol = "WETH"`,
  `decimals = 18` (like ETH, 1 WETH = 10^18 wei-units).
- **`deposit()` (payable):** Mints WETH equal to `msg.value` to the
  caller, increases `totalSupply`, and emits a `Deposit` event and the
  mint `Transfer(0x0, ...)` event. A zero deposit reverts.
- **`receive()`:** Sending ETH directly to the contract is also treated
  as a deposit, exactly like the real WETH9.
- **`withdraw(amount)`:** First reduces the balance and `totalSupply`
  (the burn), then sends the ETH. This ordering is called
  **Checks-Effects-Interactions** and protects against reentrancy.
  Withdrawing more than the balance reverts.
- **`transfer(to, amount)`:** Sends your own WETH; a zero address or an
  amount above your balance reverts.
- **`approve(spender, amount)`:** Grants someone permission to spend your
  WETH.
- **`transferFrom(from, to, amount)`:** Transfers under an allowance; the
  allowance decreases — except when the allowance is `type(uint256).max`
  (infinite approval), in which case it is not decreased, saving gas.
- **`balanceOf`, `allowance`, `totalSupply`:** The standard ERC20 getters
  (generated automatically from public variables and mappings).

Custom errors (`WETH__InsufficientBalance`, etc.) and events are used for
every important action — Patrick Collins style.

## How to Run the Forge Tests

```bash
cd 17-wrapped-ethereum
export PATH="$HOME/.foundry/bin:$PATH"   # if forge is not on PATH
forge test            # all tests
forge test -vvv       # with full detail
```

Deploy script (simulation): `forge script script/Deploy.s.sol:Deploy`

## Viva / Testing Questions and Answers

**1. Why was WETH needed at all? Was ETH not enough?**
ETH does not follow the ERC20 standard, while most DeFi protocols
understand only the ERC20 interface. WETH wraps ETH in an ERC20 "wrapper"
so it can work in every protocol like an ordinary token.

**2. Why is 1 WETH always worth 1 ETH?**
Because real ETH is held in the contract behind every WETH, and anyone
can call `withdraw` at any time to get ETH back 1:1. Minting happens only
on deposit, so `totalSupply` always equals the contract's ETH balance —
the test `testFullCycleSupplyBackedByEth` checks exactly this.

**3. What is the `receive()` function for?**
So that if someone sends ETH directly to the contract, it automatically
becomes a deposit and they receive WETH. The real WETH9 does the same.

**4. In `withdraw`, why is the balance reduced before the ETH is sent?**
The Checks-Effects-Interactions pattern: if the ETH were sent first, the
receiving contract could call `withdraw` again inside its `receive()`
(reentrancy) and pull out ETH multiple times against a single balance.
Burning first means the balance has already been reduced by the time of
the second call.

**5. What is infinite approval (`type(uint256).max`)?**
When the allowance is at the maximum, `transferFrom` does not decrease
it. This saves the gas of updating the allowance on every transfer and
means the user does not have to approve again and again — but the risk is
that the spender can spend all of the WETH forever, so infinite approval
should be given only to trusted contracts.
