// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {TechcrushGrades} from "../src/TechcrushGrades.sol";
import {TechcrushActors} from "../src/TechcrushActor.sol";

/// @notice Minimal Foundry cheatcode interface, so the tests run in a
///         fresh clone without needing the forge-std submodule.
interface Vm {
    function prank(address msgSender) external;
    function deal(address account, uint256 newBalance) external;
    function expectRevert(bytes4 revertData) external;
}

contract TechcrushGradesTest {
    Vm internal constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);

    TechcrushGrades internal grades;

    address internal tutor = address(0x1001);
    address internal tutor2 = address(0x1002);
    address internal student = address(0x2001);
    address internal student2 = address(0x2002);
    address internal stranger = address(0x3001);

    // The test contract deploys TechcrushGrades, so it is techCrushORG.
    // It needs receive() so withdrawGradingFunds can pay it.
    receive() external payable {}

    function setUp() public {
        grades = new TechcrushGrades();
        grades.addTutors(tutor);
    }

    // ---------- helpers ----------

    function assertEq(uint256 a, uint256 b, string memory message) internal pure {
        if (a != b) revert(message);
    }

    function assertEq(address a, address b, string memory message) internal pure {
        if (a != b) revert(message);
    }

    function assertEq(string memory a, string memory b, string memory message) internal pure {
        if (keccak256(bytes(a)) != keccak256(bytes(b))) revert(message);
    }

    function assertTrue(bool condition, string memory message) internal pure {
        if (!condition) revert(message);
    }

    function assertFalse(bool condition, string memory message) internal pure {
        if (condition) revert(message);
    }

    function createStudentAsTutor() internal {
        vm.prank(tutor);
        grades.createStudent("Ada Lovelace", student);
    }

    // ---------- organisation and tutors ----------

    function testDeployerIsOrg() public view {
        assertEq(grades.techCrushORG(), address(this), "deployer should be the org");
    }

    function testOnlyOrgCanAddTutor() public {
        vm.prank(stranger);
        vm.expectRevert(TechcrushActors.wrongOrgCaller.selector);
        grades.addTutors(tutor2);
    }

    function testCannotAddSameTutorTwice() public {
        vm.expectRevert(TechcrushActors.tutorAdded.selector);
        grades.addTutors(tutor);
    }

    function testCannotAddZeroAddressTutor() public {
        vm.expectRevert(TechcrushActors.zeroAddress.selector);
        grades.addTutors(address(0));
    }

    function testGetTutorsListsCurrentTutors() public {
        grades.addTutors(tutor2);

        address[] memory tutors = grades.getTutors();
        assertEq(tutors.length, 2, "should list two tutors");
        assertEq(tutors[0], tutor, "first tutor mismatch");
        assertEq(tutors[1], tutor2, "second tutor mismatch");
    }

    function testRemoveTutor() public {
        grades.addTutors(tutor2);
        grades.removeTutor(tutor);

        assertFalse(grades.m_tutors(tutor), "tutor access should be removed");
        address[] memory tutors = grades.getTutors();
        assertEq(tutors.length, 1, "tutor list should shrink");
        assertEq(tutors[0], tutor2, "remaining tutor mismatch");
    }

    function testCannotRemoveNonTutor() public {
        vm.expectRevert(TechcrushActors.tutorRemoved.selector);
        grades.removeTutor(stranger);
    }

    // ---------- creating students ----------

    function testTutorCanCreateStudent() public {
        createStudentAsTutor();

        vm.prank(student);
        (uint256 score, bool hasPassed) = grades.viewGrade();
        assertEq(score, 0, "new student should start with score 0");
        assertFalse(hasPassed, "new student should not have passed yet");
    }

    function testOnlyTutorCanCreateStudent() public {
        vm.prank(stranger);
        vm.expectRevert(TechcrushActors.wrongTutor.selector);
        grades.createStudent("Ada Lovelace", student);
    }

    function testCannotCreateSameStudentTwice() public {
        createStudentAsTutor();

        vm.prank(tutor);
        vm.expectRevert(TechcrushGrades.StudentCreatedAlready.selector);
        grades.createStudent("Ada Lovelace", student);
    }

    // ---------- recording scores and the pass mark ----------

    function testScoreAbove65Passes() public {
        createStudentAsTutor();

        vm.prank(tutor);
        grades.recordStudentScores("Ada Lovelace", student, 66);

        vm.prank(student);
        (uint256 score, bool hasPassed) = grades.viewGrade();
        assertEq(score, 66, "score mismatch");
        assertTrue(hasPassed, "66 should pass");
    }

    function testScoreOf65DoesNotPass() public {
        createStudentAsTutor();

        vm.prank(tutor);
        grades.recordStudentScores("Ada Lovelace", student, 65);

        vm.prank(student);
        (uint256 score, bool hasPassed) = grades.viewGrade();
        assertEq(score, 65, "score mismatch");
        assertFalse(hasPassed, "65 should not pass, the score must be above 65");
    }

    function testPerfectScorePasses() public {
        createStudentAsTutor();

        vm.prank(tutor);
        grades.recordStudentScores("Ada Lovelace", student, 100);

        vm.prank(student);
        (, bool hasPassed) = grades.viewGrade();
        assertTrue(hasPassed, "100 should pass");
    }

    function testFuzzPassMark(uint256 score) public {
        if (score == 0 || score > 100) return;
        createStudentAsTutor();

        vm.prank(tutor);
        grades.recordStudentScores("Ada Lovelace", student, score);

        vm.prank(student);
        (uint256 recorded, bool hasPassed) = grades.viewGrade();
        assertEq(recorded, score, "recorded score mismatch");
        assertTrue(hasPassed == (score > 65), "hasPassed should be true only above 65");
    }

    function testCannotRecordZeroScore() public {
        createStudentAsTutor();

        vm.prank(tutor);
        vm.expectRevert(TechcrushActors.wrongScore.selector);
        grades.recordStudentScores("Ada Lovelace", student, 0);
    }

    function testCannotRecordScoreAbove100() public {
        createStudentAsTutor();

        vm.prank(tutor);
        vm.expectRevert(TechcrushActors.wrongScore.selector);
        grades.recordStudentScores("Ada Lovelace", student, 101);
    }

    function testOnlyTutorCanRecordScore() public {
        createStudentAsTutor();

        vm.prank(stranger);
        vm.expectRevert(TechcrushActors.wrongTutor.selector);
        grades.recordStudentScores("Ada Lovelace", student, 80);
    }

    function testCannotRecordScoreForUnknownStudent() public {
        vm.prank(tutor);
        vm.expectRevert(TechcrushGrades.StudentNotFound.selector);
        grades.recordStudentScores("Ghost", student2, 80);
    }

    function testStudentSeesOnlyOwnGrade() public {
        createStudentAsTutor();

        vm.prank(tutor);
        grades.createStudent("Alan Turing", student2);

        vm.prank(tutor);
        grades.recordStudentScores("Ada Lovelace", student, 90);

        vm.prank(student2);
        (uint256 score, bool hasPassed) = grades.viewGrade();
        assertEq(score, 0, "second student should not see the first student's score");
        assertFalse(hasPassed, "second student has not been graded");
    }

    function testViewGradeRevertsForNonStudent() public {
        vm.prank(stranger);
        vm.expectRevert(TechcrushGrades.StudentNotFound.selector);
        grades.viewGrade();
    }

    // ---------- new functions ----------

    function testRemoveStudent() public {
        createStudentAsTutor();

        vm.prank(tutor);
        grades.removeStudent(student);

        vm.prank(student);
        vm.expectRevert(TechcrushGrades.StudentNotFound.selector);
        grades.viewGrade();

        // The account can be created again after removal.
        createStudentAsTutor();
    }

    function testOnlyTutorCanRemoveStudent() public {
        createStudentAsTutor();

        vm.prank(stranger);
        vm.expectRevert(TechcrushActors.wrongTutor.selector);
        grades.removeStudent(student);
    }

    function testUpdateStudentName() public {
        createStudentAsTutor();

        vm.prank(tutor);
        grades.updateStudentName(student, "Ada King");

        vm.prank(student);
        (string memory name,,,) = grades.viewMyProfile();
        assertEq(name, "Ada King", "name should be updated");
    }

    function testRequestRegradeAndTutorClearsIt() public {
        createStudentAsTutor();

        vm.prank(tutor);
        grades.recordStudentScores("Ada Lovelace", student, 60);

        vm.prank(student);
        grades.requestRegrade();
        assertTrue(grades.hasRequestedRegrade(student), "re-grade request should be recorded");

        vm.prank(tutor);
        grades.recordStudentScores("Ada Lovelace", student, 70);
        assertFalse(grades.hasRequestedRegrade(student), "new score should clear the request");

        vm.prank(student);
        (, bool hasPassed) = grades.viewGrade();
        assertTrue(hasPassed, "70 should pass after re-grade");
    }

    function testCannotRequestRegradeTwice() public {
        createStudentAsTutor();

        vm.prank(student);
        grades.requestRegrade();

        vm.prank(student);
        vm.expectRevert(TechcrushGrades.RegradeAlreadyRequested.selector);
        grades.requestRegrade();
    }

    function testWithdrawGradingFunds() public {
        vm.deal(tutor, 2 ether);

        vm.prank(tutor);
        grades.createStudent{value: 2 ether}("Ada Lovelace", student);

        assertEq(grades.gradingFunds(), 2 ether, "grading funds should track the payment");
        assertEq(address(grades).balance, 2 ether, "contract should hold the payment");

        uint256 orgBalanceBefore = address(this).balance;
        grades.withdrawGradingFunds();

        assertEq(grades.gradingFunds(), 0, "grading funds should be cleared");
        assertEq(address(grades).balance, 0, "contract balance should be emptied");
        assertEq(address(this).balance, orgBalanceBefore + 2 ether, "org should receive the funds");
    }

    function testOnlyOrgCanWithdrawGradingFunds() public {
        vm.deal(tutor, 1 ether);

        vm.prank(tutor);
        grades.createStudent{value: 1 ether}("Ada Lovelace", student);

        vm.prank(tutor);
        vm.expectRevert(TechcrushActors.wrongOrgCaller.selector);
        grades.withdrawGradingFunds();
    }

    function testCannotWithdrawWhenNoFunds() public {
        vm.expectRevert(TechcrushGrades.NoGradingFunds.selector);
        grades.withdrawGradingFunds();
    }
}
