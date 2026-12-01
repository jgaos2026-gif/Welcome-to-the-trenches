using System;
using Trenches.Core.Domain;
using Trenches.Core.NPC;
using Trenches.Core.World;
using Xunit;

namespace Trenches.Core.Tests
{
    public sealed class CoreBehaviorTests
    {
        [Fact]
        public void ReputationAndFearRemainIndependent()
        {
            var candidate = ConversationChoiceResolver.Resolve(
                ConversationInput.DPadLeft, new ConversationContext());

            Assert.Equal(2f, candidate.ReputationDelta);
            Assert.Equal(0f, candidate.FearDelta);
        }

        [Fact]
        public void AggressiveChoiceChangesFearCandidateOnly()
        {
            var candidate = ConversationChoiceResolver.Resolve(
                ConversationInput.DPadRight, new ConversationContext());

            Assert.Equal(0f, candidate.ReputationDelta);
            Assert.Equal(2f, candidate.FearDelta);
        }

        [Fact]
        public void ContextualActionDoesNotInventAnActionWhenUnavailable()
        {
            var candidate = ConversationChoiceResolver.Resolve(
                ConversationInput.DPadUp, new ConversationContext());

            Assert.Equal(ConversationIntent.NoAction, candidate.Intent);
            Assert.Equal(0f, candidate.ReputationDelta);
            Assert.Equal(0f, candidate.FearDelta);
        }

        [Fact]
        public void DownExitsWithoutGaugeChanges()
        {
            var candidate = ConversationChoiceResolver.Resolve(
                ConversationInput.DPadDown, new ConversationContext());

            Assert.True(candidate.EndsConversation);
            Assert.Equal(0f, candidate.ReputationDelta);
            Assert.Equal(0f, candidate.FearDelta);
        }

        [Fact]
        public void VisibleWeaponCausesCivilianToRetreat()
        {
            var context = new NpcCognitionContext
            {
                Perception = new NpcPerception { SeesPlayer = true, SeesWeapon = true }
            };

            Assert.Equal(NpcBehavior.Retreat, AvaLiteCognition.Evaluate(context));
        }

        [Fact]
        public void OnDutyNpcSeeksHelpWhenWeaponIsVisible()
        {
            var context = new NpcCognitionContext
            {
                IsOnDuty = true,
                Perception = new NpcPerception { SeesPlayer = true, SeesWeapon = true }
            };

            Assert.Equal(NpcBehavior.SeekHelp, AvaLiteCognition.Evaluate(context));
        }

        [Fact]
        public void CharacterStateRejectsInvalidBodyValues()
        {
            var state = new CharacterWorldState
            {
                CharacterId = "player-001",
                Body = new BodyState { MuscleMass = 1.5f }
            };

            Assert.Throws<InvalidOperationException>(() => state.Validate());
        }

        [Fact]
        public void InventoryRejectsCapacityOverflow()
        {
            var container = new InventoryContainer
            {
                ContainerId = "trunk-001",
                CapacityKg = 10f
            };
            container.Items.Add(new InventoryItem
            {
                ItemId = "item-001",
                DefinitionId = "toolbox",
                WeightKg = 12f
            });

            Assert.Throws<InvalidOperationException>(() => container.Validate());
        }

        [Fact]
        public void SimulationClockAdvancesOnlyByExplicitTicks()
        {
            var clock = new SimulationClock(10);

            Assert.Equal(15, clock.Advance(5));
            Assert.Throws<ArgumentOutOfRangeException>(() => clock.Advance(-1));
        }
    }
}
