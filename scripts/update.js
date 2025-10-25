const fs = require('fs').promises;
const path = require('path');
const { ethers, upgrades } = require('hardhat');

const OUT_DIR = path.join(__dirname, '..', 'deployments');
const OUT_FILE = path.join(OUT_DIR, 'nftauction.json');

async function loadJson() {
  const content = await fs.readFile(OUT_FILE, 'utf8');
  return JSON.parse(content);
}

async function saveJson(obj) {
  await fs.mkdir(OUT_DIR, { recursive: true });
  await fs.writeFile(OUT_FILE, JSON.stringify(obj, null, 2), 'utf8');
}

async function main() {
  const data = await loadJson();
  if (!data.proxy) throw new Error('proxy address not found in ' + OUT_FILE);
  const proxyAddress = data.proxy;
  console.log('Upgrading proxy at:', proxyAddress);

  // 如果你改了合约名（如 NFTAuctionV2），修改下面名称
  const NFTAuction = await ethers.getContractFactory('NFTAuction');
  const upgraded = await upgrades.upgradeProxy(proxyAddress, NFTAuction);
  await upgraded.deployed();

  const newImpl = await upgrades.erc1967.getImplementationAddress(upgraded.address);
  console.log('Upgraded. New implementation:', newImpl);

  // 更新文件
  data.implementation = newImpl;
  data.upgradedAt = new Date().toISOString();
  await saveJson(data);
  console.log('Updated deployment info to:', OUT_FILE);
}

main()
  .then(() => process.exit(0))
  .catch((err) => {
    console.error(err);
    process.exit(1);
  });