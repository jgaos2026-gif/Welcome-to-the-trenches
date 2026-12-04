# Stitch Brick Expansion Protocol

**Status:** Architecture rule / implementation requirement. This document defines the expansion and acceptance policy; it does not claim that the protocol is implemented or that any brick has passed its tests.

## Purpose

Stitch Bricks let *Welcome to the Trenches* expand by adding complete, independently testable gameplay systems without making the existing playable foundation depend on unfinished work. A brick is a whole system boundary, not a tiny code fragment or an arbitrary collection of files.

The governing rule is:

> **Brick 1 must be a complete, proven playable slice before expansion begins. After that, add one whole system brick at a time. Every accepted brick must be independently testable, safely detachable, and unable to take the playable foundation down with it.**

## Brick 1: the protected playable foundation

Brick 1 is the minimum complete game slice. It must stand alone without any later brick installed.

Its acceptance scope is:

- A functioning core simulation loop and player control.
- One bounded, playable neighborhood block.
- A working save/load path that preserves the accepted player and world state.
- A repeatable play session that can be started, played, saved, exited, reloaded, and continued.
- Automated tests for core simulation invariants, save/load integrity, and restart behavior.

Brick 1 is not accepted merely because its systems are described, scaffolded, or visible in a design document. Its build, tests, and playable acceptance run must provide evidence. Until then, expansion work may be designed, but later bricks must not become dependencies of the playable foundation.

## The seven brick rules

Every brick must satisfy all seven rules before it is accepted:

1. **Whole-system boundary.** Define one complete gameplay system with a clear responsibility and explicit scope. Do not call a tiny component, isolated class, or handful of files a brick.
2. **Explicit contract.** Declare the brick's inputs, outputs, owned state, persistence needs, events, dependencies, versioning, and failure behavior. Access to another brick must pass through a documented interface.
3. **Independent verification.** Provide brick-level tests for normal behavior, invalid inputs, state invariants, persistence/migration where applicable, and failure cases. Tests must be runnable without requiring unrelated unfinished systems.
4. **Safe attachment.** Integration must use explicit, versioned interfaces and validate compatibility before the brick can affect committed game state.
5. **Safe detachment and failure isolation.** The brick must be disableable or removable without corrupting Brick 1, invalidating accepted saves, or leaving unresolved references. If unavailable, dependent features must fail closed or degrade gracefully; the core game must remain playable.
6. **Regression and data protection.** Run the existing accepted-brick suite after integration. Preserve committed player/world data, maintain save compatibility or provide tested migrations, and verify recovery from interrupted or failed operations.
7. **Evidence-based acceptance.** Record the exact build, test results, integration checks, known limitations, and acceptance decision. A design, stub, mock, or passing unit test alone does not prove a complete playable system.

A brick that fails any rule remains unaccepted and must not be treated as a required dependency of the playable game.

## Expansion sequence

Use this order for each new brick:

1. Specify the whole-system boundary and contract.
2. Implement the brick behind its interface.
3. Run its independent tests.
4. Attach it to the current accepted build.
5. Run compatibility, integration, and full regression tests.
6. Exercise disable/detach and recovery behavior.
7. Record evidence and accept or reject the brick.

Only one new brick is integrated for acceptance at a time. Do not stack multiple unaccepted systems and then attempt to debug the combined result. A rejected brick is isolated and repaired independently while the last accepted game remains the known-good baseline.

## Candidate system bricks

The following are examples of possible whole-system bricks, not a claim that they are implemented or accepted:

- Vehicles and driving.
- Businesses, employment, and commerce.
- Police, investigations, and justice systems.
- Jail and incarceration.
- Phone, contacts, and communications.
- VR presentation and input integration.
- Additional neighborhoods and city expansion.

The exact brick boundaries and order may be adjusted during design, but each accepted addition must obey the same seven rules.

## Dependency and compatibility policy

- Brick 1 must not import, call, or require a later optional brick to boot, simulate, save, load, or continue play.
- Bricks communicate through documented contracts rather than reaching into one another's internal state.
- Optional systems must have an explicit unavailable state and a safe fallback.
- A brick may not silently change another accepted brick's behavior, schema, or save semantics. Contract changes require versioning, compatibility tests, and reacceptance of affected integrations.
- Shared data has one declared owner. Detaching a brick must not delete data owned by the core or another brick.
- Save migrations must be tested in both upgrade and recovery scenarios. Never assume that removing code makes already-persisted data disappear safely.

## Required evidence record

For every brick, retain:

- Brick identifier, name, scope, owner, and version.
- Contract and declared dependencies.
- Build and test commands, environment, commit, and complete results.
- Independent test results and integration/regression results.
- Detach/disable and recovery test results.
- Save-schema changes and migration evidence, if any.
- Known failures, limitations, and unresolved obligations.
- Acceptance status: **DESIGNED**, **IN PROGRESS**, **REJECTED**, or **ACCEPTED**.

Only **ACCEPTED** bricks may be represented as part of the verified playable build. The existence of this protocol does not itself establish that Brick 1 or any expansion brick has passed acceptance.

## Relationship to the existing architecture

Stitch Bricks implement the modular expansion policy around the existing deterministic simulation, domain-state, persistence, and integrity boundaries. The existing consequence lifecycle remains:

`OBSERVED → VERIFY → VALIDATE → CERTIFY → COMMIT`

A brick's local tests do not replace the authoritative consequence gate, and a brick cannot certify its own output. The protocol complements the existing BCT and integrity architecture; it does not claim braid mathematics or modularity alone proves correctness.
