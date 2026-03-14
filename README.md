# GatherMint

Community gathering coordination with lightweight polls on the Stacks blockchain.

GatherMint coordinates group event logistics, venue picks, and community gathering consensus through lightweight polls. Built with Clarity smart contracts, it provides a decentralized system for creating events, managing RSVPs, and running polls to reach consensus on event details.

## Features

- **Event Management**: Create, update, cancel, and finalize community gathering events on-chain.
- **RSVP Tracking**: Attendees can RSVP to events, with on-chain confirmation and cancellation support.
- **Lightweight Polls**: Event organizers can create polls with up to 10 options to gather community input on venues, times, or any other logistics.
- **Consensus Voting**: Community members cast one vote per poll, with transparent on-chain tallying.
- **Organizer Controls**: Only event organizers can modify events, create polls, add options, and close polls.
- **Event Lifecycle**: Events follow a clear lifecycle from active to finalized or cancelled.

## Architecture

### Data Maps

| Map | Purpose |
|---|---|
| `events` | Core event storage (title, description, venue, time, status, RSVP count) |
| `rsvps` | Tracks RSVP status per event per attendee |
| `polls` | Poll storage linked to an event (question, option count, open/closed, vote totals) |
| `poll-options` | Individual poll option labels and vote counts |
| `poll-votes` | Records each user's vote per poll (one vote per user) |
| `event-polls` | Index mapping from event to its polls by sequence |
| `event-poll-count` | Number of polls created for each event |

### Constants

#### Error Codes

| Constant | Code | Description |
|---|---|---|
| `ERR-NOT-AUTHORIZED` | `u100` | Caller is not the organizer or poll creator |
| `ERR-EVENT-NOT-FOUND` | `u101` | No event exists with the given ID |
| `ERR-POLL-NOT-FOUND` | `u102` | No poll exists with the given ID |
| `ERR-OPTION-NOT-FOUND` | `u103` | No poll option exists with the given ID |
| `ERR-ALREADY-VOTED` | `u104` | Caller has already voted in this poll |
| `ERR-EVENT-CANCELLED` | `u105` | Event is not active (cancelled or finalized) |
| `ERR-POLL-CLOSED` | `u106` | Poll is no longer open for votes or modifications |
| `ERR-INVALID-INPUT` | `u107` | Input validation failed (empty title, zero time, etc.) |
| `ERR-ALREADY-RSVP` | `u108` | Caller has already RSVP'd to this event |
| `ERR-NOT-RSVP` | `u109` | Caller has not RSVP'd or already cancelled |
| `ERR-MAX-OPTIONS` | `u110` | Poll has reached the maximum of 10 options |
| `ERR-EVENT-FINALIZED` | `u111` | Event has been finalized |

#### Status Values

| Constant | Value | Meaning |
|---|---|---|
| `STATUS-ACTIVE` | `u1` | Event is active and accepting RSVPs/polls |
| `STATUS-CANCELLED` | `u2` | Event has been cancelled by the organizer |
| `STATUS-FINALIZED` | `u3` | Event has been completed/finalized by the organizer |

## Contract Functions

### Event Management

#### `create-event`

Creates a new community gathering event.

| Parameter | Type | Description |
|---|---|---|
| `title` | `string-ascii 80` | Event title (must be non-empty) |
| `description` | `string-ascii 256` | Event description |
| `venue` | `string-ascii 120` | Venue name or location |
| `event-time` | `uint` | Event timestamp (must be greater than zero) |

**Returns:** `(ok uint)` -- the new event ID.

**Authorization:** Any user can create an event.

---

#### `update-event`

Updates the details of an existing event.

| Parameter | Type | Description |
|---|---|---|
| `event-id` | `uint` | ID of the event to update |
| `new-title` | `string-ascii 80` | Updated title (must be non-empty) |
| `new-description` | `string-ascii 256` | Updated description |
| `new-venue` | `string-ascii 120` | Updated venue |
| `new-time` | `uint` | Updated event timestamp |

