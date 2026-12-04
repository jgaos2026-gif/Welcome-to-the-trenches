# Trenches Core — domain contract draft

This document defines the extraction target for the browser demo. It is a design contract, not a claim that the C# implementation or Unity integration already exists.

## Ownership boundaries

- `CharacterState` owns one protagonist's personal money, energy, skills, experience, location, and relationship values.
- `HouseholdState` owns only explicitly shared property and shared accounts. It must not silently merge Marcus and Renee's personal cash.
- `WorldState` owns the logical tick, world clock, mission state, and version.
- `CandidateEvent` describes a proposed change. It is not yet a committed consequence.
- `CommittedEvent` is created only after validation and authorization.
- `SaveSnapshot` is a versioned projection of committed state, not the event authority itself.

## Required data shape

```csharp
public sealed record CharacterId(string Value);

public sealed record CharacterState(
    CharacterId Id,
    Vector2State Position,
    int Cash,
    float Energy,
    int Reputation,
    int Fear,
    IReadOnlyDictionary<string, int> Skills,
    IReadOnlyDictionary<string, int> Relationships,
    int Experience);

public sealed record WorldState(
    int SchemaVersion,
    long LogicalTick,
    float WorldHour,
    string MissionId,
    int MissionStep,
    IReadOnlyDictionary<CharacterId, CharacterState> Characters);

public sealed record CandidateEvent(
    string EventId,
    CharacterId Actor,
    long ExpectedWorldRevision,
    string EventType,
    IReadOnlyDictionary<string, string> Parameters);
```

The exact C# type choices remain open until the .NET project and tests are created. The contract intentionally avoids Unity types.

## State-change pipeline

1. **OBSERVED:** capture a player command and current logical tick.
2. **VERIFY:** check actor identity, event shape, and expected state revision.
3. **VALIDATE:** check preconditions and bounded effects (for example, cash cannot go below zero).
4. **CERTIFY:** obtain authorization from a separate consequence-gate interface. The gameplay resolver cannot certify its own candidate.
5. **COMMIT:** atomically apply the accepted event, append its receipt, and update the durable snapshot.

A failed stage produces no world-state mutation. Diagnostics may be recorded separately, but rejected candidates must not appear as committed consequences.

## Invariants

- Character IDs are stable and unique.
- Personal cash is non-negative and never shared by reference.
- Energy remains within [0, 100].
- Reputation and Fear are independent integer gauges.
- Relationship and skill values are keyed by stable IDs.
- Character switching changes the controlled actor, not character ownership or balances.
- A committed event is idempotent by event ID.
- A stale expected revision is rejected rather than silently rebased.
- Save migration is explicit and versioned.
- The durable committed state is authoritative; RAM is a cache.

## First deterministic tests

1. Same initial snapshot + same ordered commands + same logical ticks yields the same final snapshot.
2. Insufficient cash rejects a purchase without changing cash, energy, or journal.
3. A valid purchase debits exactly once, including when the same event ID is replayed.
4. Switching Marcus/Renee preserves separate balances and locations.
5. Energy cannot exceed 100 or fall below 0.
6. A stale world revision is rejected.
7. A rejected candidate cannot be labeled committed.
8. Interrupted save recovery returns the last complete committed snapshot.
9. Schema migration preserves character IDs and balances.
10. Event replay reproduces the same mission and relationship state.

## BCT/SB boundary

The prototype demonstrates ordinary deterministic state transitions and a local consequence journal only. It does not implement the full six-strand BCT system, SB688/SB689 certification, cryptographic signing, external anchoring, or tamper-resistant storage. Those are separate integration and verification milestones.
