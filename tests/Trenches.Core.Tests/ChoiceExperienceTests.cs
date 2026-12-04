using System;
using Trenches.Core.Domain;
using Xunit;

namespace Trenches.Core.Tests
{
    public sealed class ChoiceExperienceTests
    {
        private static ChoiceExperienceEvent Event(string id = "evt-1")
        {
            return new ChoiceExperienceEvent
            {
                EventId = id,
                CharacterId = "marcus",
                LogicalTick = 120,
                ChoiceId = "help-neighbor",
                Skill = ExperienceSkill.Caretaking,
                ExperiencePoints = 20,
                EmpathyDelta = 2f,
                DisciplineDelta = 1f
            };
        }

        [Fact]
        public void CommittedChoiceBuildsSkillAndCharacterTraits()
        {
            var character = new CharacterExperience { CharacterId = "marcus" };

            Assert.True(character.ApplyCommitted(Event()));

            Assert.Equal(20, character.GetExperience(ExperienceSkill.Caretaking));
            Assert.Equal(1, Assert.Single(character.Skills).Level);
            Assert.Equal(52f, character.Empathy);
            Assert.Equal(51f, character.Discipline);
            Assert.Single(character.History);
        }

        [Fact]
        public void SkillLevelAdvancesFromRepeatedRelevantExperience()
        {
            var character = new CharacterExperience { CharacterId = "marcus" };
            var first = Event("evt-1");
            var second = Event("evt-2");
            second.ExperiencePoints = 80;

            character.ApplyCommitted(first);
            character.ApplyCommitted(second);

            Assert.Equal(100, character.GetExperience(ExperienceSkill.Caretaking));
            Assert.Equal(2, Assert.Single(character.Skills).Level);
        }

        [Fact]
        public void ReplayingSameEventDoesNotDoubleAwardExperience()
        {
            var character = new CharacterExperience { CharacterId = "marcus" };
            var committed = Event();

            Assert.True(character.ApplyCommitted(committed));
            Assert.False(character.ApplyCommitted(committed));

            Assert.Equal(20, character.GetExperience(ExperienceSkill.Caretaking));
            Assert.Single(character.History);
        }

        [Fact]
        public void EventForAnotherCharacterIsRejected()
        {
            var character = new CharacterExperience { CharacterId = "renee" };

            Assert.Throws<InvalidOperationException>(() => character.ApplyCommitted(Event()));
        }

        [Fact]
        public void InvalidExperienceIsRejected()
        {
            var character = new CharacterExperience { CharacterId = "marcus" };
            var invalid = Event();
            invalid.ExperiencePoints = 0;

            Assert.Throws<InvalidOperationException>(() => character.ApplyCommitted(invalid));
        }

        [Fact]
        public void TraitsClampIndependentlyAndAreNotAMoralityScore()
        {
            var character = new CharacterExperience { CharacterId = "marcus" };
            var eventA = Event();
            eventA.CourageDelta = 80f;
            eventA.EmpathyDelta = -80f;

            character.ApplyCommitted(eventA);

            Assert.Equal(100f, character.Courage);
            Assert.Equal(0f, character.Empathy);
            Assert.Equal(50f, character.Caution);
        }
    }
}
