// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title DocCareFunding
 * @dev Transparent healthcare financial assistance smart contract.
 *      Privacy-preserving: never stores patient names, diagnoses, or PII on-chain;
 *      only stores case metadata, document hashes, and ETH accounting.
 */
contract DocCareFunding {
    address public admin;
    uint256 public caseCount;

    enum CaseStatus {
        Pending,
        Approved,
        Rejected,
        Completed
    }

    struct AssistanceCase {
        uint256 id;
        address payable beneficiary;
        uint256 targetAmount;
        uint256 raisedAmount;
        uint256 withdrawnAmount;
        string documentHash; // Off-chain verification / IPFS hash (no PII)
        CaseStatus status;
        uint256 createdAt;
    }

    mapping(uint256 => AssistanceCase) private cases;
    // caseId => donor address => total donated wei
    mapping(uint256 => mapping(address => uint256)) public donations;

    event CaseSubmitted(
        uint256 indexed caseId,
        address indexed beneficiary,
        uint256 targetAmount,
        string documentHash,
        uint256 timestamp
    );

    event CaseReviewed(
        uint256 indexed caseId,
        CaseStatus status,
        address indexed reviewer,
        uint256 timestamp
    );

    event DonationReceived(
        uint256 indexed caseId,
        address indexed donor,
        uint256 amount,
        uint256 totalRaised,
        uint256 timestamp
    );

    event FundsWithdrawn(
        uint256 indexed caseId,
        address indexed beneficiary,
        uint256 amount,
        uint256 timestamp
    );

    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin can perform this action");
        _;
    }

    modifier caseExists(uint256 _caseId) {
        require(_caseId > 0 && _caseId <= caseCount, "Case does not exist");
        _;
    }

    constructor() {
        admin = msg.sender;
    }

    /**
     * @dev Admin creates a financial assistance case in Pending state.
     * @param _beneficiary Payable wallet address of the verified beneficiary.
     * @param _targetAmount Funding goal in wei.
     * @param _documentHash Hash/CID of off-chain medical & verification documents.
     */
    function submitCase(
        address payable _beneficiary,
        uint256 _targetAmount,
        string calldata _documentHash
    ) external onlyAdmin returns (uint256) {
        require(_beneficiary != address(0), "Invalid beneficiary address");
        require(_targetAmount > 0, "Target amount must be greater than zero");
        require(bytes(_documentHash).length > 0, "Document hash is required");

        caseCount++;
        cases[caseCount] = AssistanceCase({
            id: caseCount,
            beneficiary: _beneficiary,
            targetAmount: _targetAmount,
            raisedAmount: 0,
            withdrawnAmount: 0,
            documentHash: _documentHash,
            status: CaseStatus.Pending,
            createdAt: block.timestamp
        });

        emit CaseSubmitted(
            caseCount,
            _beneficiary,
            _targetAmount,
            _documentHash,
            block.timestamp
        );

        return caseCount;
    }

    /**
     * @dev Admin approves or rejects a pending financial assistance case.
     * @param _caseId ID of the case to review.
     * @param _approve True to approve, false to reject.
     */
    function reviewCase(
        uint256 _caseId,
        bool _approve
    ) external onlyAdmin caseExists(_caseId) {
        AssistanceCase storage c = cases[_caseId];
        require(c.status == CaseStatus.Pending, "Case already reviewed");

        c.status = _approve ? CaseStatus.Approved : CaseStatus.Rejected;

        emit CaseReviewed(_caseId, c.status, msg.sender, block.timestamp);
    }

    /**
     * @dev Donor sends ETH to an approved assistance case without exceeding target.
     * @param _caseId ID of the approved case.
     */
    function donate(uint256 _caseId) external payable caseExists(_caseId) {
        AssistanceCase storage c = cases[_caseId];
        require(c.status == CaseStatus.Approved, "Case is not approved for donations");
        require(msg.value > 0, "Donation must be greater than zero");
        require(
            c.raisedAmount + msg.value <= c.targetAmount,
            "Donation exceeds case target amount"
        );

        c.raisedAmount += msg.value;
        donations[_caseId][msg.sender] += msg.value;

        if (c.raisedAmount == c.targetAmount) {
            c.status = CaseStatus.Completed;
        }

        emit DonationReceived(
            _caseId,
            msg.sender,
            msg.value,
            c.raisedAmount,
            block.timestamp
        );
    }

    /**
     * @dev Beneficiary withdraws available raised funds from an approved/completed case.
     * @param _caseId ID of the case.
     */
    function withdrawFunds(uint256 _caseId) external caseExists(_caseId) {
        AssistanceCase storage c = cases[_caseId];
        require(msg.sender == c.beneficiary, "Only beneficiary can withdraw");
        require(
            c.status == CaseStatus.Approved || c.status == CaseStatus.Completed,
            "Case is not approved"
        );

        uint256 available = c.raisedAmount - c.withdrawnAmount;
        require(available > 0, "No funds available to withdraw");

        c.withdrawnAmount += available;

        (bool sent, ) = c.beneficiary.call{value: available}("");
        require(sent, "ETH transfer failed");

        emit FundsWithdrawn(_caseId, c.beneficiary, available, block.timestamp);
    }

    /**
     * @dev Retrieves full on-chain details for a given case.
     */
    function getCase(
        uint256 _caseId
    )
        external
        view
        caseExists(_caseId)
        returns (
            uint256 id,
            address beneficiary,
            uint256 targetAmount,
            uint256 raisedAmount,
            uint256 withdrawnAmount,
            string memory documentHash,
            CaseStatus status,
            uint256 createdAt
        )
    {
        AssistanceCase storage c = cases[_caseId];
        return (
            c.id,
            c.beneficiary,
            c.targetAmount,
            c.raisedAmount,
            c.withdrawnAmount,
            c.documentHash,
            c.status,
            c.createdAt
        );
    }
}
