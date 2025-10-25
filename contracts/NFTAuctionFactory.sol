// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import '@openzeppelin/contracts/access/Ownable.sol';
import '@openzeppelin/contracts/proxy/Clones.sol';
import './NFTAuction.sol';

contract NFTAuctionFactory is Ownable {
    using Clones for address;

    address public implementation;
    address[] public auctions;

    event ImplementationUpdated(address indexed oldImpl, address indexed newImpl);
    event AuctionCloneCreated(address indexed creator, address indexed clone);

    constructor() Ownable(msg.sender) {
        NFTAuction impl = new NFTAuction();
        implementation = address(impl);
    }

    function setImplementation(address _implementation) external onlyOwner {
        require(_implementation != address(0), 'implementation required');
        address old = implementation;
        implementation = _implementation;
        emit ImplementationUpdated(old, _implementation);
    }

    /// @notice 创建一个新的 NFTAuction clone 并将其 owner 初始化为 msg.sender
    function createAuctionClone(
        address _nftAddress,
        uint256 _tokenId,
        uint256 _duration,
        uint256 _startPriceUsd,
        address _tokenAddress
    ) external returns (address) {
        address clone = Clones.clone(implementation);
        NFTAuction(clone).initialize(msg.sender);
        NFTAuction(clone).createAuction(_nftAddress, _tokenId, _duration, _startPriceUsd, _tokenAddress);
        auctions.push(clone);
        emit AuctionCloneCreated(msg.sender, clone);
        return clone;
    }
}
