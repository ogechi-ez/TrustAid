# TrustAid

## Overview

TrustAid is a decentralized charity donation platform with milestone-based tracking. It enables transparent fundraising, donation history recording, milestone verification, and controlled fund withdrawals.

## Features

* Charity registration with goals, duration, and categories
* Secure donations with optional anonymity and messages
* Donation history tracking per donor
* Milestone creation, evidence submission, and verification
* Platform fee deductions on withdrawals
* Admin verification of charities and milestones
* Charity status updates (active, paused, completed, suspended)

## Functions

### Public Functions

* `register-charity (name description category target-amount duration)`
  Register a new charity campaign.

* `donate (charity-id amount anonymous message)`
  Donate STX to a charity with optional anonymity and message.

* `add-milestone (charity-id milestone-id description required-amount)`
  Add a milestone to a charity.

* `submit-milestone-evidence (charity-id milestone-id evidence)`
  Submit evidence for a milestone.

* `verify-milestone (charity-id milestone-id)`
  Admin verifies a milestone.

* `withdraw-funds (charity-id milestone-id amount)`
  Organizer withdraws verified milestone funds.

* `verify-charity (charity-id)`
  Admin verifies a charity.

* `update-charity-status (charity-id new-status)`
  Organizer or admin updates charity status.

### Read-only Functions

* `get-charity (charity-id)`
  Get charity details.

* `get-donation (charity-id donor)`
  Get donation details of a donor.

* `get-donation-history (charity-id donation-id)`
  Get specific donation record.

* `get-milestone (charity-id milestone-id)`
  Get milestone details.

* `get-charity-withdrawals (charity-id)`
  Get withdrawal history of a charity.

* `get-charity-count`
  Get total registered charities.

* `get-platform-fee`
  Get platform fee percentage.

* `get-charity-progress (charity-id)`
  Get progress summary including raised percentage, remaining amount, and time left.

* `can-withdraw-funds (charity-id milestone-id)`
  Check if funds can be withdrawn for a milestone.

## Data Structures

* **charities**: Stores charity details including organizer, funding goals, and status.
* **donations**: Tracks donor-specific contributions.
* **donation-history**: Records every donation with timestamp and message.
* **charity-milestones**: Stores milestone details and evidence.
* **milestone-votes**: Records community votes for milestones.
* **charity-withdrawals**: Tracks withdrawal amounts and timestamps.
* **donation-counters**: Tracks number of donations per charity.

## Error Codes

* `ERR-CHARITY-NOT-FOUND (u1700)` Charity not found
* `ERR-NOT-AUTHORIZED (u1701)` Unauthorized action
* `ERR-INSUFFICIENT-FUNDS (u1702)` Insufficient funds
* `ERR-CAMPAIGN-ENDED (u1703)` Campaign has ended
* `ERR-INVALID-AMOUNT (u1704)` Invalid amount
* `ERR-MILESTONE-NOT-FOUND (u1705)` Milestone not found
* `ERR-ALREADY-VERIFIED (u1706)` Already verified
* `ERR-FUNDS_LOCKED (u1707)` Funds locked until milestone verification