**Returns:** `(ok true)` on success.

**Authorization:** Organizer only. Event must be active.

---

#### `cancel-event`

Cancels an active event. Sets the event status to cancelled.

| Parameter | Type | Description |
|---|---|---|
| `event-id` | `uint` | ID of the event to cancel |

**Returns:** `(ok true)` on success.

**Authorization:** Organizer only. Event must be active.

---

#### `finalize-event`

Marks an active event as finalized/completed.

| Parameter | Type | Description |
|---|---|---|
| `event-id` | `uint` | ID of the event to finalize |

**Returns:** `(ok true)` on success.

**Authorization:** Organizer only. Event must be active.

---

### RSVP Management

#### `rsvp`

RSVP to an active event. Increments the event's RSVP count.

| Parameter | Type | Description |
|---|---|---|
| `event-id` | `uint` | ID of the event to RSVP to |

**Returns:** `(ok true)` on success.

**Authorization:** Any user. Cannot RSVP twice. Event must be active.

---

#### `cancel-rsvp`

Cancels an existing RSVP. Decrements the event's RSVP count.

| Parameter | Type | Description |
|---|---|---|
| `event-id` | `uint` | ID of the event |

**Returns:** `(ok true)` on success.

**Authorization:** Must have an existing confirmed RSVP.

---

### Poll / Consensus Functions

#### `create-poll`

Creates a new poll attached to an event. Options are added separately via `add-poll-option`.

| Parameter | Type | Description |
|---|---|---|
| `event-id` | `uint` | ID of the event this poll belongs to |
| `question` | `string-ascii 160` | The poll question (must be non-empty) |

**Returns:** `(ok uint)` -- the new poll ID.

**Authorization:** Event organizer only. Event must be active.

---

#### `add-poll-option`

Adds a voting option to an existing poll.

| Parameter | Type | Description |
|---|---|---|
| `poll-id` | `uint` | ID of the poll |
| `label` | `string-ascii 80` | Option label text (must be non-empty) |

**Returns:** `(ok uint)` -- the option ID (zero-indexed).

**Authorization:** Poll creator only. Poll must be open. Maximum 10 options per poll.

---

#### `vote`

Casts a vote for a specific option in a poll. Each user may vote only once per poll.

| Parameter | Type | Description |
|---|---|---|
| `poll-id` | `uint` | ID of the poll |
| `option-id` | `uint` | ID of the option to vote for |

**Returns:** `(ok true)` on success.

**Authorization:** Any user. Cannot vote twice. Poll must be open. Event must be active.

---

#### `close-poll`

Closes a poll so that no further votes can be cast.

| Parameter | Type | Description |
|---|---|---|
| `poll-id` | `uint` | ID of the poll to close |

**Returns:** `(ok true)` on success.

**Authorization:** Poll creator only. Poll must currently be open.

---

### Read-Only Functions

#### `get-event`

Returns the full details of an event, or `none` if not found.

| Parameter | Type | Description |
|---|---|---|
| `event-id` | `uint` | ID of the event |

---

#### `get-event-count`

Returns the total number of events created. Takes no parameters.

---

#### `get-rsvp`

Returns the RSVP record for a given attendee and event, or `none`.

| Parameter | Type | Description |
|---|---|---|
| `event-id` | `uint` | ID of the event |
| `attendee` | `principal` | Address of the attendee |

---

#### `get-poll`

Returns the full details of a poll, or `none` if not found.

| Parameter | Type | Description |
|---|---|---|
| `poll-id` | `uint` | ID of the poll |

---

#### `get-poll-count`

Returns the total number of polls created. Takes no parameters.

---

#### `get-poll-option`

Returns a specific poll option (label and vote count), or `none`.

