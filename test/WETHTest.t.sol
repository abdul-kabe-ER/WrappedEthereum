// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {WETH} from "../src/WETH.sol";

/// @notice Minimal cheatcode interface — forge-std use nahi kiya.
interface Vm {
    function prank(address) external;
    function startPrank(address) external;
    function stopPrank() external;
    function deal(address, uint256) external;
    function expectRevert(bytes4) external;
    function expectRevert(bytes calldata) external;
    function warp(uint256) external;
    function sign(uint256, bytes32) external returns (uint8, bytes32, bytes32);
    function addr(uint256) external returns (address);
}

/// @title WETHTest
/// @notice Deposit/withdraw, ERC20 transfer/approve/transferFrom ke tests.
contract WETHTest {
    Vm internal constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    WETH internal weth;
    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);

    function setUp() public {
        weth = new WETH();
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
    }

    /// @dev Test contract ko withdraw ka ETH milne ke liye zaroori.
    receive() external payable {}

    /*//////////////////////////////////////////////////////////////
                              ASSERTIONS
    //////////////////////////////////////////////////////////////*/
    function assertEq(uint256 a, uint256 b) internal pure {
        require(a == b, "assertEq uint failed");
    }

    function assertTrue(bool condition) internal pure {
        require(condition, "assertTrue failed");
    }

    /*//////////////////////////////////////////////////////////////
                                 TESTS
    //////////////////////////////////////////////////////////////*/

    /// Deposit par 1:1 WETH mint hota hai aur totalSupply barhta hai.
    function testDepositMintsOneToOne() public {
        vm.prank(alice);
        weth.deposit{value: 3 ether}();

        assertEq(weth.balanceOf(alice), 3 ether);
        assertEq(weth.totalSupply(), 3 ether);
        assertEq(address(weth).balance, 3 ether); // backing
        assertEq(alice.balance, 7 ether);
    }

    /// Contract ko seedha ETH bhejna (receive) bhi deposit hai.
    function testReceiveDeposits() public {
        vm.prank(alice);
        (bool success,) = address(weth).call{value: 2 ether}("");
        assertTrue(success);
        assertEq(weth.balanceOf(alice), 2 ether);
        assertEq(weth.totalSupply(), 2 ether);
    }

    /// Zero deposit revert hota hai.
    function testZeroDepositReverts() public {
        vm.prank(alice);
        vm.expectRevert(WETH.WETH__ZeroAmount.selector);
        weth.deposit{value: 0}();
    }

    /// Withdraw par WETH burn hota hai aur asal ETH wapas milta hai.
    function testWithdrawBurnsAndReturnsEth() public {
        vm.startPrank(alice);
        weth.deposit{value: 4 ether}();
        weth.withdraw(1.5 ether);
        vm.stopPrank();

        assertEq(weth.balanceOf(alice), 2.5 ether);
        assertEq(weth.totalSupply(), 2.5 ether);
        assertEq(alice.balance, 10 ether - 4 ether + 1.5 ether);
        assertEq(address(weth).balance, 2.5 ether);
    }

    /// Balance se zyada withdraw revert hota hai.
    function testWithdrawMoreThanBalanceReverts() public {
        vm.startPrank(alice);
        weth.deposit{value: 1 ether}();
        vm.expectRevert(WETH.WETH__InsufficientBalance.selector);
        weth.withdraw(2 ether);
        vm.stopPrank();
    }

    /// Transfer se balance idhar udhar hota hai, totalSupply wahi rehta hai.
    function testTransfer() public {
        vm.startPrank(alice);
        weth.deposit{value: 5 ether}();
        bool ok = weth.transfer(bob, 2 ether);
        vm.stopPrank();

        assertTrue(ok);
        assertEq(weth.balanceOf(alice), 3 ether);
        assertEq(weth.balanceOf(bob), 2 ether);
        assertEq(weth.totalSupply(), 5 ether);
    }

    /// Balance se zyada transfer, aur zero address par transfer, revert hote hain.
    function testTransferReverts() public {
        vm.startPrank(alice);
        weth.deposit{value: 1 ether}();

        vm.expectRevert(WETH.WETH__InsufficientBalance.selector);
        weth.transfer(bob, 2 ether);

        vm.expectRevert(WETH.WETH__ZeroAddress.selector);
        weth.transfer(address(0), 0.5 ether);
        vm.stopPrank();
    }

    /// Approve + transferFrom: allowance istemal hota hai aur kam bhi hota hai.
    function testApproveAndTransferFrom() public {
        vm.startPrank(alice);
        weth.deposit{value: 5 ether}();
        weth.approve(bob, 2 ether);
        vm.stopPrank();

        assertEq(weth.allowance(alice, bob), 2 ether);

        vm.prank(bob);
        bool ok = weth.transferFrom(alice, bob, 1.25 ether);

        assertTrue(ok);
        assertEq(weth.balanceOf(alice), 3.75 ether);
        assertEq(weth.balanceOf(bob), 1.25 ether);
        assertEq(weth.allowance(alice, bob), 0.75 ether); // allowance kam hua
    }

    /// Allowance se zyada transferFrom revert; infinite allowance kam nahi hota.
    function testTransferFromAllowanceRules() public {
        vm.startPrank(alice);
        weth.deposit{value: 5 ether}();
        weth.approve(bob, 1 ether);
        vm.stopPrank();

        vm.prank(bob);
        vm.expectRevert(WETH.WETH__InsufficientAllowance.selector);
        weth.transferFrom(alice, bob, 2 ether);

        // Infinite approval: allowance max rehta hai
        vm.prank(alice);
        weth.approve(bob, type(uint256).max);

        vm.prank(bob);
        weth.transferFrom(alice, bob, 2 ether);
        assertEq(weth.allowance(alice, bob), type(uint256).max);
        assertEq(weth.balanceOf(bob), 2 ether);
    }

    /// Poora chakkar: deposit -> transfer -> withdraw, aur aakhir mein
    /// totalSupply hamesha contract ke ETH balance ke barabar.
    function testFullCycleSupplyBackedByEth() public {
        vm.prank(alice);
        weth.deposit{value: 6 ether}();

        vm.prank(alice);
        weth.transfer(bob, 6 ether);

        vm.prank(bob);
        weth.withdraw(6 ether);

        assertEq(weth.totalSupply(), 0);
        assertEq(address(weth).balance, 0);
        assertEq(bob.balance, 16 ether);
        assertEq(weth.totalSupply(), address(weth).balance);
    }
}
