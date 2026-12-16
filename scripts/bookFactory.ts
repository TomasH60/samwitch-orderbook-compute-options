import {ethers} from "hardhat";

// Link the tree mutations as a library to keep the book within EIP-170.
export async function getBookFactory() {
  const tree = await ethers.deployContract("BokkyPooBahsRedBlackTreeLibrary");
  await tree.waitForDeployment();
  return ethers.getContractFactory("SamWitchOrderBook", {
    libraries: {BokkyPooBahsRedBlackTreeLibrary: await tree.getAddress()},
  });
}
