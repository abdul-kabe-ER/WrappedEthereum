// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title WETH — Wrapped Ether
/// @notice ETH khud ERC20 token nahi hai, is liye DeFi protocols (DEX,
///         lending waghera) jo sirf ERC20 samajhte hain, un ke saath ETH
///         seedha istemal nahi hota. WETH is ka hal hai:
///           - `deposit()` mein ETH bhejo, badle mein utne hi WETH milte
///             hain (1 ETH = 1 WETH, hamesha).
///           - `withdraw(amount)` se WETH burn karke asal ETH wapas milta hai.
///         Contract ke paas rakha ETH hi saare WETH ki backing hai, is
///         liye totalSupply hamesha contract ke ETH balance ke barabar
///         hona chahiye.
/// @dev Ye mashhoor WETH9 contract ka saaf-suthra, apna likha hua version
///      hai (OpenZeppelin use nahi kiya). ERC20 ke bunyadi functions:
///      transfer, approve, transferFrom, balanceOf, allowance, totalSupply.
contract WETH {
    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/
    error WETH__ZeroAmount();
    error WETH__InsufficientBalance();
    error WETH__InsufficientAllowance();
    error WETH__TransferFailed();
    error WETH__ZeroAddress();

    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/
    event Deposit(address indexed account, uint256 amount);
    event Withdrawal(address indexed account, uint256 amount);
    event Transfer(address indexed from, address indexed to, uint256 amount);
    event Approval(address indexed owner, address indexed spender, uint256 amount);

    /*//////////////////////////////////////////////////////////////
                            STATE VARIABLES
    //////////////////////////////////////////////////////////////*/
    string public constant name = "Wrapped Ether";
    string public constant symbol = "WETH";
    uint8 public constant decimals = 18;

    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    /*//////////////////////////////////////////////////////////////
                          DEPOSIT / WITHDRAW
    //////////////////////////////////////////////////////////////*/

    /// @notice ETH jama karke utne hi WETH mint karta hai.
    function deposit() public payable {
        if (msg.value == 0) revert WETH__ZeroAmount();
        balanceOf[msg.sender] += msg.value;
        totalSupply += msg.value;
        emit Deposit(msg.sender, msg.value);
        // ERC20 riwayat: mint ko zero address se Transfer dikhaya jata hai
        emit Transfer(address(0), msg.sender, msg.value);
    }

    /// @notice Contract ko seedha ETH bhejna bhi deposit hi hai.
    receive() external payable {
        deposit();
    }

    /// @notice WETH burn karke asal ETH wapas leta hai.
    /// @dev Checks-Effects-Interactions: pehle balance/supply kam karo,
    ///      phir ETH bhejo — is se reentrancy ka khatra nahi rehta.
    function withdraw(uint256 amount) external {
        if (amount == 0) revert WETH__ZeroAmount();
        if (balanceOf[msg.sender] < amount) revert WETH__InsufficientBalance();

        balanceOf[msg.sender] -= amount;
        totalSupply -= amount;
        emit Withdrawal(msg.sender, amount);
        emit Transfer(msg.sender, address(0), amount);

        (bool success,) = msg.sender.call{value: amount}("");
        if (!success) revert WETH__TransferFailed();
    }

    /*//////////////////////////////////////////////////////////////
                                ERC20
    //////////////////////////////////////////////////////////////*/

    /// @notice Apne WETH kisi aur ko bhejta hai.
    function transfer(address to, uint256 amount) external returns (bool) {
        _transfer(msg.sender, to, amount);
        return true;
    }

    /// @notice Kisi spender ko apne WETH kharch karne ki ijazat deta hai.
    function approve(address spender, uint256 amount) external returns (bool) {
        if (spender == address(0)) revert WETH__ZeroAddress();
        allowance[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }

    /// @notice Ijazat (allowance) ke tehat kisi aur ke WETH transfer karta hai.
    /// @dev Agar allowance type(uint256).max ho to use kam nahi kiya jata
    ///      (infinite approval — gas bachti hai, WETH9 bhi yehi karta hai).
    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        uint256 allowed = allowance[from][msg.sender];
        if (allowed != type(uint256).max) {
            if (allowed < amount) revert WETH__InsufficientAllowance();
            allowance[from][msg.sender] = allowed - amount;
        }
        _transfer(from, to, amount);
        return true;
    }

    /*//////////////////////////////////////////////////////////////
                              INTERNAL
    //////////////////////////////////////////////////////////////*/

    function _transfer(address from, address to, uint256 amount) internal {
        if (to == address(0)) revert WETH__ZeroAddress();
        if (balanceOf[from] < amount) revert WETH__InsufficientBalance();
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        emit Transfer(from, to, amount);
    }
}
