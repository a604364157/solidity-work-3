# NFTAuction 项目

## 概述
可升级的 NFT 拍卖系统（UUPS），支持 ETH 和任意 ERC20 出价，使用 Chainlink 价格预言机将出价折算为 USD 比较最高价。配套有工厂合约（Clones）用于快速创建拍卖实例；提供 Hardhat 脚本用于部署与升级

## 项目结构
- contracts/
  - NFTAuction.sol          — 可升级的拍卖合约
  - NFTAuctionFactory.sol   — 工厂合约
- scripts/
  - deploy.js               — 部署脚本
  - upgrade.js              — 升级脚本
- test/                     — 测试脚本
- hardhat.config.ts         — Hardhat 配置
- .env                      — 私有配置（勿提交）

## 功能说明
- 支持 ETH（address(0)）或任意 ERC20 作为拍卖代币。
- 使用 Chainlink Aggregator 将代币价折算为 USD（统一 18 decimals）用于比较最高出价。
- 拍卖合约为 UUPS 可升级实现（_authorizeUpgrade 由 owner 授权）。
- 工厂合约采用 minimal proxy（Clones）模式，快速部署并初始化拍卖实例。

## 依赖与安装
在项目根目录运行：
```bash
npm install --save-dev hardhat @nomicfoundation/hardhat-toolbox @openzeppelin/hardhat-upgrades dotenv @openzeppelin/contracts-upgradeable
npm install ethers
```

在项目根目录创建 `.env`（不要提交）：
```
SEPOLIA_RPC_URL="https://sepolia.infura.io/v3/YOUR_KEY_OR_ALCHEMY_URL"
PRIVATE_KEY="0xYOUR_PRIVATE_KEY"
ETHERSCAN_API_KEY="YOUR_ETHERSCAN_KEY"
```

## Sepolia 测试网部署与升级
1. 配置 `.env`（参见上文）。
2. 部署到 Sepolia：
   ```bash
   npx hardhat run scripts/deploy.js --network sepolia
   ```
   - 脚本会写入 `deployments/nftauction.json`（包含 network、proxy、implementation、owner、deployedAt）。
3. 升级 Proxy：
   - 修改合约、重新编译后运行：
     ```bash
     npx hardhat run scripts/upgrade.js --network sepolia
     ```
   - `upgrade.js` 会读取 `deployments/nftauction.json` 的 proxy 地址，执行 upgrade，并把新的 implementation 与 upgradedAt 写回 JSON。
4. 注意事项：
   - 部署后需为每个支持的代币（含 ETH 的 address(0)）调用 `setPriceFeed(token, feed, decimals)` 配置 Chainlink feed 与 token decimals。
   - ERC20 出价方必须先执行 `approve` 给目标拍卖合约地址。

## deployments/nftauction.json 示例
```json
{
  "network": "sepolia",
  "proxy": "0xProxyAddress",
  "implementation": "0xImplAddress",
  "owner": "0xOwnerAddress",
  "deployedAt": "2025-10-25T12:00:00.000Z",
  "upgradedAt": "2025-10-26T08:00:00.000Z"
}
```