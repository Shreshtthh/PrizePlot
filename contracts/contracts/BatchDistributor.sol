// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "./PrizeVault.sol";

contract BatchDistributor is ReentrancyGuard {
    
    PrizeVault public immutable vault;
    
    struct Distribution {
        address[] recipients;
        uint256[] amounts;
        uint256 timestamp;
        bytes32 txHash;
    }
    
    mapping(uint256 => Distribution) public distributions;
    
    event PrizesDistributed(
        uint256 indexed tournamentId,
        address[] recipients,
        uint256[] amounts,
        uint256 totalAmount
    );
    
    constructor(address _vaultAddress) {
        require(_vaultAddress != address(0), "Invalid vault address");
        vault = PrizeVault(_vaultAddress);
    }
    
    /**
     * @dev Distribute prizes with on-chain validation
     * @param tournamentId Tournament to distribute
     * @param recipients Winner addresses
     * @param amounts Prize amounts (must match percentages)
     */
    function distributePrizes(
        uint256 tournamentId,
        address[] calldata recipients,
        uint256[] calldata amounts
    ) external nonReentrant {
        // Only authorized agents can call
        require(vault.authorizedAgents(msg.sender), "Not authorized");
        
        // Get tournament data
        (
            ,
            uint256 prizePool,
            uint256[] memory percentages,
            uint8 maxWinners,
            bool distributed,
        ) = vault.getTournament(tournamentId);
        
        // Validations
        require(!distributed, "Already distributed");
        require(recipients.length == amounts.length, "Length mismatch");
        require(recipients.length <= maxWinners, "Too many winners");
        require(recipients.length == percentages.length, "Must match percentages");
        
        // CRITICAL: Validate amounts match stored percentages
        uint256 totalAmount = 0;
        for (uint256 i = 0; i < recipients.length; i++) {
            require(recipients[i] != address(0), "Invalid recipient");
            
            // Calculate expected amount based on on-chain percentage
            uint256 expectedAmount = (prizePool * percentages[i]) / 100;
            
            // Allow 1 wei tolerance for rounding
            require(
                amounts[i] >= expectedAmount - 1 && amounts[i] <= expectedAmount + 1,
                "Amount doesn't match percentage"
            );
            
            totalAmount += amounts[i];
        }
        
        require(totalAmount <= prizePool, "Exceeds prize pool");
        
        // Store distribution record
        distributions[tournamentId] = Distribution({
            recipients: recipients,
            amounts: amounts,
            timestamp: block.timestamp,
            txHash: bytes32(0)  // Will be filled by indexer
        });
        
        // Execute batch transfer
        for (uint256 i = 0; i < recipients.length; i++) {
            (bool success, ) = recipients[i].call{value: amounts[i]}("");
            require(success, "Transfer failed");
        }
        
        // Mark as distributed in vault
        vault.markDistributed(tournamentId);
        
        emit PrizesDistributed(tournamentId, recipients, amounts, totalAmount);
    }
    
    /**
     * @dev Get distribution history for tournament
     */
    function getDistributionHistory(uint256 tournamentId) 
        external 
        view 
        returns (
            address[] memory recipients,
            uint256[] memory amounts,
            uint256 timestamp
        ) 
    {
        Distribution storage dist = distributions[tournamentId];
        return (dist.recipients, dist.amounts, dist.timestamp);
    }
    
    /**
     * @dev Check if tournament has been distributed
     */
    function isDistributed(uint256 tournamentId) external view returns (bool) {
        return distributions[tournamentId].timestamp > 0;
    }
}
