// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {ERC1155Holder} from "@openzeppelin/contracts/token/ERC1155/utils/ERC1155Holder.sol";
import {ReentrancyGuardTransientUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardTransientUpgradeable.sol";
import {SafeCast} from "@openzeppelin/contracts/utils/math/SafeCast.sol";
import {IERC1155} from "@openzeppelin/contracts/token/ERC1155/IERC1155.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {IERC2981} from "@openzeppelin/contracts/interfaces/IERC2981.sol";

import {BokkyPooBahsRedBlackTreeLibrary} from "./BokkyPooBahsRedBlackTreeLibrary.sol";

import {IBurnableToken} from "./interfaces/IBurnableToken.sol";
import {ISamWitchOrderBook} from "./interfaces/ISamWitchOrderBook.sol";
import {IComputeOptionMarket, IOptionSaleSettlement} from "./interfaces/IComputeOptionMarket.sol";

/// @title SamWitchOrderBook (SWOB)
/// @author Sam Witch (PaintSwap, Estfor Kingdom) & 0xDoubleSharp
/// @notice This efficient ERC1155 order book is an upgradeable UUPS proxy contract. It has functions for bulk placing
///         limit orders, cancelling limit orders, and claiming NFTs and tokens from filled or partially filled orders.
///         It suppports ERC2981 royalties, and optional dev & burn fees on successful trades.
contract SamWitchOrderBook is
  UUPSUpgradeable,
  OwnableUpgradeable,
  ERC1155Holder,
  ISamWitchOrderBook,
  ReentrancyGuardTransientUpgradeable
{
  using BokkyPooBahsRedBlackTreeLibrary for BokkyPooBahsRedBlackTreeLibrary.Tree;
  using BokkyPooBahsRedBlackTreeLibrary for BokkyPooBahsRedBlackTreeLibrary.Node;
  using SafeERC20 for IBurnableToken;

  // Preserve decoding of a linked tree-library error.
  error KeyCannotBeZero();
  error PrimarySaleToSeller();

  // constants
  uint16 private constant MAX_ORDERS_HIT = 500;
  uint8 private constant NUM_ORDERS_PER_SEGMENT = 4;

  uint256 private constant MAX_ORDER_ID = 1_099_511_627_776;

  uint256 private constant MAX_CLAIMABLE_ORDERS = 200;

  struct MarketInfo {
    uint64 expiry;
    uint64 tradingEnd;
    uint256 seriesCount;
  }

  struct RoyaltyInfo {
    address recipient;
    uint16 fee;
  }

  // slot_0
  address private _registry;

  // slot_1
  IBurnableToken private _coin;

  // slot_2
  address private _devAddr;
  uint16 private _devFee;
  uint8 private _burntFee;
  uint16 private _maxOrdersPerPrice;
  uint40 private _nextOrderId;

  // mappings
  mapping(address option => MarketInfo info) private _markets;
  mapping(address option => RoyaltyInfo info) private _royalties;
  mapping(bytes32 series => TokenIdInfo tokenIdInfo) private _tokenIdInfos;
  mapping(bytes32 series => BokkyPooBahsRedBlackTreeLibrary.Tree) private _asks;
  mapping(bytes32 series => BokkyPooBahsRedBlackTreeLibrary.Tree) private _bids;
  mapping(bytes32 series => mapping(uint256 price => bytes32[] segments)) private _asksAtPrice;
  mapping(bytes32 series => mapping(uint256 price => bytes32[] segments)) private _bidsAtPrice;
  ClaimableTokenInfo[MAX_ORDER_ID] private _tokenClaimables;

  // Per-order fill totals, reset before each matching pass. Fees are rounded per fill.
  uint256 private _matchedRoyalty;
  uint256 private _matchedDev;
  uint256 private _matchedBurn;
  uint256 private _takerLiquid;

  mapping(address option => bool) private _settlesPrimarySales;
  mapping(uint256 orderId => uint256 units) private _unsoldAskUnits;

  function bookVersion() external pure returns (uint256) {
    return 6;
  }

  /// @custom:oz-upgrades-unsafe-allow constructor
  constructor() {
    _disableInitializers();
  }

  /// @notice Initialize the contract as part of the proxy contract deployment
  /// @param registry_ Address authorized to register newly created option markets
  /// @param token The quote token
  /// @param devAddr The address to receive trade fees
  /// @param devFee The fee to send to the dev address (max 10%)
  /// @param burntFee The fee to burn (max 2.55%)
  /// @param maxOrdersPerPrice The maximum number of orders allowed at each price level
  function initialize(
    address registry_,
    address token,
    address devAddr,
    uint16 devFee,
    uint8 burntFee,
    uint16 maxOrdersPerPrice
  ) external initializer {
    __UUPSUpgradeable_init();
    __Ownable_init(_msgSender());
    __ReentrancyGuardTransient_init();

    setFees(devAddr, devFee, burntFee);
    require(registry_ != address(0) && token != address(0), ZeroAddress());
    _registry = registry_;
    _coin = IBurnableToken(token);

    // The max orders spans segments, so num segments = maxOrdersPrice / NUM_ORDERS_PER_SEGMENT
    setMaxOrdersPerPrice(maxOrdersPerPrice);
    _nextOrderId = 1;
  }

  function registerMarket(address option, uint64 tradingEnd) external override {
    if (_msgSender() != _registry) revert NotRegistry();
    if (option.code.length == 0 || _markets[option].expiry != 0) revert InvalidMarket();
    if (!IERC1155(option).supportsInterface(type(IERC1155).interfaceId)) revert NotERC1155();
    IComputeOptionMarket market = IComputeOptionMarket(option);
    uint64 expiry = market.expiry();
    uint256 count = market.seriesCount();
    if (count == 0 && market.slotCount() == 0) revert InvalidMarket();
    if (market.paymentToken() != address(_coin) || tradingEnd <= block.timestamp || tradingEnd > expiry) {
      revert InvalidMarket();
    }
    _markets[option] = MarketInfo(expiry, tradingEnd, count);
    _settlesPrimarySales[option] = IERC1155(option).supportsInterface(type(IOptionSaleSettlement).interfaceId);
    updateRoyaltyFee(option);
    emit MarketRegistered(option, expiry, tradingEnd);
  }

  function marketInfo(address option) external view returns (MarketInfo memory) {
    return _markets[option];
  }

  function registry() external view returns (address) {
    return _registry;
  }

  function quoteToken() external view returns (address) {
    return address(_coin);
  }

  function nextOrderId() external view override returns (uint40) {
    return _nextOrderId;
  }

  function _series(address option, uint256 tokenId) private pure returns (bytes32) {
    return keccak256(abi.encode(option, tokenId));
  }

  function _requireTrading(address option, uint256 tokenId) private view {
    MarketInfo storage info = _markets[option];
    if (info.expiry == 0) revert UnregisteredMarket(option);
    if (tokenId >= info.seriesCount) revert InvalidTokenId(tokenId);
    if (block.timestamp >= info.tradingEnd) revert TradingClosed(option);
  }

  /// @notice Place market order
  /// @param order market order to be placed
  function marketOrder(MarketOrder calldata order) external override nonReentrant {
    _requireTrading(order.option, order.tokenId);
    // Must fufill the order and be below the total cost (or above depending on the side)
    uint256 coinsToUs;
    uint256 coinsFromUs;
    address sender = _msgSender();

    uint256[] memory orderIdsPool = new uint256[](MAX_ORDERS_HIT);
    uint256[] memory quantitiesPool = new uint256[](MAX_ORDERS_HIT);

    uint256 cost = _makeMarketOrder(order, orderIdsPool, quantitiesPool);
    bool isBuy = order.side == OrderSide.Buy;
    (uint256 royalty, uint256 dev, uint256 burn) = (_matchedRoyalty, _matchedDev, _matchedBurn);
    if (isBuy) {
      require(cost <= order.totalCost, TotalCostConditionNotMet());

      coinsToUs = cost;
    } else {
      require(cost >= order.totalCost, TotalCostConditionNotMet());

      // Transfer tokens to the seller if any have sold
      coinsFromUs = _takerLiquid;
    }

    if (coinsToUs != 0) {
      _coin.safeTransferFrom(sender, address(this), coinsToUs);
    }

    if (coinsFromUs != 0) {
      _coin.safeTransfer(sender, coinsFromUs);
    }

    if (!isBuy) {
      uint256 primary = _escrowOptions(order.option, sender, order.tokenId, order.quantity);
      _activateTakerSale(order.option, order.tokenId, order.quantity, primary, orderIdsPool, quantitiesPool);
    } else {
      // Buying transfer the NFTs to the taker
      _safeTransferNFTsFromUs(order.option, sender, order.tokenId, order.quantity);
    }

    _sendFees(royalty, dev, burn, order.option);
  }

  /// @notice Place multiple limit orders in the order book
  /// @param orders Array of limit orders to be placed
  function limitOrders(LimitOrder[] calldata orders) public override nonReentrant {
    _limitOrders(orders);
  }

  /// @notice Cancel multiple orders in the order book
  /// @param orderIds Array of order IDs to be cancelled
  /// @param orders Information about the orders so that they can be found in the order book
  function cancelOrders(uint256[] calldata orderIds, CancelOrder[] calldata orders) public override nonReentrant {
    _cancelOrders(orderIds, orders);
  }

  /// @notice Cancel multiple orders and place multiple limit orders in the order book. Can be used to replace orders
  /// @param orderIds Array of order IDs to be cancelled
  /// @param orders Information about the orders so that they can be found in the order book
  /// @param newOrders Array of limit orders to be placed
  function cancelAndMakeLimitOrders(
    uint256[] calldata orderIds,
    CancelOrder[] calldata orders,
    LimitOrder[] calldata newOrders
  ) external override nonReentrant {
    _cancelOrders(orderIds, orders);
    _limitOrders(newOrders);
  }

  /// @notice Claim tokens associated with filled or partially filled orders.
  ///         Must be the maker of these orders.
  /// @param orderIds Array of order IDs from which to claim NFTs
  function claimTokens(uint256[] calldata orderIds) public override nonReentrant {
    _claimTokens(orderIds);
  }

  /// @notice Claim NFTs associated with filled or partially filled orders
  ///         Must be the maker of these orders.
  /// @param orderIds Array of order IDs from which to claim NFTs
  function claimNFTs(uint256[] calldata orderIds) external override nonReentrant {
    _claimNFTs(orderIds);
  }

  /// @notice Convience function to claim both tokens and nfts in filled or partially filled orders.
  ///         Must be the maker of these orders.
  /// @param coinOrderIds Array of order IDs from which to claim tokens
  /// @param nftOrderIds Array of order IDs from which to claim NFTs
  function claimAll(uint256[] calldata coinOrderIds, uint256[] calldata nftOrderIds) external override nonReentrant {
    require(coinOrderIds.length != 0 || nftOrderIds.length != 0, NothingToClaim());
    require(coinOrderIds.length + nftOrderIds.length <= MAX_CLAIMABLE_ORDERS, ClaimingTooManyOrders());

    if (coinOrderIds.length != 0) {
      _claimTokens(coinOrderIds);
    }

    if (nftOrderIds.length != 0) {
      _claimNFTs(nftOrderIds);
    }
  }

  /// @notice Updates royalty terms for one market. Assumes its token IDs share royalty terms.
  function updateRoyaltyFee(address option) public {
    if (_markets[option].expiry == 0) revert UnregisteredMarket(option);
    if (IERC1155(option).supportsInterface(type(IERC2981).interfaceId)) {
      (address recipient, uint256 fee) = IERC2981(option).royaltyInfo(0, 10000);
      _royalties[option] = RoyaltyInfo(recipient, SafeCast.toUint16(fee));
    } else {
      delete _royalties[option];
    }
  }

  /// @notice Get the amount of tokens claimable for these orders
  /// @param orderIds The order IDs of which to find the claimable tokens for
  function tokensClaimable(uint40[] calldata orderIds) external view override returns (uint256 amount) {
    for (uint256 i = 0; i < orderIds.length; ++i) {
      ClaimableTokenInfo storage claimableTokenInfo = _tokenClaimables[orderIds[i]];
      if (!claimableTokenInfo.isNFT) {
        amount += claimableTokenInfo.amount;
      }
    }
  }

  /// @notice Get the amount of NFTs claimable for these orders
  /// @param orderIds The order IDs to get the claimable NFTs for
  function nftsClaimable(uint40[] calldata orderIds) external view override returns (uint256[] memory amounts) {
    amounts = new uint256[](orderIds.length);
    for (uint256 i = 0; i < orderIds.length; ++i) {
      ClaimableTokenInfo storage claimableTokenInfo = _tokenClaimables[orderIds[i]];
      if (claimableTokenInfo.isNFT) {
        amounts[i] = claimableTokenInfo.amount;
      }
    }
  }

  /// @notice Get the token ID info for a specific token ID
  /// @param tokenId The token ID to get the info for
  function getTokenIdInfo(address option, uint256 tokenId) external view override returns (TokenIdInfo memory) {
    return _tokenIdInfos[_series(option, tokenId)];
  }

  /// @notice A registered market announces an immutable offer created during minting.
  function registerOffer(uint256 tokenId) external {
    MarketInfo storage info = _markets[msg.sender];
    if (info.expiry == 0) revert UnregisteredMarket(msg.sender);
    if (tokenId != info.seriesCount) revert InvalidTokenId(tokenId);
    info.seriesCount = tokenId + 1;
    _tokenIdInfos[_series(msg.sender, tokenId)] = TokenIdInfo(1, 1);
  }

  function getClaimableTokenInfo(uint40 orderId) external view override returns (ClaimableTokenInfo memory) {
    return _tokenClaimables[orderId];
  }

  /// @notice Get the highest bid for a specific token ID
  /// @param tokenId The token ID to get the highest bid for
  function getHighestBid(address option, uint256 tokenId) public view override returns (uint72) {
    return _bids[_series(option, tokenId)].last();
  }

  /// @notice Get the lowest ask for a specific token ID
  /// @param tokenId The token ID to get the lowest ask for
  function getLowestAsk(address option, uint256 tokenId) public view override returns (uint72) {
    return _asks[_series(option, tokenId)].first();
  }

  /// @notice Get the order book entry for a specific order ID
  /// @param side The side of the order book to get the order from
  /// @param tokenId The token ID to get the order for
  /// @param price The price level to get the order for
  function getNode(
    OrderSide side,
    address option,
    uint256 tokenId,
    uint72 price
  ) external view override returns (BokkyPooBahsRedBlackTreeLibrary.Node memory) {
    bytes32 series = _series(option, tokenId);
    if (side == OrderSide.Buy) {
      return _bids[series].getNode(price);
    } else {
      return _asks[series].getNode(price);
    }
  }

  /// @notice Check if the node exists
  /// @param side The side of the order book to get the order from
  /// @param tokenId The token ID to get the order for
  /// @param price The price level to get the order for
  function nodeExists(
    OrderSide side,
    address option,
    uint256 tokenId,
    uint72 price
  ) external view override returns (bool) {
    bytes32 series = _series(option, tokenId);
    if (side == OrderSide.Buy) {
      return _bids[series].exists(price);
    } else {
      return _asks[series].exists(price);
    }
  }

  /// @notice Get all orders at a specific price level
  /// @param side The side of the order book to get orders from
  /// @param tokenId The token ID to get orders for
  /// @param price The price level to get orders for
  function allOrdersAtPrice(
    OrderSide side,
    address option,
    uint256 tokenId,
    uint72 price
  ) external view override returns (Order[] memory) {
    bytes32 series = _series(option, tokenId);
    if (side == OrderSide.Buy) {
      return _allOrdersAtPriceSide(_bidsAtPrice[series][price], _bids[series], price);
    } else {
      return _allOrdersAtPriceSide(_asksAtPrice[series][price], _asks[series], price);
    }
  }

  struct LimitTotals {
    uint256 dev;
    uint256 burn;
    uint256 coinsToUs;
    uint256 coinsFromUs;
    uint256 nftLengthFromUs;
    uint40 currentOrderId;
  }

  function _limitOrders(LimitOrder[] calldata orders) private {
    LimitTotals memory totals;
    address[] memory nftOptionsFromUs = new address[](orders.length);
    uint256[] memory nftIdsFromUs = new uint256[](orders.length);
    uint256[] memory nftAmountsFromUs = new uint256[](orders.length);
    uint256[] memory royaltyAmounts = new uint256[](orders.length);
    address sender = _msgSender();

    // Reuse this array in all the orders
    uint256[] memory orderIdsPool = new uint256[](MAX_ORDERS_HIT);
    uint256[] memory quantitiesPool = new uint256[](MAX_ORDERS_HIT);

    // read the next order ID so we can increment in memory
    totals.currentOrderId = _nextOrderId;
    for (uint256 i = 0; i < orders.length; ++i) {
      LimitOrder calldata limitOrder = orders[i];
      _requireTrading(limitOrder.option, limitOrder.tokenId);
      (uint24 quantityAddedToBook, uint24 failedQuantity, uint256 cost) = _makeLimitOrder(
        totals.currentOrderId,
        limitOrder,
        orderIdsPool,
        quantitiesPool
      );
      if (quantityAddedToBook != 0) {
        ++totals.currentOrderId;
      }

      if (cost != 0) {
        (uint256 royaltyOrder, uint256 devOrder, uint256 burnOrder) = (_matchedRoyalty, _matchedDev, _matchedBurn);
        royaltyAmounts[i] = royaltyOrder;
        totals.dev += devOrder;
        totals.burn += burnOrder;
      }

      if (limitOrder.side == OrderSide.Buy) {
        totals.coinsToUs += cost + uint256(limitOrder.price) * quantityAddedToBook;
        if (cost != 0) {
          // Transfer the NFTs taken from the order book straight to the taker
          nftOptionsFromUs[totals.nftLengthFromUs] = limitOrder.option;
          nftIdsFromUs[totals.nftLengthFromUs] = limitOrder.tokenId;
          nftAmountsFromUs[totals.nftLengthFromUs] =
            uint256(limitOrder.quantity) -
            quantityAddedToBook -
            failedQuantity;
          ++totals.nftLengthFromUs;
        }
      } else {
        uint256 amount = limitOrder.quantity - failedQuantity;
        if (amount != 0) {
          uint256 primary = _escrowOptions(limitOrder.option, sender, limitOrder.tokenId, amount);
          uint256 restingPrimary = primary < quantityAddedToBook ? primary : quantityAddedToBook;
          if (restingPrimary != 0) _unsoldAskUnits[totals.currentOrderId - 1] = restingPrimary;
          _activateTakerSale(
            limitOrder.option,
            limitOrder.tokenId,
            amount - quantityAddedToBook,
            primary - restingPrimary,
            orderIdsPool,
            quantitiesPool
          );
        }

        // Transfer tokens to the seller if any have sold
        totals.coinsFromUs += _takerLiquid;
      }
    }

    // update the state if any orders were added to the book
    if (totals.currentOrderId != _nextOrderId) {
      _nextOrderId = totals.currentOrderId;
    }

    if (totals.coinsToUs != 0) {
      _coin.safeTransferFrom(sender, address(this), totals.coinsToUs);
    }

    if (totals.coinsFromUs != 0) {
      _coin.safeTransfer(sender, totals.coinsFromUs);
    }

    if (totals.nftLengthFromUs != 0) {
      for (uint256 i = 0; i < totals.nftLengthFromUs; ++i) {
        _safeTransferNFTsFromUs(nftOptionsFromUs[i], sender, nftIdsFromUs[i], nftAmountsFromUs[i]);
      }
    }

    _sendFees(0, totals.dev, totals.burn, address(0));
    for (uint256 i = 0; i < orders.length; ++i) {
      if (royaltyAmounts[i] != 0) _sendFees(royaltyAmounts[i], 0, 0, orders[i].option);
    }
  }

  /// @notice Cancel multiple orders in the order book
  /// @param orderIds Array of order IDs to be cancelled
  /// @param orders Information about the orders so that they can be found in the order book
  function _cancelOrders(uint256[] calldata orderIds, CancelOrder[] calldata orders) private {
    require(orderIds.length == orders.length, LengthMismatch());

    address sender = _msgSender();

    uint256 coinsFromUs = 0;
    uint256 numberOfOrders = orderIds.length;
    for (uint256 i = 0; i < numberOfOrders; ++i) {
      CancelOrder calldata cancelOrder = orders[i];
      (OrderSide side, uint256 tokenId, uint72 price) = (cancelOrder.side, cancelOrder.tokenId, cancelOrder.price);
      bytes32 series = _series(cancelOrder.option, tokenId);

      if (side == OrderSide.Buy) {
        uint256 quantity = _cancelOrdersSide(orderIds[i], price, _bidsAtPrice[series][price], _bids[series]);
        // Send the remaining token back to them
        coinsFromUs += quantity * price;
      } else {
        uint256 quantity = _cancelOrdersSide(orderIds[i], price, _asksAtPrice[series][price], _asks[series]);
        // Send the remaining NFTs back to them
        uint256 primary = _unsoldAskUnits[orderIds[i]];
        delete _unsoldAskUnits[orderIds[i]];
        _releaseOptions(cancelOrder.option, sender, tokenId, quantity, primary);
      }
    }

    emit OrdersCancelled(sender, orderIds);

    // Transfer tokens if there are any to send
    if (coinsFromUs != 0) {
      _coin.safeTransfer(sender, coinsFromUs);
    }
  }

  function _claimTokens(uint256[] calldata orderIds) private {
    require(orderIds.length <= MAX_CLAIMABLE_ORDERS, ClaimingTooManyOrders());
    uint256 amount;
    for (uint256 i = 0; i < orderIds.length; ++i) {
      uint40 orderId = SafeCast.toUint40(orderIds[i]);
      ClaimableTokenInfo storage claimableTokenInfo = _tokenClaimables[orderId];
      if (claimableTokenInfo.isNFT) revert WrongClaimType();
      uint256 claimableAmount = claimableTokenInfo.amount;
      require(claimableAmount != 0, NothingToClaim());
      require(claimableTokenInfo.maker == _msgSender(), NotMaker());

      claimableTokenInfo.amount = 0;
      amount += claimableAmount;
    }

    require(amount != 0, NothingToClaim());
    _coin.safeTransfer(_msgSender(), amount);
    emit ClaimedTokens(_msgSender(), orderIds, amount);
  }

  function _claimNFTs(uint256[] calldata orderIds) private {
    require(orderIds.length <= MAX_CLAIMABLE_ORDERS, ClaimingTooManyOrders());
    require(orderIds.length != 0, NothingToClaim());

    uint256[] memory nftAmountsFromUs = new uint256[](orderIds.length);
    uint256[] memory tokenIds = new uint256[](orderIds.length);
    address[] memory options = new address[](orderIds.length);
    for (uint256 i = 0; i < tokenIds.length; ++i) {
      uint40 orderId = SafeCast.toUint40(orderIds[i]);
      ClaimableTokenInfo storage claimableTokenInfo = _tokenClaimables[orderId];
      if (!claimableTokenInfo.isNFT) revert WrongClaimType();
      uint256 tokenId = claimableTokenInfo.tokenId;
      tokenIds[i] = tokenId;
      options[i] = claimableTokenInfo.option;
      uint256 claimableAmount = claimableTokenInfo.amount;
      require(claimableAmount != 0, NothingToClaim());
      require(_tokenClaimables[orderId].maker == _msgSender(), NotMaker());

      nftAmountsFromUs[i] = claimableAmount;
      _tokenClaimables[orderId].amount = 0;
    }

    for (uint256 i = 0; i < orderIds.length; ++i) {
      _safeTransferNFTsFromUs(options[i], _msgSender(), tokenIds[i], nftAmountsFromUs[i]);
    }
    emit ClaimedNFTs(_msgSender(), orderIds, options, tokenIds, nftAmountsFromUs);
  }

  function _takeFromOrderBookSide(
    address option,
    bytes32 series,
    uint72 price,
    uint24 quantity,
    uint256[] memory orderIdsPool,
    uint256[] memory quantitiesPool,
    OrderSide side, // which side are you taking from
    mapping(bytes32 series => mapping(uint256 price => bytes32[] segments)) storage segmentsAtPrice,
    mapping(bytes32 series => BokkyPooBahsRedBlackTreeLibrary.Tree) storage tree
  ) private returns (uint24 quantityRemaining, uint256 cost) {
    quantityRemaining = quantity;

    // reset the size
    assembly ("memory-safe") {
      mstore(orderIdsPool, MAX_ORDERS_HIT)
      mstore(quantitiesPool, MAX_ORDERS_HIT)
    }

    bool isTakingFromBuy = side == OrderSide.Buy;
    uint256 numberOfOrders;
    while (quantityRemaining != 0) {
      uint72 bestPrice = isTakingFromBuy ? tree[series].last() : tree[series].first();
      if (bestPrice == 0 || (isTakingFromBuy ? bestPrice < price : bestPrice > price)) {
        // No more orders left
        break;
      }

      // Loop through all at this order
      uint256 numSegmentsFullyConsumed = 0;
      bytes32[] storage segments = segmentsAtPrice[series][bestPrice];
      BokkyPooBahsRedBlackTreeLibrary.Node storage node = tree[series].getNode(bestPrice);

      bool eatIntoLastOrder;
      uint256 numOrdersWithinLastSegmentFullyConsumed;
      bytes32 segment;
      uint256 lastSegment;
      for (uint256 i = node.tombstoneOffset; i < segments.length && quantityRemaining != 0; ++i) {
        lastSegment = i;
        segment = segments[i];
        uint256 numOrdersWithinSegmentConsumed;
        bool wholeSegmentConsumed;
        for (uint256 offset; offset < NUM_ORDERS_PER_SEGMENT && quantityRemaining != 0; ++offset) {
          uint256 remainingSegment = uint256(segment >> (offset * 64));
          uint40 orderId = uint40(remainingSegment);
          if (orderId == 0) {
            // Check if there are any order left in this segment
            if (remainingSegment != 0) {
              // Skip this order in the segment as it's been deleted
              ++numOrdersWithinLastSegmentFullyConsumed;
              continue;
            } else {
              break;
            }
          }
          uint24 quantityL3 = uint24(uint256(segment >> (offset * 64 + 40)));
          uint256 quantityNFTClaimable = 0;
          if (quantityRemaining >= quantityL3) {
            // Consume this whole order
            quantityRemaining -= quantityL3;
            // Is the last one in the segment being fully consumed?
            wholeSegmentConsumed = offset == NUM_ORDERS_PER_SEGMENT - 1;
            ++numOrdersWithinSegmentConsumed;
            quantityNFTClaimable = quantityL3;
          } else {
            // Eat into the order
            segment = bytes32(
              (uint256(segment) & ~(uint256(0xffffff) << (offset * 64 + 40))) |
                (uint256(quantityL3 - quantityRemaining) << (offset * 64 + 40))
            );
            quantityNFTClaimable = quantityRemaining;
            quantityRemaining = 0;
            eatIntoLastOrder = true;
          }
          uint256 tradeCost = quantityNFTClaimable * bestPrice;
          cost += tradeCost;

          (uint256 royalty, uint256 dev, uint256 burn) = _calcFees(tradeCost, option);
          _matchedRoyalty += royalty;
          _matchedDev += dev;
          _matchedBurn += burn;
          uint256 liquid = tradeCost - royalty - dev - burn;
          ClaimableTokenInfo storage claimableTokenInfo = _tokenClaimables[orderId];
          if (isTakingFromBuy) {
            claimableTokenInfo.amount += uint80(quantityNFTClaimable);
            _takerLiquid += liquid;
          } else {
            claimableTokenInfo.amount += uint80(liquid);
            uint256 primary = _unsoldAskUnits[orderId];
            uint256 resale = quantityL3 - primary;
            if (quantityNFTClaimable > resale) {
              uint256 sold = quantityNFTClaimable - resale;
              address seller = claimableTokenInfo.maker;
              if (seller == _msgSender()) revert PrimarySaleToSeller();
              _unsoldAskUnits[orderId] = primary - sold;
              IOptionSaleSettlement(option).activateOptions(seller, claimableTokenInfo.tokenId, sold);
            }
          }

          orderIdsPool[numberOfOrders] = orderId;
          quantitiesPool[numberOfOrders] = quantityNFTClaimable;
          ++numberOfOrders;

          require(numberOfOrders < MAX_ORDERS_HIT, TooManyOrdersHit());
        }

        if (wholeSegmentConsumed) {
          ++numSegmentsFullyConsumed;
          numOrdersWithinLastSegmentFullyConsumed = 0;
        } else {
          numOrdersWithinLastSegmentFullyConsumed += numOrdersWithinSegmentConsumed;
          if (eatIntoLastOrder) {
            break;
          }
        }
      }

      if (numSegmentsFullyConsumed != 0) {
        uint256 tombstoneOffset = node.tombstoneOffset;
        tree[series].edit(bestPrice, uint32(numSegmentsFullyConsumed));

        // Consumed all orders at this price level, so remove it from the tree
        if (numSegmentsFullyConsumed == segments.length - tombstoneOffset) {
          tree[series].remove(bestPrice); // TODO: A ranged delete would be nice
        }
      }

      if (eatIntoLastOrder || numOrdersWithinLastSegmentFullyConsumed != 0) {
        // This segment wasn't completely filled before
        if (numOrdersWithinLastSegmentFullyConsumed != 0) {
          for (uint256 i; i < numOrdersWithinLastSegmentFullyConsumed; ++i) {
            segment &= _clearOrderMask(i);
          }
        }
        if (uint256(segment) == 0) {
          // All orders in the segment are consumed, delete from tree
          tree[series].remove(bestPrice);
        }

        segments[lastSegment] = segment;

        if (eatIntoLastOrder) {
          break;
        }
      }
    }
    if (numberOfOrders != 0) {
      assembly ("memory-safe") {
        mstore(orderIdsPool, numberOfOrders)
        mstore(quantitiesPool, numberOfOrders)
      }

      emit OrdersMatched(_msgSender(), orderIdsPool, quantitiesPool);
    }
  }

  function _takeFromOrderBook(
    OrderSide side,
    address option,
    bytes32 series,
    uint72 price,
    uint24 quantity,
    uint256[] memory orderIdsPool,
    uint256[] memory quantitiesPool
  ) private returns (uint24 quantityRemaining, uint256 cost) {
    _matchedRoyalty = 0;
    _matchedDev = 0;
    _matchedBurn = 0;
    _takerLiquid = 0;
    // Take as much as possible from the order book
    if (side == OrderSide.Buy) {
      (quantityRemaining, cost) = _takeFromOrderBookSide(
        option,
        series,
        price,
        quantity,
        orderIdsPool,
        quantitiesPool,
        OrderSide.Sell,
        _asksAtPrice,
        _asks
      );
    } else {
      (quantityRemaining, cost) = _takeFromOrderBookSide(
        option,
        series,
        price,
        quantity,
        orderIdsPool,
        quantitiesPool,
        OrderSide.Buy,
        _bidsAtPrice,
        _bids
      );
    }
  }

  function _allOrdersAtPriceSide(
    bytes32[] storage segments,
    BokkyPooBahsRedBlackTreeLibrary.Tree storage tree,
    uint72 price
  ) private view returns (Order[] memory orders) {
    if (!tree.exists(price)) {
      return orders;
    }
    BokkyPooBahsRedBlackTreeLibrary.Node storage node = tree.getNode(price);
    uint256 tombstoneOffset = node.tombstoneOffset;

    uint256 numInSegmentDeleted;
    {
      uint256 segment = uint256(segments[tombstoneOffset]);
      for (uint256 offset; offset < NUM_ORDERS_PER_SEGMENT; ++offset) {
        uint256 remainingSegment = uint64(segment >> (offset * 64));
        uint64 order = uint64(remainingSegment);
        if (order == 0) {
          ++numInSegmentDeleted;
        } else {
          break;
        }
      }
    }

    orders = new Order[]((segments.length - tombstoneOffset) * NUM_ORDERS_PER_SEGMENT - numInSegmentDeleted);
    uint256 numberOfEntries;
    for (uint256 i = numInSegmentDeleted; i < orders.length + numInSegmentDeleted; ++i) {
      uint256 segment = uint256(segments[i / NUM_ORDERS_PER_SEGMENT + tombstoneOffset]);
      uint256 offset = i % NUM_ORDERS_PER_SEGMENT;
      uint40 id = uint40(segment >> (offset * 64));
      if (id != 0) {
        uint24 quantity = uint24(segment >> (offset * 64 + 40));
        orders[numberOfEntries] = Order(_tokenClaimables[id].maker, quantity, id);
        ++numberOfEntries;
      }
    }

    assembly ("memory-safe") {
      mstore(orders, numberOfEntries)
    }
  }

  function _cancelOrdersSide(
    uint256 orderId,
    uint72 price,
    bytes32[] storage segments,
    BokkyPooBahsRedBlackTreeLibrary.Tree storage tree
  ) private returns (uint24 quantity) {
    // Loop through all of them until we hit ours.
    if (!tree.exists(price)) {
      revert OrderNotFoundInTree(orderId, price);
    }

    BokkyPooBahsRedBlackTreeLibrary.Node storage node = tree.getNode(price);
    uint256 tombstoneOffset = node.tombstoneOffset;

    (uint256 index, uint256 offset) = _find(segments, tombstoneOffset, segments.length, orderId);
    if (index == type(uint).max) {
      revert OrderNotFound(orderId, price);
    }
    quantity = uint24(uint256(segments[index]) >> (offset * 64 + 40));
    _cancelOrder(segments, price, index, offset, tombstoneOffset, tree);
  }

  function _makeMarketOrder(
    MarketOrder calldata order,
    uint256[] memory orderIdsPool,
    uint256[] memory quantitiesPool
  ) private returns (uint256 cost) {
    require(order.quantity != 0, NoQuantity());

    bytes32 series = _series(order.option, order.tokenId);
    uint128 tick = _tokenIdInfos[series].tick;

    require(tick != 0, TokenDoesntExist(order.tokenId));

    uint24 quantityRemaining;
    uint72 price = order.side == OrderSide.Buy ? type(uint72).max : 0;
    (quantityRemaining, cost) = _takeFromOrderBook(
      order.side,
      order.option,
      series,
      price,
      order.quantity,
      orderIdsPool,
      quantitiesPool
    );

    require(quantityRemaining == 0, FailedToTakeFromBook(_msgSender(), order.side, order.tokenId, quantityRemaining));
  }

  function _makeLimitOrder(
    uint40 newOrderId,
    LimitOrder calldata limitOrder,
    uint256[] memory orderIdsPool,
    uint256[] memory quantitiesPool
  ) private returns (uint24 quantityAddedToBook, uint24 failedQuantity, uint256 cost) {
    require(limitOrder.quantity != 0, NoQuantity());
    require(limitOrder.price != 0, PriceZero());

    bytes32 series = _series(limitOrder.option, limitOrder.tokenId);
    TokenIdInfo memory tokenInfo = _tokenIdInfos[series];
    uint128 tick = tokenInfo.tick;

    require(tick != 0, TokenDoesntExist(limitOrder.tokenId));
    require(limitOrder.price % tick == 0, PriceNotMultipleOfTick(tick));

    uint24 quantityRemaining;
    (quantityRemaining, cost) = _takeFromOrderBook(
      limitOrder.side,
      limitOrder.option,
      series,
      limitOrder.price,
      limitOrder.quantity,
      orderIdsPool,
      quantitiesPool
    );

    // Add the rest to the order book if has the minimum required, in order to keep order books healthy
    if (quantityRemaining >= tokenInfo.minQuantity) {
      quantityAddedToBook = quantityRemaining;
      _addToBook(
        newOrderId,
        tick,
        limitOrder.side,
        limitOrder.option,
        limitOrder.tokenId,
        limitOrder.price,
        quantityAddedToBook
      );
    } else if (quantityRemaining != 0) {
      failedQuantity = quantityRemaining;
      emit FailedToAddToBook(
        _msgSender(),
        limitOrder.side,
        limitOrder.option,
        limitOrder.tokenId,
        limitOrder.price,
        failedQuantity
      );
    }
  }

  function _addToBookSide(
    mapping(uint256 price => bytes32[]) storage segmentsPriceMap,
    BokkyPooBahsRedBlackTreeLibrary.Tree storage tree,
    uint72 price,
    uint256 orderId,
    uint256 quantity,
    int128 tick // -1 for buy, +1 for sell
  ) private returns (uint72) {
    // Add to the bids section
    if (!tree.exists(price)) {
      tree.insert(price);
    } else {
      uint256 tombstoneOffset = tree.getNode(price).tombstoneOffset;
      // Check if this would go over the max number of orders allowed at this price level
      bool lastSegmentFilled = uint256(
        segmentsPriceMap[price][segmentsPriceMap[price].length - 1] >> ((NUM_ORDERS_PER_SEGMENT - 1) * 64)
      ) != 0;

      // Check if last segment is full
      if (
        (segmentsPriceMap[price].length - tombstoneOffset) * NUM_ORDERS_PER_SEGMENT >= _maxOrdersPerPrice &&
        lastSegmentFilled
      ) {
        // Loop until we find a suitable place to put this
        while (true) {
          price = SafeCast.toUint72(uint128(int128(uint128(price)) + tick));
          if (!tree.exists(price)) {
            tree.insert(price);
            break;
          } else if (
            (segmentsPriceMap[price].length - tombstoneOffset) * NUM_ORDERS_PER_SEGMENT < _maxOrdersPerPrice ||
            uint256(
              segmentsPriceMap[price][segmentsPriceMap[price].length - 1] >> ((NUM_ORDERS_PER_SEGMENT - 1) * 64)
            ) ==
            0
          ) {
            // There are segments available at this price level or the last segment is not filled yet
            break;
          }
        }
      }
    }

    // Read last one. Decide if we can add to the existing segment or if we need to add a new segment
    bytes32[] storage segments = segmentsPriceMap[price];
    bool pushToEnd = true;
    if (segments.length != 0) {
      bytes32 lastSegment = segments[segments.length - 1];
      // Are there are free entries in this segment
      for (uint256 offset = 0; offset < NUM_ORDERS_PER_SEGMENT; ++offset) {
        uint256 remainingSegment = uint256(lastSegment >> (offset * 64));
        if (remainingSegment == 0) {
          // Found free entry one, so add to an existing segment
          bytes32 newSegment = lastSegment |
            (bytes32(orderId) << (offset * 64)) |
            (bytes32(quantity) << (offset * 64 + 40));
          segments[segments.length - 1] = newSegment;
          pushToEnd = false;
          break;
        }
      }
    }

    if (pushToEnd) {
      bytes32 segment = bytes32(orderId) | (bytes32(quantity) << 40);
      segments.push(segment);
    }

    return price;
  }

  function _addToBook(
    uint40 newOrderId,
    uint128 tick,
    OrderSide side,
    address option,
    uint256 tokenId,
    uint72 price,
    uint24 quantity
  ) private {
    _tokenClaimables[newOrderId] = ClaimableTokenInfo({
      maker: _msgSender(),
      amount: 0,
      option: option,
      tokenId: tokenId,
      isNFT: side == OrderSide.Buy
    });

    // Price can update if the price level is at capacity
    bytes32 series = _series(option, tokenId);
    if (side == OrderSide.Buy) {
      price = _addToBookSide(_bidsAtPrice[series], _bids[series], price, newOrderId, quantity, -int128(tick));
    } else {
      price = _addToBookSide(_asksAtPrice[series], _asks[series], price, newOrderId, quantity, int128(tick));
    }
    emit AddedToBook(_msgSender(), side, newOrderId, option, tokenId, price, quantity);
  }

  function _calcFee(uint256 cost, address option) private view returns (uint256 fees) {
    (uint256 royalty, uint256 dev, uint256 burn) = _calcFees(cost, option);
    fees = royalty + dev + burn;
  }

  function _calcFees(uint256 cost, address option) private view returns (uint256 royalty, uint256 dev, uint256 burn) {
    royalty = (cost * _royalties[option].fee) / 10000;
    dev = (cost * _devFee) / 10000;
    burn = (cost * _burntFee) / 10000;
  }

  function _sendFees(uint256 royalty, uint256 dev, uint256 burn, address option) private {
    if (royalty != 0) {
      _coin.safeTransfer(_royalties[option].recipient, royalty);
    }

    if (dev != 0) {
      _coin.safeTransfer(_devAddr, dev);
    }

    if (burn != 0) {
      _coin.burn(burn);
    }
  }

  function _find(
    bytes32[] storage segments,
    uint256 begin,
    uint256 end,
    uint256 value
  ) private view returns (uint256 mid, uint256 offset) {
    while (begin < end) {
      mid = begin + (end - begin) / 2;
      uint256 segment = uint256(segments[mid]);
      offset = 0;

      for (uint256 i = 0; i < NUM_ORDERS_PER_SEGMENT; ++i) {
        uint40 id = uint40(segment >> (offset * 8));
        if (id == value) {
          return (mid, i); // Return the index where the ID is found
        } else if (id < value) {
          offset = offset + 8; // Move to the next segment
        } else {
          break; // Break if the searched value is smaller, as it's a binary search
        }
      }

      if (offset == NUM_ORDERS_PER_SEGMENT * 8) {
        begin = mid + 1;
      } else {
        end = mid;
      }
    }

    return (type(uint).max, type(uint).max); // ID not found in any segment of the segment data
  }

  function _cancelOrder(
    bytes32[] storage segments,
    uint72 price,
    uint256 index,
    uint256 offset,
    uint256 tombstoneOffset,
    BokkyPooBahsRedBlackTreeLibrary.Tree storage tree
  ) private {
    bytes32 segment = segments[index];
    uint40 orderId = uint40(uint256(segment) >> (offset * 64));

    require(_tokenClaimables[orderId].maker == _msgSender(), NotMaker());

    bool isFinalSegment = index == segments.length - 1;
    bool isOnlyOrderInSegment = (segment & ~(bytes32(uint(0xffffffffffffffff)) << (offset * 64))) == 0;
    if (isFinalSegment && isOnlyOrderInSegment) {
      // If there is only one order in this final segment then remove the segment
      segments.pop();
      // There are no other segments so remove the price level
      if (segments.length == tombstoneOffset) {
        tree.remove(price);
      }
    } else {
      uint256 flattenedIndexToRemove = index * NUM_ORDERS_PER_SEGMENT + offset;

      // Although this is called next, it also acts as the "last" used later
      uint256 nextSegmentIndex = flattenedIndexToRemove / NUM_ORDERS_PER_SEGMENT;
      uint256 nextOffsetIndex = flattenedIndexToRemove % NUM_ORDERS_PER_SEGMENT;
      // Shift orders cross-segments.
      // This does all except the last order
      // TODO: For offset 0, 1, 2 we can shift the whole elements of the segment in 1 go.
      uint256 totalOrders = segments.length * NUM_ORDERS_PER_SEGMENT - 1;
      for (uint256 i = flattenedIndexToRemove; i < totalOrders; ++i) {
        nextSegmentIndex = (i + 1) / NUM_ORDERS_PER_SEGMENT;
        nextOffsetIndex = (i + 1) % NUM_ORDERS_PER_SEGMENT;

        bytes32 currentOrNextSegment = segments[nextSegmentIndex];

        uint256 currentSegmentIndex = i / NUM_ORDERS_PER_SEGMENT;
        uint256 currentOffsetIndex = i % NUM_ORDERS_PER_SEGMENT;

        bytes32 currentSegment = segments[currentSegmentIndex];
        uint256 nextOrder = uint64(uint256(currentOrNextSegment >> (nextOffsetIndex * 64)));
        if (nextOrder == 0) {
          // There are no more orders left, reset back to the currently iterated order as the last
          nextSegmentIndex = currentSegmentIndex;
          nextOffsetIndex = currentOffsetIndex;
          break;
        }

        // Clear the current order and set it with the shifted order
        currentSegment &= _clearOrderMask(currentOffsetIndex);
        currentSegment |= bytes32(nextOrder) << (currentOffsetIndex * 64);
        segments[currentSegmentIndex] = currentSegment;
      }
      // Only pop if the next offset is 0 which means there is only 1 order left in that segment (at the start)
      if (nextOffsetIndex == 0) {
        segments.pop();
      } else {
        // Clear the last element
        bytes32 lastElement = segments[nextSegmentIndex];
        lastElement &= _clearOrderMask(nextOffsetIndex);
        segments[nextSegmentIndex] = lastElement;
      }
    }
  }

  function _clearOrderMask(uint256 offsetIndex) private pure returns (bytes32) {
    return ~(bytes32(uint256(0xffffffffffffffff)) << (offsetIndex * 64));
  }

  function _escrowOptions(address option, address seller, uint256 tokenId, uint256 amount) private returns (uint256) {
    if (_settlesPrimarySales[option]) return IOptionSaleSettlement(option).escrowOptions(seller, tokenId, amount);
    IERC1155(option).safeTransferFrom(seller, address(this), tokenId, amount, "");
    return 0;
  }

  function _activateTakerSale(
    address option,
    uint256 tokenId,
    uint256 filled,
    uint256 primary,
    uint256[] memory orderIds,
    uint256[] memory quantities
  ) private {
    if (primary == 0) return;
    address seller = _msgSender();
    uint256 resale = filled - primary;
    for (uint256 i; i < orderIds.length; ++i) {
      uint256 quantity = quantities[i];
      if (quantity > resale) {
        if (_tokenClaimables[orderIds[i]].maker == seller) revert PrimarySaleToSeller();
        resale = 0;
      } else {
        resale -= quantity;
      }
    }
    IOptionSaleSettlement(option).activateOptions(seller, tokenId, primary);
  }

  function _releaseOptions(address option, address to, uint256 tokenId, uint256 amount, uint256 primary) private {
    if (_settlesPrimarySales[option]) {
      IOptionSaleSettlement(option).releaseOptions(to, tokenId, amount, primary);
    } else {
      IERC1155(option).safeTransferFrom(address(this), to, tokenId, amount, "");
    }
  }

  function _safeTransferNFTsFromUs(address option, address to, uint256 tokenId, uint256 amount) private {
    _releaseOptions(option, to, tokenId, amount, 0);
  }

  /// @notice Set the maximum amount of orders allowed at a specific price level
  /// @param maxOrdersPerPrice The new maximum amount of orders allowed at a specific price level
  function setMaxOrdersPerPrice(uint16 maxOrdersPerPrice) public onlyOwner {
    require(maxOrdersPerPrice % NUM_ORDERS_PER_SEGMENT == 0, MaxOrdersNotMultipleOfOrdersInSegment());
    _maxOrdersPerPrice = maxOrdersPerPrice;
    emit SetMaxOrdersPerPriceLevel(maxOrdersPerPrice);
  }

  /// @notice Set constraints like minimum quantity of an order that is allowed to be
  ///         placed and the minimum of specific tokenIds in this nft collection.
  /// @param tokenIds Array of token IDs for which to set TokenInfo
  /// @param tokenIdInfos Array of TokenInfo to be set
  function setTokenIdInfos(
    address option,
    uint256[] calldata tokenIds,
    TokenIdInfo[] calldata tokenIdInfos
  ) external onlyOwner {
    require(tokenIds.length == tokenIdInfos.length, LengthMismatch());
    if (_markets[option].expiry == 0) revert UnregisteredMarket(option);

    for (uint256 i = 0; i < tokenIds.length; ++i) {
      if (tokenIds[i] >= _markets[option].seriesCount) revert InvalidTokenId(tokenIds[i]);
      bytes32 series = _series(option, tokenIds[i]);
      // Cannot change tick once set
      uint256 existingTick = _tokenIdInfos[series].tick;
      uint256 newTick = tokenIdInfos[i].tick;

      require(!(existingTick != 0 && newTick != 0 && existingTick != newTick), TickCannotBeChanged());
      _tokenIdInfos[series] = tokenIdInfos[i];
    }

    emit SetTokenIdInfos(option, tokenIds, tokenIdInfos);
  }

  /// @notice Set the fees for the contract
  /// @param devAddr The address to receive trade fees
  /// @param devFee The fee to send to the dev address (max 10%)
  /// @param burntFee The fee to burn (max 2%)
  function setFees(address devAddr, uint16 devFee, uint8 burntFee) public onlyOwner {
    if (devFee != 0) {
      require(devAddr != address(0), ZeroAddress());
      require(devFee <= 1000, DevFeeTooHigh());
    } else {
      require(devAddr == address(0), DevFeeNotSet());
    }
    _devFee = devFee; // 30 = 0.3% fee
    _devAddr = devAddr;
    _burntFee = burntFee;
    emit SetFees(devAddr, devFee, burntFee);
  }

  // solhint-disable-next-line no-empty-blocks
  function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
}
