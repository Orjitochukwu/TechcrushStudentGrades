# TechCrush Student Grades

A smart contract project for grading students in a transparent, trust-based
system, where every tutor can be held accountable for the score they give a
student.

Built with **Solidity** and **Foundry**, based on the
[TC10Grades](https://github.com/olahamid/TC10Grades) starter contracts
(`TechcrushActors` and `TechcrushGrades`).

## How it works

- The account that deploys the contract is the TechCrush organisation
  (`techCrushORG`).
- The organisation can add and remove tutors.
- A tutor can create a student record and record that student's score.
- A student can view their own score and whether they passed.
- **Pass mark:** a student passes only with a score **above 65**
  (66-100 passes, 1-65 does not). `hasPassed` is set automatically when a
  score is recorded - the tutor no longer passes it in.

## Contracts

### `src/TechcrushActor.sol` - `TechcrushActors`

Manages access for the actors (organisation, tutors and students):

- `addTutors(address)` - organisation only; gives an account tutor access.
- `removeTutor(address)` - organisation only; removes tutor access.
- `getTutors()` - **new:** lists every current tutor.

### `src/TechcrushGrades.sol` - `TechcrushGrades`

Manages the grading logic:

- `createStudent(string, address)` - tutor only; creates a student record.
  Any ether sent with the call is added to `gradingFunds`.
- `recordStudentScores(string, address, uint256)` - tutor only; records a
  score from 1 to 100 and automatically sets `hasPassed` to `true` when the
  score is above 65, otherwise `false`.
- `viewGrade()` - a student views their own score and `hasPassed` status.
- `viewMyProfile()` - **new:** a student views their full record (name,
  score, pass status and re-grade request status).
- `removeStudent(address)` - **new:** tutor only; deletes a student record.
- `updateStudentName(address, string)` - **new:** tutor only; renames a
  student.
- `requestRegrade()` - **new:** a student requests a re-grade. A tutor
  clears the request by recording a new score.
- `hasRequestedRegrade(address)` - **new:** checks for a pending re-grade
  request.
- `withdrawGradingFunds()` - **new:** organisation only; withdraws the
  grading funds to the organisation account.

## Build and test

Install [Foundry](https://book.getfoundry.sh/getting-started/installation),
then:

```bash
forge build
forge test
```

The tests in `test/TechcrushGrades.t.sol` cover the pass mark (including the
65/66 boundary), tutor and organisation access control, and every new
function. They use a minimal cheatcode interface, so they run in a fresh
clone without any submodule setup.

## Usage flow

1. Deploy `TechcrushGrades`. The deployer becomes `techCrushORG`.
2. The organisation calls `addTutors(tutorAddress)`.
3. A tutor calls `createStudent("Student Name", studentAddress)`.
4. A tutor calls `recordStudentScores("Student Name", studentAddress, 80)`.
   `hasPassed` becomes `true` automatically because 80 is above 65.
5. The student calls `viewGrade()` to see `(80, true)`.
