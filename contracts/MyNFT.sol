// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import '@openzeppelin/contracts/token/ERC721/extensions/ERC721Enumerable.sol';
import '@openzeppelin/contracts/access/Ownable.sol';

contract MyNFT is ERC721Enumerable, Ownable {

    uint256 private _tokenId;

    string private _baseTokenURI;

    // 固定NFT名称和符号
    constructor() ERC721('my-nft', 'MNFT') Ownable(msg.sender) {
        _tokenId = 0;
    }

    function mint(address _to) public onlyOwner returns (uint256) {
        uint tokenId = _tokenId++;
        _safeMint(_to, tokenId);
        return tokenId;
    }
}
