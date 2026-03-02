## Summary

This PR introduces a complete blockchain-based calendar conflict resolution system with two smart contracts that work together to manage scheduling conflicts through probabilistic RSVPs and cryptographically validated excuses.

## Changes

### New Contracts

#### 1. maybe-attend-speculator.clar (350 lines)
A comprehensive event management system that enables probabilistic attendance tracking:

**Key Features:**
- Event creation and lifecycle management
- Probabilistic RSVP system (10-100% confidence levels)
- Real-time conflict detection between overlapping events
- User statistics and reliability scoring
- Attendance tracking and reputation updates
- Administrative controls for system parameters

**Core Functions:**
- `create-event` - Initialize new calendar events with time bounds and participant limits
- `submit-rsvp` - Register attendance intent with confidence percentage
- `update-rsvp` - Modify existing RSVP confidence and notes
- `cancel-rsvp` - Remove participation from events
- `mark-attendance` - Event creators record actual attendance
- `check-time-conflict` - Detect scheduling overlaps
- `calculate-weighted-probability` - Compute event utilization metrics

**Data Structures:**
- Events map with full metadata (title, description, timestamps, capacity)
- RSVP tracking with confidence levels and status
- User statistics for reliability scoring
- Conflict detection maps

#### 2. meeting-escape-hatch.clar (433 lines)
A sophisticated excuse generation and validation system with reputation management:

**Key Features:**
- Cryptographically verifiable excuse generation
- Six excuse categories (emergency, health, family, work, technical, other)
- Reputation-based access control
- Cooldown periods to prevent abuse
- Emergency override mechanism for trusted users
- Validator system for excuse verification
- Trust level progression based on validation history

**Core Functions:**
- `generate-excuse` - Create cryptographically signed excuse with reason hash
- `validate-excuse` - Third-party validation with reputation impact
- `emergency-override` - High-trust users bypass cooldowns
- `revoke-excuse` - Cancel unvalidated excuses
- `check-cooldown` - Verify time-based usage restrictions
- `calculate-credibility` - Compute excuse plausibility scores

**Reputation System:**
- Dynamic scoring based on usage patterns
- Trust levels (1-10) unlock additional features
- Penalty system for invalid excuses
- Reward system for validated excuses

### Technical Implementation

**Security Features:**
- Principal-based authentication for all state changes
- Owner-only admin functions
- Validation checks on all inputs
- Cryptographic hashing for excuse privacy
- Immutable audit trail via blockchain storage

**Data Validation:**
- Time bounds checking for events
- Confidence level constraints (10-100%)
- Capacity limits enforcement
- Category validation
- Reputation threshold requirements

**Performance Optimizations:**
- Efficient map lookups
- Minimal storage footprint
- Read-only functions for gas-free queries
- Batch operations where possible

## Testing

All contracts pass `clarinet check` validation with clean syntax. The contracts include:
- 13 error constants for comprehensive error handling
- Input validation on all public functions
- Edge case handling for boundary conditions

## Configuration

Updated `Clarinet.toml` with both contract definitions and proper path configurations.

## Impact

This system provides:
1. **Transparent Scheduling** - All RSVPs and conflicts recorded on-chain
2. **Reputation Incentives** - Users rewarded for honest behavior
3. **Flexible Commitments** - Probabilistic attendance reduces over-commitment
4. **Verifiable Excuses** - Cryptographic validation prevents abuse
5. **Decentralized Coordination** - No central authority required

## Future Enhancements

Potential additions for future iterations:
- Cross-contract integration between RSVP and excuse systems
- Advanced conflict resolution algorithms
- Integration with external calendar APIs
- Mobile-friendly interfaces
- Analytics dashboard for usage patterns

## Dependencies

- Clarity 2.0+
- Stacks blockchain
- Clarinet development environment

## Code Quality

- Clean, readable Clarity syntax
- Comprehensive inline documentation
- Consistent naming conventions
- Proper error handling throughout
- Modular function design

## Migration Notes

No migration required - these are new contracts with no existing state to preserve.
