// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {ERC1155} from "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import {IERC165} from "@openzeppelin/contracts/interfaces/IERC165.sol";

contract TestERC1155NoRoyalty is ERC1155 {
  uint64 public expiry = type(uint64).max;
  address public paymentToken;
  uint256 public seriesCount = type(uint256).max;
  uint64 public nextId = 1;

  constructor() ERC1155("") {}

  function setMarketTerms(address token, uint64 deadline, uint256 count) external {
    paymentToken = token;
    expiry = deadline;
    seriesCount = count;
  }

  function mint(uint256 quantity) external {
    _mint(_msgSender(), nextId++, quantity, "");
  }

  function mintSpecificId(uint256 id, uint256 quantity) external {
    _mint(_msgSender(), id, quantity, "");
  }

  function mintBatch(uint256[] memory amounts) external {
    uint256[] memory ids = new uint256[](amounts.length);
    for (uint256 i = 0; i < amounts.length; ++i) {
      ids[i] = nextId++;
    }
    _mintBatch(_msgSender(), ids, amounts, "");
  }
}
