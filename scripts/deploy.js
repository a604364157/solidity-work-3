const { ethers, upgrades } = require("hardhat");

async function main() {
  const proxyAddress = process.env.PROXY || "<YOUR_PROXY_ADDRESS>"; // 替换或通过环境变量传入
  if (proxyAddress === "<YOUR_PROXY_ADDRESS>") {
    throw new Error("请在脚本中设置 proxyAddress 或通过环境变量 PROXY 设置");
  }

  console.log("Upgrading proxy at:", proxyAddress);

  // NFTAuction 合约源码已更新并编译为新的实现
  const NFTAuctionV2 = await ethers.getContractFactory("NFTAuction"); // 若你改名为 NFTAuctionV2，请改为对应名称
  const upgraded = await upgrades.upgradeProxy(proxyAddress, NFTAuctionV2);
  await upgraded.deployed();

  const newImpl = await upgrades.erc1967.getImplementationAddress(upgraded.address);
  console.log("Proxy upgraded. Proxy address:", upgraded.address);
  console.log("New implementation address:", newImpl);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });