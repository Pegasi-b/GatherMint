;; title: GatherMint
;; version: 1.0.0
;; summary: Community gathering coordination with lightweight polls
;; description: GatherMint coordinates group event logistics, venue picks,
;;   and community gathering consensus through lightweight polls.

;; =====================
;; Constants
;; =====================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-EVENT-NOT-FOUND (err u101))
(define-constant ERR-POLL-NOT-FOUND (err u102))
(define-constant ERR-OPTION-NOT-FOUND (err u103))
(define-constant ERR-ALREADY-VOTED (err u104))
(define-constant ERR-EVENT-CANCELLED (err u105))
(define-constant ERR-POLL-CLOSED (err u106))
(define-constant ERR-INVALID-INPUT (err u107))
(define-constant ERR-ALREADY-RSVP (err u108))
(define-constant ERR-NOT-RSVP (err u109))
(define-constant ERR-MAX-OPTIONS (err u110))
(define-constant ERR-EVENT-FINALIZED (err u111))

;; Status values
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-CANCELLED u2)
(define-constant STATUS-FINALIZED u3)

;; Limits
(define-constant MAX-POLL-OPTIONS u10)

;; =====================
;; Data Variables
;; =====================

(define-data-var event-counter uint u0)
(define-data-var poll-counter uint u0)

;; =====================
;; Data Maps
;; =====================

;; Core event storage
(define-map events
  { event-id: uint }
  {
    organizer: principal,
    title: (string-ascii 80),
    description: (string-ascii 256),
    venue: (string-ascii 120),
    event-time: uint,
    status: uint,
    rsvp-count: uint,
    created-at: uint
  }
)

;; RSVP tracking per event per user
(define-map rsvps
  { event-id: uint, attendee: principal }
  { confirmed: bool }
)

;; Poll storage linked to an event
(define-map polls
  { poll-id: uint }
  {
    event-id: uint,
    creator: principal,
    question: (string-ascii 160),
    option-count: uint,
    is-open: bool,
    total-votes: uint,
    created-at: uint
  }
)

;; Individual poll options
(define-map poll-options
  { poll-id: uint, option-id: uint }
  {
    label: (string-ascii 80),
    vote-count: uint
  }
)

;; Track whether a user has voted in a poll
(define-map poll-votes
  { poll-id: uint, voter: principal }
  { option-id: uint }
)

;; Track polls belonging to an event (index by sequence)
(define-map event-polls
  { event-id: uint, index: uint }
  { poll-id: uint }
)

;; Number of polls per event
(define-map event-poll-count
  { event-id: uint }
  { count: uint }
)

;; =====================
;; Private Functions
;; =====================

(define-private (is-event-organizer (event-id uint) (caller principal))
  (match (map-get? events { event-id: event-id })
    event (is-eq (get organizer event) caller)
    false
  )
)

(define-private (is-event-active (event-id uint))
  (match (map-get? events { event-id: event-id })
    event (is-eq (get status event) STATUS-ACTIVE)
    false
  )
)

;; =====================
;; Public Functions
;; =====================

;; --- Event Management ---

;; Create a new community gathering event
(define-public (create-event
    (title (string-ascii 80))
    (description (string-ascii 256))
    (venue (string-ascii 120))
    (event-time uint)
  )
  (let
    (
      (new-id (+ (var-get event-counter) u1))
    )
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    (asserts! (> event-time u0) ERR-INVALID-INPUT)
    (map-set events
      { event-id: new-id }
      {
        organizer: tx-sender,
        title: title,
        description: description,
        venue: venue,
        event-time: event-time,
        status: STATUS-ACTIVE,
        rsvp-count: u0,
        created-at: stacks-block-height
      }
    )
    (var-set event-counter new-id)
    (ok new-id)
  )
)

