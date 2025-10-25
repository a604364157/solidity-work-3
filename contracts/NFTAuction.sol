// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import '@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol';
import '@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol';
import '@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol';
import "@openzeppelin/contracts-upgradeable/token/ERC721/ERC721Upgradeable.sol";
import "@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol";
import {AggregatorV3Interface} from '@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol';

contract NFTAuction is Initializable, OwnableUpgradeable, UUPSUpgradeable {
    struct Auction {
        address seller; // 卖家
        uint256 duration; // 拍卖持续时间（分钟）
        uint256 startPrice; // 起拍价（usd，18decimals）
        uint256 startTime; // 拍卖开始时间（时间戳）
        bool ended; // 拍卖是否结束
        address highestBidder; // 最高出价者
        uint256 highestBid; // 最高出价（最小单位）
        uint256 highestBidUsd; // 最高出价（usd，18decimals）
        address nftContract; // NFT合约地址
        uint256 tokenId; // NFT代币ID
        address tokenAddress; // 竞拍使用的代币地址
    }

    mapping(uint256 => Auction) public auctions; // 拍卖ID到拍卖详情的映射
    mapping(address => address) public priceFeeds; // token => Chainlink  (比如 ETH/USD 或 ERC20/USD)
    mapping(address => uint8) public tokenDecimals; // token => decimals，ETH 使用 18，address(0) 也设为 18
    uint256 public nextAuctionId; // 拍卖ID

    event NFTReceived(address operator, address from, uint256 tokenId, bytes data);

    /// @notice 初始化函数（替代 constructor）
    function initialize(address owner_) public initializer {
        __Ownable_init(msg.sender);
        __UUPSUpgradeable_init();
        if (owner_ != owner()) {
            transferOwnership(owner_);
        }
        // 默认把 ETH decimals 设置出来
        tokenDecimals[address(0)] = 18;
    }

    // 设置预言机和 token 小数
    function setPriceFeed(address token, address feed, uint8 decimals_) external onlyOwner {
        require(feed != address(0), 'feed required');
        priceFeeds[token] = feed;
        tokenDecimals[token] = decimals_;
    }

    /// @notice 创建竞拍
    function createAuction(
        address _nftAddress,
        uint256 _tokenId,
        uint256 _duration,
        uint256 _startPriceUsd,
        address _tokenAddress
    ) public onlyOwner {
        require(_duration > 10, 'Duration must be greater than 10seconds');
        require(_startPriceUsd > 0, 'Start price must be greater than 0');

        // 将NFT转移到合约地址
        IERC721(_nftAddress).transferFrom(msg.sender, address(this), _tokenId);

        auctions[nextAuctionId] = Auction({
            seller: msg.sender,
            duration: _duration,
            startPrice: _startPriceUsd,
            startTime: block.timestamp,
            ended: false,
            highestBidder: address(0),
            highestBid: 0,
            highestBidUsd: 0,
            nftContract: _nftAddress,
            tokenId: _tokenId,
            tokenAddress: _tokenAddress
        });
        nextAuctionId++;
    }

    /// @notice 参与竞拍
    /// 对于 ETH 出价：传入 _amount = 0，使用 msg.value
    /// 对于 ERC20 出价：传入 _amount（最小单位），并且事先 approve 给合约
    function placeBid(uint256 _auctionId, uint256 _amount) public payable {
        Auction storage auction = auctions[_auctionId];
        require(block.timestamp < auction.startTime + auction.duration, 'Auction has ended'); // 拍卖未结束

        uint256 amount;
        if (auction.tokenAddress == address(0)) {
            // 使用 ETH 出价
            amount = msg.value;
            require(amount >= auction.startPrice, 'Bid must be at least the start price'); // 出价必须高于起拍价
        } else {
            // 使用 ERC20 出价
            require(msg.value == 0, 'Do not send ETH for ERC20 bid');
            amount = _amount;
            require(amount > 0, 'Amount must be > 0');
            // 转入 ERC20 到合约
            require(
                IERC20(auction.tokenAddress).transferFrom(msg.sender, address(this), amount),
                'ERC20 transferFrom failed'
            );
        }
        // 需要有 price feed 才能折算 USD
        address feed = priceFeeds[auction.tokenAddress];
        require(feed != address(0), 'No price feed for token');
        uint256 usdValue = _getUsdValue(auction.tokenAddress, amount);
        require(usdValue >= auction.startPrice, 'Bid must be at least the start price in USD');
        require(usdValue > auction.highestBidUsd, 'There already is a higher or equal bid in USD');
        // 退还之前的最高出价（按其出价代币）
        if (auction.highestBidder != address(0)) {
            if (auction.tokenAddress == address(0)) {
                payable(auction.highestBidder).transfer(auction.highestBid);
            } else {
                require(
                    IERC20(auction.tokenAddress).transfer(auction.highestBidder, auction.highestBid),
                    'Refund failed'
                );
            }
        }

        // 更新最高出价和最高出价者
        auction.highestBid = msg.value;
        auction.highestBidder = msg.sender;
        auction.highestBidUsd = usdValue;
    }

    /// @notice 结束拍卖
    function endAuction(uint256 _auctionId) public {
        Auction storage auction = auctions[_auctionId];
        require(block.timestamp >= auction.startTime + auction.duration, 'Auction is still ongoing'); // 拍卖已结束
        require(!auction.ended, 'Auction has already been ended'); // 拍卖未结束

        auction.ended = true;

        // 如果有出价，转移NFT给最高出价者，并将资金转给卖家
        if (auction.highestBidder != address(0)) {
            IERC721(auction.nftContract).transferFrom(address(this), auction.highestBidder, auction.tokenId);
            if (auction.tokenAddress == address(0)) {
                payable(auction.seller).transfer(auction.highestBid);
            } else {
                require(
                    IERC20(auction.tokenAddress).transfer(auction.seller, auction.highestBid),
                    'Payout transfer failed'
                );
            }
        } else {
            // 如果没有出价，退还NFT给卖家
            IERC721(auction.nftContract).transferFrom(address(this), auction.seller, auction.tokenId);
        }
    }

    // Chainlink 价格获取并返回 USD 值（18 decimals）
    function _getUsdValue(address token, uint256 amount) internal view returns (uint256) {
        address feedAddr = priceFeeds[token];
        require(feedAddr != address(0), 'price feed not set');
        AggregatorV3Interface feed = AggregatorV3Interface(feedAddr);
        (, int256 price, , , ) = feed.latestRoundData();
        require(price > 0, 'invalid price');
        uint8 priceDecimals = feed.decimals();
        uint8 tDecimals = token == address(0) ? 18 : tokenDecimals[token];
        // 计算： usd(18) = amount * price / (10^tDecimals) * (10^(18 - priceDecimals))
        // 为避免溢出，先乘 price，再调整
        uint256 p = uint256(price);
        uint256 usd18 = (amount * p) / (10 ** tDecimals);
        if (priceDecimals < 18) {
            usd18 = usd18 * (10 ** (18 - priceDecimals));
        } else if (priceDecimals > 18) {
            usd18 = usd18 / (10 ** (priceDecimals - 18));
        }
        return usd18;
    }

    function onERC721Received(
        address operator,
        address from,
        uint256 tokenId,
        bytes calldata data
    ) external returns (bytes4) {
        emit NFTReceived(operator, from, tokenId, data);
        return this.onERC721Received.selector;
    }

    // UUPS 升级授权，仅 owner 可升级
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}

    // 为将来升级保留存储空间
    uint256[50] private __gap;
}
