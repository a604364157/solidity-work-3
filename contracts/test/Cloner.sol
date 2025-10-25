// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "@openzeppelin/contracts/proxy/Clones.sol";

contract Cloner {
    using Clones for address;

    function clone(address implementation) external returns (address) {
        return implementation.clone();
    }
}
