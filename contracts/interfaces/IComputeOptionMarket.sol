// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

interface IComputeOptionMarket {
  function marketVersion() external pure returns (uint256);

  function slotCount() external view returns (uint256);

  function expiry() external view returns (uint64);

  function paymentToken() external view returns (address);

  function seriesCount() external view returns (uint256);
}

interface IOptionSaleSettlement {
  function escrowOptions(address seller, uint256 tokenId, uint256 units) external returns (uint256 primaryUnits);

  function activateOptions(address seller, uint256 tokenId, uint256 units) external;

  function releaseOptions(address recipient, uint256 tokenId, uint256 units, uint256 primaryUnits) external;
}
