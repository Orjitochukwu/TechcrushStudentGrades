// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {TechcrushActors} from "./TechcrushActor.sol";

/// @title TechcrushGrades
/// @notice Records student scores transparently. Tutors create student
///         records and record scores; students can view their own grade.
/// @dev A student passes only when their score is above `PASS_MARK`
///      (65), so 66-100 passes and 1-65 does not.
contract TechcrushGrades is TechcrushActors {
    /// @notice A score must be strictly above this mark to pass.
    uint256 public constant PASS_MARK = 65;

    struct Student {
        string name;
        address student;
        uint256 score;
        bool hasPassed;
        bool studentCreated;
        bool regradeRequested;
    }

    /// @notice Total ether paid in through `createStudent` and not yet withdrawn.
    uint256 public gradingFunds;

    mapping(address => Student) private studentFiles;

    error StudentCreatedAlready();
    error StudentNotFound();
    error EmptyName();
    error NoGradingFunds();
    error WithdrawalFailed();
    error RegradeAlreadyRequested();

    event StudentCreated(address indexed student, string name, uint256 amountPaid);
    event ScoreRecorded(address indexed student, uint256 score, bool hasPassed);
    event StudentRemoved(address indexed student);
    event StudentNameUpdated(address indexed student, string newName);
    event RegradeRequested(address indexed student);
    event GradingFundsWithdrawn(address indexed org, uint256 amount);

    /// @notice Create a student record. Only a tutor can call this.
    /// @dev Any ether sent with the call is added to `gradingFunds`.
    /// @param _name The student's name.
    /// @param _studentAccount The student's account address.
    function createStudent(string memory _name, address _studentAccount) public payable onlyTutor {
        if (_studentAccount == address(0)) {
            revert zeroAddress();
        }
        if (bytes(_name).length == 0) {
            revert EmptyName();
        }
        if (studentFiles[_studentAccount].studentCreated) {
            revert StudentCreatedAlready();
        }

        studentFiles[_studentAccount] = Student({
            name: _name,
            student: _studentAccount,
            score: 0,
            hasPassed: false,
            studentCreated: true,
            regradeRequested: false
        });

        gradingFunds += msg.value;

        emit StudentCreated(_studentAccount, _name, msg.value);
    }

    /// @notice Record a student's score. Only a tutor can call this.
    /// @dev `hasPassed` is set automatically: true when the score is
    ///      above 65, otherwise false. Recording a score also clears
    ///      any pending re-grade request for the student.
    /// @param _name The student's name.
    /// @param _studentAccount The student's account address.
    /// @param _score The score, from 1 to 100.
    function recordStudentScores(string memory _name, address _studentAccount, uint256 _score) public onlyTutor {
        if (_score == 0 || _score > 100) {
            revert wrongScore();
        }
        if (bytes(_name).length == 0) {
            revert EmptyName();
        }

        Student storage student = studentFiles[_studentAccount];
        if (!student.studentCreated) {
            revert StudentNotFound();
        }

        student.name = _name;
        student.score = _score;
        student.hasPassed = _score > PASS_MARK;
        student.regradeRequested = false;

        emit ScoreRecorded(_studentAccount, _score, student.hasPassed);
    }

    /// @notice View your own score and whether you passed.
    /// @return scores Your recorded score (0 if not graded yet).
    /// @return hasPassed True if your score is above 65.
    function viewGrade() public view returns (uint256 scores, bool hasPassed) {
        Student storage student = studentFiles[msg.sender];
        if (!student.studentCreated) {
            revert StudentNotFound();
        }

        return (student.score, student.hasPassed);
    }

    /// @notice View your own full student record.
    /// @return name Your recorded name.
    /// @return score Your recorded score (0 if not graded yet).
    /// @return hasPassed True if your score is above 65.
    /// @return regradeRequested True if you have a pending re-grade request.
    function viewMyProfile()
        public
        view
        returns (string memory name, uint256 score, bool hasPassed, bool regradeRequested)
    {
        Student storage student = studentFiles[msg.sender];
        if (!student.studentCreated) {
            revert StudentNotFound();
        }

        return (student.name, student.score, student.hasPassed, student.regradeRequested);
    }

    /// @notice Remove a student record. Only a tutor can call this.
    /// @dev The account can be created again afterwards as a new student.
    /// @param _studentAccount The student's account address.
    function removeStudent(address _studentAccount) public onlyTutor {
        if (!studentFiles[_studentAccount].studentCreated) {
            revert StudentNotFound();
        }

        delete studentFiles[_studentAccount];

        emit StudentRemoved(_studentAccount);
    }

    /// @notice Update a student's name. Only a tutor can call this.
    /// @param _studentAccount The student's account address.
    /// @param _newName The student's new name.
    function updateStudentName(address _studentAccount, string memory _newName) public onlyTutor {
        if (bytes(_newName).length == 0) {
            revert EmptyName();
        }

        Student storage student = studentFiles[_studentAccount];
        if (!student.studentCreated) {
            revert StudentNotFound();
        }

        student.name = _newName;

        emit StudentNameUpdated(_studentAccount, _newName);
    }

    /// @notice Request a re-grade of your own score.
    /// @dev A tutor clears the request by recording a new score with
    ///      `recordStudentScores`.
    function requestRegrade() public {
        Student storage student = studentFiles[msg.sender];
        if (!student.studentCreated) {
            revert StudentNotFound();
        }
        if (student.regradeRequested) {
            revert RegradeAlreadyRequested();
        }

        student.regradeRequested = true;

        emit RegradeRequested(msg.sender);
    }

    /// @notice Check whether a student has a pending re-grade request.
    /// @param _studentAccount The student's account address.
    /// @return True if the student has requested a re-grade that a tutor
    ///         has not dealt with yet.
    function hasRequestedRegrade(address _studentAccount) public view returns (bool) {
        return studentFiles[_studentAccount].regradeRequested;
    }

    /// @notice Withdraw the grading funds to the organisation account.
    /// @dev Only the organisation can call this. Follows the
    ///      checks-effects-interactions pattern: the balance is cleared
    ///      before the ether is sent.
    function withdrawGradingFunds() public onlyOrg {
        uint256 amount = address(this).balance;
        if (amount == 0) {
            revert NoGradingFunds();
        }

        gradingFunds = 0;

        // Emitted before the external call; if the call fails the whole
        // transaction reverts, so this event is rolled back too.
        emit GradingFundsWithdrawn(techCrushORG, amount);

        (bool success,) = techCrushORG.call{value: amount}("");
        if (!success) {
            revert WithdrawalFailed();
        }
    }
}
