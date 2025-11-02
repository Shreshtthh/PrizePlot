import hre from "hardhat";
import fs from "fs";

async function main() {
  console.log("Deploying PrizePilot contracts to Somnia Testnet...\n");

  // Get deployer account
  const [deployer] = await hre.viem.getWalletClients();
  const publicClient = await hre.viem.getPublicClient();
  
  console.log("Deploying with account:", deployer.account.address);

  // Deploy PrizeVault
  console.log("\n1. Deploying PrizeVault...");
  const vault = await hre.viem.deployContract("PrizeVault");
  console.log("✓ PrizeVault deployed to:", vault.address);

  // Deploy BatchDistributor
  console.log("\n2. Deploying BatchDistributor...");
  const distributor = await hre.viem.deployContract("BatchDistributor", [vault.address]);
  console.log("✓ BatchDistributor deployed to:", distributor.address);

  // Authorize distributor as agent
  console.log("\n3. Authorizing BatchDistributor as agent...");
  const hash = await vault.write.setAgentAuthorization([distributor.address, true]);
  await publicClient.waitForTransactionReceipt({ hash });
  console.log("✓ Agent authorized");

  // Save deployment addresses
  const addresses = {
    network: hre.network.name,
    chainId: await publicClient.getChainId(),
    contracts: {
      PrizeVault: vault.address,
      BatchDistributor: distributor.address
    },
    deployer: deployer.account.address,
    timestamp: new Date().toISOString()
  };

  const outputPath = './deployments.json';
  fs.writeFileSync(outputPath, JSON.stringify(addresses, null, 2));
  console.log("\n✓ Deployment addresses saved to:", outputPath);

  console.log("\n=== Deployment Summary ===");
  console.log("PrizeVault:", vault.address);
  console.log("BatchDistributor:", distributor.address);
  console.log("\nAdd these to your backend/.env:");
  console.log(`PRIZE_VAULT_ADDRESS=${vault.address}`);
  console.log(`BATCH_DISTRIBUTOR_ADDRESS=${distributor.address}`);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
