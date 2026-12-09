# DemosVote: audit and hardening of an electronic voting system

Project for the **Blockchain Security and Smart Contracts** module.

**Group:** Dhia Eddine Mellassi, [Name 2], [Name 3]
**Date:** December 2026

> ⚠️ `DemosVote_vulnerable.sol` and `DemosVote_Attaquant.sol` contain deliberate
> vulnerabilities. They are provided for educational purposes only and must
> **never** be deployed on a main network.

## 1. Context

DemosVote is a decentralized voting system: an administrator launches a poll,
registers the authorized voters, each voter votes only once, results are public and
verifiable, and the poll closes at its deadline.

The provided contract protects none of its sensitive functions: the `administrateur`
variable is stored but never checked. The project follows four steps:

1. **Audit**: manual review of the code and classification of the flaws
2. **Attack**: an attacker contract and tests proving that each flaw is exploitable
3. **Fix**: a secure version that keeps every business feature
4. **Retest**: the same attacks replayed against the secure version

## 2. Repository structure

```
.
├── src/
│   ├── DemosVote_vulnerable.sol   # provided contract (to audit)
│   ├── DemosVote_Attaquant.sol    # attacker contract (one function per flaw)
│   └── DemosVote_Securise.sol     # fixed version
├── test/
│   ├── Attaque.t.sol              # 8 tests: the attacks succeed on the vulnerable contract
│   └── Securise.t.sol             # 17 tests: attacks are rejected, legitimate voting works
├── preuves/                       # test outputs and execution traces (evidence)
├── foundry.toml                   # Solidity compiler 0.8.20
└── README.md
```

## 3. Installation and execution

Requirement: [Foundry](https://book.getfoundry.sh/) (`forge`), installed with:

```
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

Clone the repository with its dependency (forge-std):

```
git clone --recursive https://github.com/mellassidhia/DemosVote.git
cd DemosVote
```

Build and run all tests:

```
forge build
forge test -vv
```

Expected result: **25 passing tests** (8 successful attacks on the vulnerable contract,
17 tests on the secure contract).

To see the detail of one attack, before and after the fix:

```
forge test --match-test test_F3_DoubleVote -vvvv
forge test --match-test test_F3_DoubleVoteBloque -vvvv
```

> In `Attaque.t.sol`, a test "passes" when the **attack succeeds** (it proves the flaw).
> In `Securise.t.sol`, a test "passes" when the **attack is rejected** (it proves the fix).

## 4. Identified vulnerabilities

| No. | Function | Flaw | Category | Severity | Attack test |
|-----|----------|------|----------|----------|-------------|
| F1 | `modifierAdministrateur` | Anyone can become administrator | Access control | Critical | `test_F1_PriseControleAdmin` |
| F2 | `creerScrutin` | Anyone can create or overwrite a running poll (results erased, `totalVotes` inconsistent) | Access control / business logic | Critical | `test_F2_EcraserScrutinEffaceLesVotes` |
| F3 | `inscrireElecteur` | Open registration (ghost voters); resets `aVote` to `false`, which allows **multiple votes** | Access control / business logic | Critical | `test_F3_DoubleVote`, `test_F3_ElecteursFantomes` |
| F4 | `desinscrireElecteur` | Anyone can delete a voter, even after they voted (vote counted but voter erased) | Access control / data integrity | Critical | `test_F4_DesinscrireApresVote` |
| F5 | `prolongerVote` | Anyone can extend or shorten the deadline, including after the end | Access control | Critical | `test_F5_ProlongerApresLaFin` |
| F6 | `cloturerScrutin` | Early closing by anyone with no date check; callable several times; wrong winner on a tie or with zero votes | Access control / business logic | High | `test_F6_ClotureAnticipee` |
| F7 | `annulerScrutin` | Anyone can cancel the poll (denial of service), with no event | Access control | High | `test_F7_AnnulerScrutin` |
| F8 | `creerScrutin` | No input validation (empty or duplicate options, unbounded count, duration 0) | Input validation | Medium | none (fixed, no dedicated test) |
| F9 | Design | One person can own several addresses; real uniqueness cannot be checked on-chain | Business logic | Medium | see F3 (documented limit) |
| F10 | Events | No event for extension, cancellation, deregistration or admin change | Integrity / transparency | Minor | none |

## 5. Fixes applied

| Flaw | Fix in `DemosVote_Securise.sol` |
|------|----------------------------------|
| F1 | `seulAdmin` modifier; two-step admin transfer (`modifierAdministrateur` proposes, `accepterAdministrateur` confirms) |
| F2 | `seulAdmin` + `scrutinCree` flag: a poll can only be created once |
| F3 | `seulAdmin` + `require(!estInscrit)`: no re-registration, so `aVote` can never be reset |
| F4 | `seulAdmin` + `require(!aVote)`: a voter who has voted can no longer be removed |
| F5 | `seulAdmin`, only before the end date, extension of 1 to 24 hours, total duration capped at 30 days |
| F6 | Closing only after `dateFin`, only once; ties and zero votes are handled |
| F7 | `seulAdmin`, and only while no vote has been cast |
| F8 | 2 to 20 options, non-empty, no duplicates; duration from 1 to 720 hours |
| F10 | One event for every state change |

All functions of the original contract are kept with the same names, so **the same
attacker contract** can be replayed against both versions.

## 6. Design choices

- **"Automatic" closing**: a contract cannot run by itself. Closing is enforced by
  refusing any vote after `dateFin`; `cloturerScrutin` only publishes the result, and
  anyone can call it, but only after the deadline.
- **Effects before counters** in `voter()` (checks-effects). There is no external call,
  so reentrancy is not a risk.
- **Extension kept but restricted** rather than removed, so no business feature is lost.

## 7. Known limits

- The administrator remains a trusted authority: they choose the voters. Events make
  their actions visible, but not impossible.
- Votes are public (`voteChoisi`, events). This meets the transparency requirement but
  not ballot secrecy; a possible evolution is a commit-reveal scheme or zero-knowledge
  proofs.
- A voter's real identity is verified off-chain.
- `block.timestamp` can be shifted by a few seconds by validators; the impact is
  negligible for a poll lasting several hours.

## 8. Deliverables

The report and the presentation are submitted separately from this repository.