;; Update event details (organizer only, must be active)
(define-public (update-event
    (event-id uint)
    (new-title (string-ascii 80))
    (new-description (string-ascii 256))
    (new-venue (string-ascii 120))
    (new-time uint)
  )
  (let
    (
      (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
    )
    (asserts! (is-eq (get organizer event) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status event) STATUS-ACTIVE) ERR-EVENT-CANCELLED)
    (asserts! (> (len new-title) u0) ERR-INVALID-INPUT)
    (map-set events
      { event-id: event-id }
      (merge event {
        title: new-title,
        description: new-description,
        venue: new-venue,
        event-time: new-time
      })
    )
    (ok true)
  )
)

;; Cancel an event (organizer only)
(define-public (cancel-event (event-id uint))
  (let
    (
      (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
    )
    (asserts! (is-eq (get organizer event) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status event) STATUS-ACTIVE) ERR-EVENT-CANCELLED)
    (map-set events
      { event-id: event-id }
      (merge event { status: STATUS-CANCELLED })
    )
    (ok true)
  )
)

;; Finalize an event (organizer only) - marks it as completed
(define-public (finalize-event (event-id uint))
  (let
    (
      (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
    )
    (asserts! (is-eq (get organizer event) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status event) STATUS-ACTIVE) ERR-EVENT-CANCELLED)
    (map-set events
      { event-id: event-id }
      (merge event { status: STATUS-FINALIZED })
    )
    (ok true)
  )
)

;; --- RSVP Management ---

