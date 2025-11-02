import hre from "hardhat";
import { parseEther } from "viem";

async function main() {
  // Load deployed addresses
  const addresses = require('../deployments.json');
  const vaultAddress = addresses.contracts.PrizeVault as `0x${string}`;

  console.log("Setting up test tournament...\n");

  const [organizer] = await hre.viem.getWalletClients();
  const publicClient = await hre.viem.getPublicClient();
  
  console.log("Organizer:", organizer.account.address);

  const vault = await hre.viem.getContractAt("PrizeVault", vaultAddress);

  const prizePool = parseEther("1.0"); // 1 SOMI
  const percentages = [50n, 30n, 15n, 5n]; // Top 4
  const rulesText = "Top 4 players split 50/30/15/5. Ties split their combined percentage equally.";

  console.log("Creating tournament with:");
  console.log("- Prize Pool: 1.0 SOMI");
  console.log("- Percentages:", percentages.join('/'));
  console.log("- Rules:", rulesText);

  const hash = await vault.write.createTournament([percentages, rulesText], {
    value: prizePool
  });

  const receipt = await publicClient.waitForTransactionReceipt({ hash });
  
  console.log("\n✓ Tournament created!");
  console.log("Transaction:", receipt.transactionHash);
  
  // Get tournament ID from event logs
  const tournamentCounter = await vault.read.tournamentCounter() as bigint;
  console.log("Tournament ID:", tournamentCounter.toString());
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
