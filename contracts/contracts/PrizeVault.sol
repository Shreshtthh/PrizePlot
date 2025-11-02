// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract PrizeVault is ReentrancyGuard, Ownable {
    
    struct Tournament {
        address organizer;
        uint256 prizePool;
        uint256[] percentages;  // Stored on-chain [50, 30, 15, 5]
        uint8 maxWinners;
        bool distributed;
        uint256 createdAt;
        string rulesText;  // Natural language rules for AI
    }
    
    // State variables
    mapping(uint256 => Tournament) public tournaments;
    mapping(address => bool) public authorizedAgents;
    uint256 public tournamentCounter;
    
    // Events
    event TournamentCreated(
        uint256 indexed tournamentId,
        address indexed organizer,
        uint256 prizePool,
        uint256[] percentages
    );
    
    event FundsDeposited(
        uint256 indexed tournamentId,
        address indexed depositor,
        uint256 amount
    );
    
    event AgentAuthorized(address indexed agent, bool status);
    
    event TournamentDistributed(uint256 indexed tournamentId);
    
    // Modifiers
    modifier onlyOrganizer(uint256 tournamentId) {
        require(
            tournaments[tournamentId].organizer == msg.sender,
            "Not tournament organizer"
        );
        _;
    }
    
    modifier onlyAgent() {
        require(authorizedAgents[msg.sender], "Not authorized agent");
        _;
    }
    
    constructor() Ownable(msg.sender) {
        tournamentCounter = 0;
    }
    
    /**
     * @dev Create a new tournament with prize structure
     * @param _percentages Array of percentages (must sum to 100)
     * @param _rulesText Natural language description of rules
     */
    function createTournament(
        uint256[] calldata _percentages,
        string calldata _rulesText
    ) external payable returns (uint256) {
        require(msg.value > 0, "Prize pool must be > 0");
        require(_percentages.length > 0, "Must have at least 1 winner");
        require(_percentages.length <= 20, "Max 20 winners");
        
        // Validate percentages sum to 100
        uint256 sum = 0;
        for (uint256 i = 0; i < _percentages.length; i++) {
            require(_percentages[i] > 0, "Percentage must be > 0");
            sum += _percentages[i];
        }
        require(sum == 100, "Percentages must sum to 100");
        
        tournamentCounter++;
        uint256 tournamentId = tournamentCounter;
        
        Tournament storage t = tournaments[tournamentId];
        t.organizer = msg.sender;
        t.prizePool = msg.value;
        t.percentages = _percentages;
        t.maxWinners = uint8(_percentages.length);
        t.distributed = false;
        t.createdAt = block.timestamp;
        t.rulesText = _rulesText;
        
        emit TournamentCreated(tournamentId, msg.sender, msg.value, _percentages);
        
        return tournamentId;
    }
    
    /**
     * @dev Add more funds to existing tournament
     */
    function depositFunds(uint256 tournamentId) 
        external 
        payable 
        onlyOrganizer(tournamentId) 
    {
        require(!tournaments[tournamentId].distributed, "Already distributed");
        require(msg.value > 0, "Must deposit > 0");
        
        tournaments[tournamentId].prizePool += msg.value;
        
        emit FundsDeposited(tournamentId, msg.sender, msg.value);
    }
    
    /**
     * @dev Get tournament details
     */
    function getTournament(uint256 tournamentId) 
        external 
        view 
        returns (
            address organizer,
            uint256 prizePool,
            uint256[] memory percentages,
            uint8 maxWinners,
            bool distributed,
            string memory rulesText
        ) 
    {
        Tournament storage t = tournaments[tournamentId];
        return (
            t.organizer,
            t.prizePool,
            t.percentages,
            t.maxWinners,
            t.distributed,
            t.rulesText
        );
    }
    
    /**
     * @dev Mark tournament as distributed (called by distributor)
     */
    function markDistributed(uint256 tournamentId) external onlyAgent {
        require(!tournaments[tournamentId].distributed, "Already marked");
        tournaments[tournamentId].distributed = true;
        
        emit TournamentDistributed(tournamentId);
    }
    
    /**
     * @dev Emergency withdraw by organizer (only if not distributed)
     */
    function emergencyWithdraw(uint256 tournamentId) 
        external 
        onlyOrganizer(tournamentId)
        nonReentrant
    {
        require(!tournaments[tournamentId].distributed, "Already distributed");
        
        uint256 amount = tournaments[tournamentId].prizePool;
        require(amount > 0, "No funds to withdraw");
        
        tournaments[tournamentId].prizePool = 0;
        tournaments[tournamentId].distributed = true;
        
        (bool success, ) = msg.sender.call{value: amount}("");
        require(success, "Transfer failed");
    }
    
    /**
     * @dev Authorize/deauthorize AI agent
     */
    function setAgentAuthorization(address agent, bool status) external onlyOwner {
        authorizedAgents[agent] = status;
        emit AgentAuthorized(agent, status);
    }
    
    /**
     * @dev Get vault balance for tournament
     */
    function getVaultBalance(uint256 tournamentId) external view returns (uint256) {
        return tournaments[tournamentId].prizePool;
    }
}
