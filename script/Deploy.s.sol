// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {WETH} from "../src/WETH.sol";

/// @notice Minimal broadcast cheatcodes — forge-std use nahi kiya.
interface Vm {
    function startBroadcast() external;
    function stopBroadcast() external;
}

/// @title Deploy
/// @notice WETH contract deploy karta hai.
/// @dev Chalana: forge script script/Deploy.s.sol:Deploy --broadcast --rpc-url <RPC>
contract Deploy {
    Vm internal constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function run() external returns (WETH weth) {
        vm.startBroadcast();
        weth = new WETH();
        vm.stopBroadcast();
    }
}
