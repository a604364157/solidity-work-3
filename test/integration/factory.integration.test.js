const { expect } = require('chai');
const { ethers } = require('hardhat');

describe('Factory + clone integration', function () {
  let owner;
  let NFTAuctionFactory, factory;
  let Cloner, cloner;
  let NFTAuction, nftImpl, cloneAddr, clone;
  let MockERC721;

  beforeEach(async function () {
    [owner] = await ethers.getSigners();

    // deploy factory (constructor deploys implementation internally)
    NFTAuctionFactory = await ethers.getContractFactory('NFTAuctionFactory');
    factory = await NFTAuctionFactory.deploy();
    await factory.deployed();

  const impl = await factory.implementation();
  expect(impl).to.not.equal(ethers.constants.AddressZero);

    // deploy cloner helper
    Cloner = await ethers.getContractFactory('Cloner');
    cloner = await Cloner.deploy();
    await cloner.deployed();

    // compute clone address via callStatic then perform clone
    cloneAddr = await cloner.callStatic.clone(impl);
    await cloner.clone(impl);

    // initialize clone as owner and check initialize works
    NFTAuction = await ethers.getContractFactory('NFTAuction');
    clone = NFTAuction.attach(cloneAddr);
    await clone.initialize(owner.address);

    // deploy mock NFT and create auction on clone
    MockERC721 = await ethers.getContractFactory('MockERC721');
    const mockNFT = await MockERC721.deploy('MNFT', 'MNFT');
    await mockNFT.deployed();

    await mockNFT.mint(owner.address);
    const tokenId = 1;
    await mockNFT.connect(owner).approve(clone.address, tokenId);

    const startPriceUsd = ethers.utils.parseUnits('1', 18);
    const duration = 60;
    await clone.createAuction(mockNFT.address, tokenId, duration, startPriceUsd, ethers.constants.AddressZero);

    const next = await clone.nextAuctionId();
    const auctionId = next.sub(1);
    expect((await clone.auctions(auctionId)).seller).to.equal(owner.address);
  });
});