;; RSVP to an event
(define-public (rsvp (event-id uint))
  (let
    (
      (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
    )
    (asserts! (is-eq (get status event) STATUS-ACTIVE) ERR-EVENT-CANCELLED)
    (asserts! (is-none (map-get? rsvps { event-id: event-id, attendee: tx-sender })) ERR-ALREADY-RSVP)
    (map-set rsvps
      { event-id: event-id, attendee: tx-sender }
      { confirmed: true }
    )
    (map-set events
      { event-id: event-id }
      (merge event { rsvp-count: (+ (get rsvp-count event) u1) })
    )
    (ok true)
  )
)

;; Cancel RSVP
(define-public (cancel-rsvp (event-id uint))
  (let
    (
      (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
      (existing-rsvp (unwrap! (map-get? rsvps { event-id: event-id, attendee: tx-sender }) ERR-NOT-RSVP))
    )
    (asserts! (get confirmed existing-rsvp) ERR-NOT-RSVP)
    (map-set rsvps
      { event-id: event-id, attendee: tx-sender }
      { confirmed: false }
    )
    (map-set events
      { event-id: event-id }
      (merge event { rsvp-count: (- (get rsvp-count event) u1) })
    )
    (ok true)
  )
)

;; --- Poll / Consensus Functions ---

;; Create a poll for an event (organizer only)
;; Options are added separately via add-poll-option
(define-public (create-poll
    (event-id uint)
    (question (string-ascii 160))
  )
  (let
    (
      (event (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
      (new-poll-id (+ (var-get poll-counter) u1))
      (current-poll-count (default-to { count: u0 } (map-get? event-poll-count { event-id: event-id })))
      (new-index (get count current-poll-count))
    )
    (asserts! (is-eq (get organizer event) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status event) STATUS-ACTIVE) ERR-EVENT-CANCELLED)
    (asserts! (> (len question) u0) ERR-INVALID-INPUT)
    (map-set polls
      { poll-id: new-poll-id }
      {
        event-id: event-id,
        creator: tx-sender,
        question: question,
        option-count: u0,
        is-open: true,
        total-votes: u0,
        created-at: stacks-block-height
      }
    )
    (map-set event-polls
      { event-id: event-id, index: new-index }
      { poll-id: new-poll-id }
    )
    (map-set event-poll-count
      { event-id: event-id }
      { count: (+ new-index u1) }
    )
    (var-set poll-counter new-poll-id)
    (ok new-poll-id)
  )
)

;; Add an option to a poll (poll creator only, poll must be open)
(define-public (add-poll-option
    (poll-id uint)
    (label (string-ascii 80))
  )
  (let
    (
      (poll (unwrap! (map-get? polls { poll-id: poll-id }) ERR-POLL-NOT-FOUND))
      (current-count (get option-count poll))
    )
    (asserts! (is-eq (get creator poll) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (get is-open poll) ERR-POLL-CLOSED)
    (asserts! (< current-count MAX-POLL-OPTIONS) ERR-MAX-OPTIONS)
    (asserts! (> (len label) u0) ERR-INVALID-INPUT)
    (map-set poll-options
      { poll-id: poll-id, option-id: current-count }
      { label: label, vote-count: u0 }
    )
    (map-set polls
      { poll-id: poll-id }
      (merge poll { option-count: (+ current-count u1) })
    )
    (ok current-count)
  )
)

;; Vote on a poll option
(define-public (vote (poll-id uint) (option-id uint))
  (let
    (
      (poll (unwrap! (map-get? polls { poll-id: poll-id }) ERR-POLL-NOT-FOUND))
      (option (unwrap! (map-get? poll-options { poll-id: poll-id, option-id: option-id }) ERR-OPTION-NOT-FOUND))
    )
    (asserts! (get is-open poll) ERR-POLL-CLOSED)
    (asserts! (is-event-active (get event-id poll)) ERR-EVENT-CANCELLED)
    (asserts! (< option-id (get option-count poll)) ERR-OPTION-NOT-FOUND)
    (asserts! (is-none (map-get? poll-votes { poll-id: poll-id, voter: tx-sender })) ERR-ALREADY-VOTED)
    ;; Record the vote
    (map-set poll-votes
      { poll-id: poll-id, voter: tx-sender }
      { option-id: option-id }
    )
    ;; Increment option vote count
    (map-set poll-options
      { poll-id: poll-id, option-id: option-id }
      (merge option { vote-count: (+ (get vote-count option) u1) })
    )
    ;; Increment total votes on poll
    (map-set polls
      { poll-id: poll-id }
      (merge poll { total-votes: (+ (get total-votes poll) u1) })
    )
    (ok true)
  )
)

;; Close a poll (poll creator only)
(define-public (close-poll (poll-id uint))
  (let
    (
      (poll (unwrap! (map-get? polls { poll-id: poll-id }) ERR-POLL-NOT-FOUND))
    )
    (asserts! (is-eq (get creator poll) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (get is-open poll) ERR-POLL-CLOSED)
    (map-set polls
      { poll-id: poll-id }
      (merge poll { is-open: false })
    )
    (ok true)
  )
)

;; =====================
;; Read-Only Functions
;; =====================

;; Get event details
(define-read-only (get-event (event-id uint))
  (map-get? events { event-id: event-id })
)

;; Get total number of events created
(define-read-only (get-event-count)
  (var-get event-counter)
)

;; Check if a user has RSVP'd to an event
(define-read-only (get-rsvp (event-id uint) (attendee principal))
  (map-get? rsvps { event-id: event-id, attendee: attendee })
)

;; Get poll details
(define-read-only (get-poll (poll-id uint))
  (map-get? polls { poll-id: poll-id })
)

;; Get total number of polls created
(define-read-only (get-poll-count)
  (var-get poll-counter)
)

;; Get a specific poll option
(define-read-only (get-poll-option (poll-id uint) (option-id uint))
  (map-get? poll-options { poll-id: poll-id, option-id: option-id })
)

;; Check how a user voted in a poll
(define-read-only (get-vote (poll-id uint) (voter principal))
  (map-get? poll-votes { poll-id: poll-id, voter: voter })
)

;; Get number of polls for an event
(define-read-only (get-event-poll-count (event-id uint))
  (default-to { count: u0 } (map-get? event-poll-count { event-id: event-id }))
)

;; Get a poll id by event and index
(define-read-only (get-event-poll (event-id uint) (index uint))
  (map-get? event-polls { event-id: event-id, index: index })
)

;; Check if an event is active
(define-read-only (check-event-active (event-id uint))
  (ok (is-event-active event-id))
)
