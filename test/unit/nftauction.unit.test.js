const { expect } = require('chai');
const { ethers, upgrades } = require('hardhat');

describe('NFTAuction - unit tests', function () {
  let owner, alice, bob;
  let NFTAuction, nftAuction;
  let MockERC20, mockERC20;
  let MockERC721, mockERC721;
  let MockV3, mockV3;

  beforeEach(async function () {
    [owner, alice, bob] = await ethers.getSigners();

    NFTAuction = await ethers.getContractFactory('NFTAuction');
    nftAuction = await upgrades.deployProxy(NFTAuction, [owner.address], { initializer: 'initialize', kind: 'uups' });
    await nftAuction.deployed();

    MockERC20 = await ethers.getContractFactory('MockERC20');
    mockERC20 = await MockERC20.deploy('TST', 'TST');
    await mockERC20.deployed();

    MockERC721 = await ethers.getContractFactory('MockERC721');
    mockERC721 = await MockERC721.deploy('MNFT', 'MNFT');
    await mockERC721.deployed();

    MockV3 = await ethers.getContractFactory('MockV3Aggregator');
    // price decimals = 18, price = 1 * 10^18 (so 1 token = $1)
    mockV3 = await MockV3.deploy(18, ethers.utils.parseUnits('1', 18));
    await mockV3.deployed();

    // set price feeds for ETH (address(0)) and ERC20
    await nftAuction.connect(owner).setPriceFeed(ethers.constants.AddressZero, mockV3.address, 18);
    await nftAuction.connect(owner).setPriceFeed(mockERC20.address, mockV3.address, 18);
  });

  it('should create auction and accept ETH bid', async function () {
    // mint NFT to owner
    await mockERC721.mint(owner.address);
    const tokenId = 1;

    // approve and create auction
    await mockERC721.connect(owner).approve(nftAuction.address, tokenId);
    const startPriceUsd = ethers.utils.parseUnits('1', 18); // $1
    const duration = 60; // seconds
    const tokenAddress = ethers.constants.AddressZero; // ETH

    await expect(
      nftAuction.connect(owner).createAuction(mockERC721.address, tokenId, duration, startPriceUsd, tokenAddress)
    ).to.not.be.reverted;

    const nextId = await nftAuction.nextAuctionId();
    const auctionId = nextId.sub(1);

    // alice places ETH bid of 1 ETH (with price feed = 1 => $1)
    await nftAuction.connect(alice).placeBid(auctionId, 0, { value: ethers.utils.parseEther('1') });

    const auc = await nftAuction.auctions(auctionId);
    expect(auc.highestBidder).to.equal(alice.address);

    // increase time and end auction
    await ethers.provider.send('evm_increaseTime', [duration + 1]);
    await ethers.provider.send('evm_mine');

    await nftAuction.connect(owner).endAuction(auctionId);

    // NFT should be owned by alice
    expect(await mockERC721.ownerOf(tokenId)).to.equal(alice.address);
  });

  it('should accept ERC20 bids and refund previous bidder', async function () {
    // mint NFT to owner
    await mockERC721.mint(owner.address);
    const tokenId = 1;

    // approve and create auction (using ERC20 as bid token)
    await mockERC721.connect(owner).approve(nftAuction.address, tokenId);
    const startPriceUsd = ethers.utils.parseUnits('1', 18); // $1
    const duration = 60;
    const tokenAddress = mockERC20.address;

    await nftAuction.connect(owner).createAuction(mockERC721.address, tokenId, duration, startPriceUsd, tokenAddress);
    const nextId = await nftAuction.nextAuctionId();
    const auctionId = nextId.sub(1);

    // mint tokens to alice and bob
    await mockERC20.mint(alice.address, ethers.utils.parseUnits('10', 18));
    await mockERC20.mint(bob.address, ethers.utils.parseUnits('10', 18));

    // alice approves and bids 1 token
    await mockERC20.connect(alice).approve(nftAuction.address, ethers.utils.parseUnits('1', 18));
    await nftAuction.connect(alice).placeBid(auctionId, ethers.utils.parseUnits('1', 18));

    // bob outbids with 2 tokens
    await mockERC20.connect(bob).approve(nftAuction.address, ethers.utils.parseUnits('2', 18));
    await nftAuction.connect(bob).placeBid(auctionId, ethers.utils.parseUnits('2', 18));

    // alice should have been refunded 1 token
    const aliceBal = await mockERC20.balanceOf(alice.address);
    expect(aliceBal).to.equal(ethers.utils.parseUnits('10', 18));

    // end auction
    await ethers.provider.send('evm_increaseTime', [duration + 1]);
    await ethers.provider.send('evm_mine');

    await nftAuction.connect(owner).endAuction(auctionId);

    // check NFT owner is bob
    expect(await mockERC721.ownerOf(tokenId)).to.equal(bob.address);
  });
});
