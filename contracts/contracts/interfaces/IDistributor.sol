// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IDistributor {
    function distributePrizes(
        uint256 tournamentId,
        address[] calldata recipients,
        uint256[] calldata amounts
    ) external;
    
    function getDistributionHistory(uint256 tournamentId) 
        external 
        view 
        returns (address[] memory, uint256[] memory, uint256);
}
