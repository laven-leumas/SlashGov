;; title: SlashGov
;; version: 1.0.0
;; summary: Network consensus governance contract for SlashGov
;; description: Enables community oversight of validator participation and penalties
;;              through a decentralized governance mechanism. Allows staking,
;;              validator registration, slash proposals, community voting, and
;;              penalty execution on the Stacks blockchain.

;; traits
;;

;; token definitions
;;

;; constants
;;

;; Contract owner / admin
(define-constant CONTRACT-OWNER tx-sender)

;; Governance parameters
(define-constant MIN-STAKE-AMOUNT       u1000000)  ;; 1 STX (in micro-STX)
(define-constant PROPOSAL-DURATION      u144)      ;; ~1 day in blocks (144 blocks/day)
(define-constant QUORUM-THRESHOLD       u30)       ;; 30% of total staked must vote
(define-constant PASS-THRESHOLD         u60)       ;; 60% of votes must be FOR to pass
(define-constant SLASH-PERCENTAGE       u10)       ;; 10% of validator stake slashed
(define-constant UNBONDING-PERIOD       u288)      ;; ~2 days unbonding period in blocks
(define-constant MAX-VALIDATORS         u100)

;; Proposal status values
(define-constant STATUS-ACTIVE    u1)
(define-constant STATUS-PASSED    u2)
(define-constant STATUS-REJECTED  u3)
(define-constant STATUS-EXECUTED  u4)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED          (err u100))
(define-constant ERR-ALREADY-REGISTERED      (err u101))
(define-constant ERR-VALIDATOR-NOT-FOUND     (err u102))
(define-constant ERR-INSUFFICIENT-STAKE      (err u103))
(define-constant ERR-PROPOSAL-NOT-FOUND      (err u104))
(define-constant ERR-PROPOSAL-NOT-ACTIVE     (err u105))
(define-constant ERR-PROPOSAL-EXPIRED        (err u106))
(define-constant ERR-PROPOSAL-STILL-ACTIVE   (err u107))
(define-constant ERR-ALREADY-VOTED           (err u108))
(define-constant ERR-QUORUM-NOT-MET          (err u109))
(define-constant ERR-PROPOSAL-NOT-PASSED     (err u110))
(define-constant ERR-UNBONDING-ACTIVE        (err u112))
(define-constant ERR-UNBONDING-NOT-COMPLETE  (err u113))
(define-constant ERR-NO-UNBONDING-REQUEST    (err u114))
(define-constant ERR-INVALID-INPUT           (err u116))
(define-constant ERR-MAX-VALIDATORS-REACHED  (err u117))
(define-constant ERR-VALIDATOR-INACTIVE      (err u118))
(define-constant ERR-NOT-STAKER              (err u119))

;; data vars
;;

(define-data-var proposal-count    uint u0)
(define-data-var validator-count   uint u0)
(define-data-var total-staked      uint u0)
(define-data-var treasury          uint u0)

;; data maps
;;

;; Validator registry
(define-map validators
  { validator: principal }
  {
    stake:           uint,
    registered-at:   uint,
    is-active:       bool,
    slash-count:     uint,
    total-slashed:   uint
  }
)

;; Staker registry (community members who stake to vote)
(define-map stakers
  { staker: principal }
  {
    stake:          uint,
    staked-at:      uint,
    unbonding-at:   (optional uint)
  }
)

;; Slash proposals
(define-map proposals
  { proposal-id: uint }
  {
    proposer:       principal,
    validator:      principal,
    description:    (string-utf8 256),
    created-at:     uint,
    expires-at:     uint,
    votes-for:      uint,
    votes-against:  uint,
    status:         uint
  }
)

;; Vote records - prevents double voting
(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool, weight: uint }
)

;; private functions
;;

;; Returns the validator data or triggers an error
(define-private (get-validator-or-err (validator principal))
  (match (map-get? validators { validator: validator })
    val (ok val)
    ERR-VALIDATOR-NOT-FOUND
  )
)

;; Returns the staker data or triggers an error
(define-private (get-staker-or-err (staker principal))
  (match (map-get? stakers { staker: staker })
    s (ok s)
    ERR-NOT-STAKER
  )
)