| Parameter | Type | Description |
|---|---|---|
| `poll-id` | `uint` | ID of the poll |
| `option-id` | `uint` | ID of the option |

---

#### `get-vote`

Returns how a specific user voted in a poll, or `none` if they have not voted.

| Parameter | Type | Description |
|---|---|---|
| `poll-id` | `uint` | ID of the poll |
| `voter` | `principal` | Address of the voter |

---

#### `get-event-poll-count`

Returns the number of polls associated with an event.

| Parameter | Type | Description |
|---|---|---|
| `event-id` | `uint` | ID of the event |

---

#### `get-event-poll`

Returns the poll ID at a given index for an event, or `none`.

| Parameter | Type | Description |
|---|---|---|
| `event-id` | `uint` | ID of the event |
| `index` | `uint` | Zero-based index of the poll within the event |

---

#### `check-event-active`

Returns `(ok true)` if the event is active, `(ok false)` otherwise.

| Parameter | Type | Description |
|---|---|---|
| `event-id` | `uint` | ID of the event |

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or later)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for mainnet/testnet deployment)

### Setup

1. Install Clarinet:

```bash
brew install clarinet
```

Or via cargo:

```bash
cargo install clarinet-cli
```

2. Create a new Clarinet project:

```bash
clarinet new gathermint
cd gathermint
```

3. Add the contract to the project:

```bash
cp path/to/gathermint.clar contracts/gathermint.clar
```

4. Register the contract in `Clarinet.toml` under `[contracts]`:

```toml
[contracts.gathermint]
path = "contracts/gathermint.clar"
clarity_version = 2
epoch = 2.5
```

### Testing

Run the Clarinet console for interactive testing:

```bash
clarinet console
```

Example session in the console:

```clarity
;; Create an event
(contract-call? .gathermint create-event "Community Meetup" "Monthly meetup for builders" "Downtown Hub" u1700000000)
;; Returns: (ok u1)

;; RSVP to the event
(contract-call? .gathermint rsvp u1)
;; Returns: (ok true)

;; Create a poll for the event
(contract-call? .gathermint create-poll u1 "Which day works best?")
;; Returns: (ok u1)

;; Add options to the poll
(contract-call? .gathermint add-poll-option u1 "Saturday")
;; Returns: (ok u0)
(contract-call? .gathermint add-poll-option u1 "Sunday")
;; Returns: (ok u1)

;; Vote on the poll
(contract-call? .gathermint vote u1 u0)
;; Returns: (ok true)

;; Check results
(contract-call? .gathermint get-poll-option u1 u0)
;; Returns: (some {label: "Saturday", vote-count: u1})
```

Run unit tests:

```bash
clarinet test
```

Check the contract for errors:

```bash
clarinet check
```

## Deployment

### Testnet

1. Generate a deployment plan:

```bash
clarinet deployments generate --testnet
```

2. Review and edit the generated plan at `deployments/default.testnet-plan.yaml`.

3. Apply the deployment:

```bash
clarinet deployments apply --testnet
```

### Mainnet

1. Generate a mainnet deployment plan:

```bash
clarinet deployments generate --mainnet
```

2. Review the plan at `deployments/default.mainnet-plan.yaml`. Verify the deployer address and fee estimates.

3. Apply the deployment:

```bash
clarinet deployments apply --mainnet
```

After deployment, interact with the contract using the Stacks API or any compatible wallet and dApp frontend.

## Usage Flow

1. **Organizer creates an event** with a title, description, venue, and time.
2. **Community members RSVP** to indicate attendance.
3. **Organizer creates polls** to gather consensus on logistics (venue alternatives, time preferences, activities).
4. **Organizer adds options** to each poll.
5. **Community members vote** on their preferred option (one vote per person per poll).
6. **Organizer closes polls** once voting is complete and reviews results via read-only functions.
7. **Organizer finalizes the event** after all details are settled, or cancels if needed.

## License

This project is open source. See the repository for license details.