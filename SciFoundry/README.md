
# **SciFoundry** 🧪

*A Decentralized Science Grant Funding Platform on Stacks*

---

## **Overview**

**SciFoundry** is a decentralized funding platform for scientific research projects built on the **Stacks blockchain** using **Clarity** smart contracts.

It enables:

* 🧑‍🔬 **Scientists** to propose research grants with budgets and experiment phases.
* 💸 **Backers** to pledge STX and vote on grant approval.
* 🔐 **Admin Steward** to approve payouts **phase by phase** after results are submitted.
* ✅ A transparent, community-driven **peer review & funding system**.

This contract is designed to be **secure, auditable, and modular**, providing a foundation for funding science in a trustless way.

---

## **Key Features**

* **Grant Proposals:** Scientists propose research with budgets, methods, and timelines.
* **Backer Staking & Voting:** Support or reject grants by staking STX.
* **Review Windows:** Voting is time-bound to ensure decision finality.
* **Phase-Based Funding:** Funds are released gradually after each successful phase.
* **Decentralized Governance:** Funding outcomes are determined collectively by backers.

---

## **Contract Details**

* **Contract Name:** `SciFoundry`
* **Language:** [Clarity](https://docs.stacks.co/write-smart-contracts/clarity-overview)
* **Blockchain:** [Stacks](https://stacks.co)
* **Module Type:** Grant funding & governance

---

## **Roles**

| **Role**          | **Description**                            | **Key Functions**                                           |
| ----------------- | ------------------------------------------ | ----------------------------------------------------------- |
| **Scientist**     | Proposes research grants & submits results | `propose-grant`, `draft-experiment-phase`, `submit-results` |
| **Backer**        | Pledges STX and votes for/against funding  | `cast-backer-ballot`                                        |
| **Admin Steward** | Authorizes payouts for completed phases    | `authorize-phase-payout`                                    |

---

## **Core Concepts**

### **Grants**

Scientists propose a grant that includes:

* Title and methodology
* Requested budget
* Number of experiment phases
* Proposal automatically enters a **review period** where backers vote.

### **Review Window**

* Grants have a **limited review period** (≈ 10 days in blocks).
* Backers can **endorse** or **oppose** proposals.
* After the window closes, a funding outcome is computed.

### **Backer Quorum**

* A proposal is **FUNDED** if endorsements ≥ **62%** of total backer weight.
* Otherwise, it's **REJECTED**.

### **Phases**

* Funds are allocated in **experiment phases**.
* Results must be submitted for each phase.
* Payouts require **Admin Steward** approval.

---

## **Key Constants**

| Constant             | Value        | Description                                    |
| -------------------- | ------------ | ---------------------------------------------- |
| `MIN_BACKER_STAKE`   | `u300`       | Minimum pledge per backer (in micro-STX)       |
| `REVIEW_WINDOW`      | `u960`       | Blocks allocated for backer voting (\~10 days) |
| `BACKER_QUORUM`      | `u620`       | Percentage approval required (62%)             |
| `MAX_GRANT_BUDGET`   | `u800000000` | Maximum allowable budget per grant             |
| `MIN_THESIS_LENGTH`  | `u12`        | Minimum characters for grant title             |
| `MIN_METHODS_LENGTH` | `u30`        | Minimum characters for methodology             |

---

## **Functions**

### **Grant Management**

#### `propose-grant`

```clarity
(contract-call? .sci-foundry propose-grant 
    "DNA Barcoding for Microbial Tracking" 
    "Detailed outline of methodologies and controls..." 
    u12000000 
    u3)
```

* **Description:** Submit a new research proposal.
* **Returns:** `(ok grant-id)`.

#### `draft-experiment-phase`

```clarity
(contract-call? .sci-foundry draft-experiment-phase 
    u1 
    u0 
    u4000000 
    "Design and optimize experimental primers")
```

* **Description:** Define experiment phase details.
* **Access:** Scientist only.

#### `submit-results`

```clarity
(contract-call? .sci-foundry submit-results 
    u1 
    u0 
    "ipfs://hash-or-url")
```

* **Description:** Attach experiment results for the current phase.

---

### **Backer Interaction**

#### `cast-backer-ballot`

```clarity
(contract-call? .sci-foundry cast-backer-ballot 
    u1 
    true 
    u500)
```

* **Description:** Backer votes to **endorse** a proposal.
* **Transfers:** STX from backer to contract.
* **Returns:** `(ok true)` if successful.

---

### **Admin Steward Controls**

#### `authorize-phase-payout`

```clarity
(contract-call? .sci-foundry authorize-phase-payout 
    u1 
    u0)
```

* **Description:** Releases funds for a completed phase.
* **Access:** Admin steward only.

---

### **Read-Only Functions**

| Function            | Purpose                                           |
| ------------------- | ------------------------------------------------- |
| `get-grant`         | Returns full grant details.                       |
| `get-phase`         | Returns details for a specific phase.             |
| `get-backer-ballot` | Shows a backer's pledged vote.                    |
| `get-grant-outcome` | Returns `FUNDED`, `REJECTED`, or `REVIEW_ACTIVE`. |
| `get-grant-counter` | Returns total grants proposed.                    |
| `get-backer-totals` | Shows total STX pledged by a backer.              |

---

## **Statuses**

### **Grant Status**

* `REVIEW` → proposal open for voting.
* `COMPLETED` → all phases funded and results accepted.

### **Phase Status**

* `PREPARING` → phase drafted but not started.
* `PEER_REVIEW` → results submitted, awaiting approval.
* `RELEASED` → payout authorized and phase closed.

### **Outcome Status**

* `REVIEW_ACTIVE` → still within voting period.
* `FUNDED` → quorum achieved.
* `REJECTED` → insufficient endorsements.

---

## **Deployment**

### **Requirements**

* [Clarinet](https://docs.hiro.so/clarinet/getting-started) ≥ v1.6.0
* Stacks testnet or mainnet connection

### **Steps**

1. **Clone Project**

   ```bash
   git clone https://github.com/your-org/scifoundry.git
   cd scifoundry
   ```

2. **Add Contract**
   Save the contract as:

   ```
   contracts/sci-foundry.clar
   ```

3. **Update Config**
   In `Clarinet.toml`:

   ```toml
   [contracts.sci-foundry]
   path = "contracts/sci-foundry.clar"
   ```

4. **Compile Contract**

   ```bash
   clarinet check
   ```

5. **Deploy to Testnet**

   ```bash
   clarinet deploy --network=testnet
   ```

---