;; Returns the proposal data or triggers an error
(define-private (get-proposal-or-err (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    p (ok p)
    ERR-PROPOSAL-NOT-FOUND
  )
)

;; Checks whether quorum has been met: total votes >= QUORUM-THRESHOLD% of total-staked
(define-private (quorum-met? (votes-for uint) (votes-against uint))
  (let (
    (total-votes (+ votes-for votes-against))
    (ts (var-get total-staked))
  )
    (if (is-eq ts u0)
      false
      (>= (* total-votes u100) (* ts QUORUM-THRESHOLD))
    )
  )
)

;; Checks whether FOR votes exceed PASS-THRESHOLD% of all votes cast
(define-private (vote-passed? (votes-for uint) (votes-against uint))
  (let ((total-votes (+ votes-for votes-against)))
    (if (is-eq total-votes u0)
      false
      (>= (* votes-for u100) (* total-votes PASS-THRESHOLD))
    )
  )
)

;; public functions
;;

;; -------------------------------------------------------
;; Validator Management
;; -------------------------------------------------------

;; Register as a validator by staking micro-STX
(define-public (register-validator (stake-amount uint))
  (let (
    (caller        tx-sender)
    (current-count (var-get validator-count))
  )
    (asserts! (is-none (map-get? validators { validator: caller })) ERR-ALREADY-REGISTERED)
    (asserts! (>= stake-amount MIN-STAKE-AMOUNT) ERR-INSUFFICIENT-STAKE)
    (asserts! (< current-count MAX-VALIDATORS) ERR-MAX-VALIDATORS-REACHED)

    (try! (stx-transfer? stake-amount caller (as-contract tx-sender)))

    (map-set validators { validator: caller }
      {
        stake:          stake-amount,
        registered-at:  stacks-block-height,
        is-active:      true,
        slash-count:    u0,
        total-slashed:  u0
      }
    )

    (var-set validator-count (+ current-count u1))
    (var-set total-staked (+ (var-get total-staked) stake-amount))

    (ok true)
  )
)

;; Increase an existing validator's stake
(define-public (increase-validator-stake (additional-stake uint))
  (let (
    (caller tx-sender)
    (val (try! (get-validator-or-err caller)))
  )
    (asserts! (get is-active val) ERR-VALIDATOR-INACTIVE)
    (asserts! (> additional-stake u0) ERR-INVALID-INPUT)

    (try! (stx-transfer? additional-stake caller (as-contract tx-sender)))

    (map-set validators { validator: caller }
      (merge val { stake: (+ (get stake val) additional-stake) })
    )
    (var-set total-staked (+ (var-get total-staked) additional-stake))

    (ok true)
  )
)

;; Voluntarily deactivate as a validator and reclaim stake
(define-public (deregister-validator)
  (let (
    (caller       tx-sender)
    (val          (try! (get-validator-or-err caller)))
    (val-stake    (get stake val))
  )
    (asserts! (get is-active val) ERR-VALIDATOR-INACTIVE)

    (map-set validators { validator: caller }
      (merge val { is-active: false, stake: u0 })
    )

    (var-set total-staked (- (var-get total-staked) val-stake))
    (try! (as-contract (stx-transfer? val-stake tx-sender caller)))

    (ok true)
  )
)

;; -------------------------------------------------------
;; Staker Management (community voters)
;; -------------------------------------------------------

;; Stake micro-STX to gain voting power
(define-public (stake-tokens (amount uint))
  (let (
    (caller   tx-sender)
    (existing (map-get? stakers { staker: caller }))
  )
    (asserts! (>= amount MIN-STAKE-AMOUNT) ERR-INSUFFICIENT-STAKE)

    (try! (stx-transfer? amount caller (as-contract tx-sender)))

    (match existing
      s (map-set stakers { staker: caller }
          (merge s { stake: (+ (get stake s) amount) })
        )
      (map-set stakers { staker: caller }
        {
          stake:        amount,
          staked-at:    stacks-block-height,
          unbonding-at: none
        }
      )
    )

    (var-set total-staked (+ (var-get total-staked) amount))
    (ok true)
  )
)

;; Initiate unstaking (starts the unbonding period)
(define-public (initiate-unstake)
  (let (
    (caller tx-sender)
    (s      (try! (get-staker-or-err caller)))
  )
    (asserts! (is-none (get unbonding-at s)) ERR-UNBONDING-ACTIVE)
    (asserts! (> (get stake s) u0) ERR-INSUFFICIENT-STAKE)

    (map-set stakers { staker: caller }
      (merge s { unbonding-at: (some stacks-block-height) })
    )
    (ok true)
  )
)

;; Withdraw stake after the unbonding period has elapsed
(define-public (withdraw-stake)
  (let (
    (caller          tx-sender)
    (s               (try! (get-staker-or-err caller)))
    (unbonding-start (unwrap! (get unbonding-at s) ERR-NO-UNBONDING-REQUEST))
    (stake-amount    (get stake s))
  )
    (asserts! (>= stacks-block-height (+ unbonding-start UNBONDING-PERIOD)) ERR-UNBONDING-NOT-COMPLETE)

    (map-set stakers { staker: caller }
      (merge s { stake: u0, unbonding-at: none })
    )

    (var-set total-staked (- (var-get total-staked) stake-amount))
    (try! (as-contract (stx-transfer? stake-amount tx-sender caller)))

    (ok true)
  )
)

;; -------------------------------------------------------
;; Governance: Slash Proposals & Voting
;; -------------------------------------------------------

;; Submit a slash proposal against a validator
(define-public (propose-slash
    (validator   principal)
    (description (string-utf8 256))
  )
  (let (
    (caller      tx-sender)
    (proposal-id (+ (var-get proposal-count) u1))
    (val         (try! (get-validator-or-err validator)))
    (staker-data (try! (get-staker-or-err caller)))
  )
    (asserts! (> (get stake staker-data) u0) ERR-INSUFFICIENT-STAKE)
    (asserts! (is-none (get unbonding-at staker-data)) ERR-UNBONDING-ACTIVE)
    (asserts! (get is-active val) ERR-VALIDATOR-INACTIVE)
    (asserts! (> (len description) u0) ERR-INVALID-INPUT)

    (map-set proposals { proposal-id: proposal-id }
      {
        proposer:      caller,
        validator:     validator,
        description:   description,
        created-at:    stacks-block-height,
        expires-at:    (+ stacks-block-height PROPOSAL-DURATION),
        votes-for:     u0,
        votes-against: u0,
        status:        STATUS-ACTIVE
      }
    )

    (var-set proposal-count proposal-id)
    (ok proposal-id)
  )
)

;; Cast a vote on an active slash proposal
;; vote-for: true = support slash, false = oppose slash
(define-public (vote (proposal-id uint) (vote-for bool))
  (let (
    (caller   tx-sender)
    (proposal (try! (get-proposal-or-err proposal-id)))
    (s        (try! (get-staker-or-err caller)))
    (weight   (get stake s))
  )
    (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)
    (asserts! (< stacks-block-height (get expires-at proposal)) ERR-PROPOSAL-EXPIRED)
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: caller })) ERR-ALREADY-VOTED)
    (asserts! (> weight u0) ERR-INSUFFICIENT-STAKE)
    (asserts! (is-none (get unbonding-at s)) ERR-UNBONDING-ACTIVE)

    (map-set votes { proposal-id: proposal-id, voter: caller }
      { vote: vote-for, weight: weight }
    )

    (if vote-for
      (map-set proposals { proposal-id: proposal-id }
        (merge proposal { votes-for: (+ (get votes-for proposal) weight) })
      )
      (map-set proposals { proposal-id: proposal-id }
        (merge proposal { votes-against: (+ (get votes-against proposal) weight) })
      )
    )

    (ok true)
  )
)

