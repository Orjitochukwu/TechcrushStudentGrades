// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

/// @title TechcrushActors
/// @notice Manages the TechCrush organisation account and its tutors.
/// @dev The account that deploys the contract becomes the organisation
///      (`techCrushORG`). Only the organisation can add or remove tutors.
contract TechcrushActors {
    /// @notice The TechCrush organisation account (the deployer).
    address public techCrushORG;

    /// @notice List of current tutor accounts.
    address[] public arr_tutors;

    /// @notice Whether an account is currently a tutor.
    mapping(address => bool) public m_tutors;

    error wrongOrgCaller();
    error wrongTutor();
    error tutorAdded();
    error tutorRemoved();
    error wrongScore();
    error zeroAddress();

    event TutorAdded(address indexed tutor, bool isTutor);
    event TutorRemoved(address indexed tutor, bool isTutor);

    constructor() {
        techCrushORG = msg.sender;
    }

    modifier onlyOrg() {
        if (msg.sender != techCrushORG) {
            revert wrongOrgCaller();
        }
        _;
    }

    modifier onlyTutor() {
        if (!m_tutors[msg.sender]) {
            revert wrongTutor();
        }
        _;
    }

    /// @notice Add a tutor. Only the organisation can call this.
    /// @param _tutorAccount The account to give tutor access to.
    function addTutors(address _tutorAccount) public onlyOrg {
        if (_tutorAccount == address(0)) {
            revert zeroAddress();
        }
        if (m_tutors[_tutorAccount]) {
            revert tutorAdded();
        }

        // forge-lint: disable-next-line(missing-events-access-control)
        m_tutors[_tutorAccount] = true;
        arr_tutors.push(_tutorAccount);

        emit TutorAdded(_tutorAccount, true);
    }

    /// @notice Remove a tutor. Only the organisation can call this.
    /// @param _tutorAccount The account to remove tutor access from.
    function removeTutor(address _tutorAccount) public onlyOrg {
        if (!m_tutors[_tutorAccount]) {
            revert tutorRemoved();
        }

        // forge-lint: disable-next-line(missing-events-access-control)
        m_tutors[_tutorAccount] = false;

        // Remove the tutor from the list (swap with the last entry, then pop).
        uint256 length = arr_tutors.length;
        for (uint256 i = 0; i < length; i++) {
            if (arr_tutors[i] == _tutorAccount) {
                arr_tutors[i] = arr_tutors[length - 1];
                arr_tutors.pop();
                break;
            }
        }

        emit TutorRemoved(_tutorAccount, false);
    }

    /// @notice List all current tutors.
    /// @return The addresses of every account that currently has tutor access.
    function getTutors() public view returns (address[] memory) {
        return arr_tutors;
    }
}
