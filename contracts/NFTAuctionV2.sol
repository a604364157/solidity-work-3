// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

contract NFTAuctionV2 is NFTAuction {
    /// @notice 版本号
    function version() external pure returns (string memory) {
        return 'v2.0.0';
    }
}
