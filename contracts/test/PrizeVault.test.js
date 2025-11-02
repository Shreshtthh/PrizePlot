const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("PrizePilot Contracts", function () {
  let vault, distributor;
  let owner, organizer, agent, player1, player2;

  beforeEach(async function () {
    [owner, organizer, agent, player1, player2] = await ethers.getSigners();

    // Deploy contracts
    const PrizeVault = await ethers.getContractFactory("PrizeVault");
    vault = await PrizeVault.deploy();
    await vault.waitForDeployment();

    const BatchDistributor = await ethers.getContractFactory("BatchDistributor");
    distributor = await BatchDistributor.deploy(await vault.getAddress());
    await distributor.waitForDeployment();

    // Authorize distributor
    await vault.setAgentAuthorization(await distributor.getAddress(), true);
  });

  it("Should create tournament correctly", async function () {
    const prizePool = ethers.parseEther("1.0");
    const percentages = [60, 40];
    const rules = "Top 2 split 60/40";

    const tx = await vault.connect(organizer).createTournament(
      percentages,
      rules,
      { value: prizePool }
    );

    await expect(tx)
      .to.emit(vault, "TournamentCreated")
      .withArgs(1, organizer.address, prizePool, percentages);
  });

  it("Should reject invalid percentages", async function () {
    const prizePool = ethers.parseEther("1.0");
    const invalidPercentages = [60, 30]; // Sum = 90

    await expect(
      vault.connect(organizer).createTournament(
        invalidPercentages,
        "Invalid",
        { value: prizePool }
      )
    ).to.be.revertedWith("Percentages must sum to 100");
  });

  it("Should distribute prizes correctly", async function () {
    // Create tournament
    const prizePool = ethers.parseEther("1.0");
    const percentages = [60, 40];
    
    await vault.connect(organizer).createTournament(
      percentages,
      "Test",
      { value: prizePool }
    );

    // Calculate amounts
    const amount1 = (prizePool * 60n) / 100n;
    const amount2 = (prizePool * 40n) / 100n;

    // Distribute
    await distributor.connect(agent).distributePrizes(
      1,
      [player1.address, player2.address],
      [amount1, amount2]
    );

    // Verify distribution
    const [recipients, amounts] = await distributor.getDistributionHistory(1);
    expect(recipients[0]).to.equal(player1.address);
    expect(amounts[0]).to.equal(amount1);
  });
});