;; Finalize a proposal after it has expired - resolves to PASSED or REJECTED
(define-public (finalize-proposal (proposal-id uint))
  (let (
    (proposal (try! (get-proposal-or-err proposal-id)))
    (vf       (get votes-for proposal))
    (va       (get votes-against proposal))
  )
    (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)
    (asserts! (>= stacks-block-height (get expires-at proposal)) ERR-PROPOSAL-STILL-ACTIVE)

    (let ((new-status
      (if (and (quorum-met? vf va) (vote-passed? vf va))
        STATUS-PASSED
        STATUS-REJECTED
      )))
      (map-set proposals { proposal-id: proposal-id }
        (merge proposal { status: new-status })
      )
      (ok new-status)
    )
  )
)

;; Execute a PASSED slash proposal: penalise the validator
(define-public (execute-slash (proposal-id uint))
  (let (
    (proposal  (try! (get-proposal-or-err proposal-id)))
    (validator (get validator proposal))
    (val       (try! (get-validator-or-err validator)))
    (v-stake   (get stake val))
    (slash-amt (/ (* v-stake SLASH-PERCENTAGE) u100))
  )
    (asserts! (is-eq (get status proposal) STATUS-PASSED) ERR-PROPOSAL-NOT-PASSED)

    (let ((remaining-stake (- v-stake slash-amt)))
      (map-set validators { validator: validator }
        (merge val
          {
            stake:         remaining-stake,
            slash-count:   (+ (get slash-count val) u1),
            total-slashed: (+ (get total-slashed val) slash-amt),
            is-active:     (> remaining-stake u0)
          }
        )
      )

      (var-set treasury (+ (var-get treasury) slash-amt))
      (var-set total-staked (- (var-get total-staked) slash-amt))

      (map-set proposals { proposal-id: proposal-id }
        (merge proposal { status: STATUS-EXECUTED })
      )

      (ok slash-amt)
    )
  )
)

;; Allow the contract owner to distribute treasury funds (e.g. to whistleblowers)
(define-public (distribute-treasury (recipient principal) (amount uint))
  (let ((t (var-get treasury)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= amount t) ERR-INSUFFICIENT-STAKE)
    (asserts! (> amount u0) ERR-INVALID-INPUT)

    (var-set treasury (- t amount))
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))

    (ok true)
  )
)

;; read only functions
;;

;; Get details of a validator
(define-read-only (get-validator (validator principal))
  (map-get? validators { validator: validator })
)

;; Get details of a staker
(define-read-only (get-staker (staker principal))
  (map-get? stakers { staker: staker })
)

;; Get details of a proposal
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

;; Get a voter's record for a specific proposal
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Check whether quorum and passing threshold are met for a proposal
(define-read-only (check-proposal-outcome (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal
    (let (
      (vf (get votes-for proposal))
      (va (get votes-against proposal))
    )
      (ok {
        quorum-met:   (quorum-met? vf va),
        vote-passed:  (vote-passed? vf va),
        votes-for:    vf,
        votes-against: va,
        status:       (get status proposal)
      })
    )
    ERR-PROPOSAL-NOT-FOUND
  )
)

;; Global governance stats
(define-read-only (get-governance-stats)
  {
    proposal-count:  (var-get proposal-count),
    validator-count: (var-get validator-count),
    total-staked:    (var-get total-staked),
    treasury:        (var-get treasury)
  }
)
