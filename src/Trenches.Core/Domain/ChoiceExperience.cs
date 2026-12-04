using System;
using System.Collections.Generic;

namespace Trenches.Core.Domain
{
    public enum ExperienceSkill
    {
        Combat,
        Fitness,
        Driving,
        Work,
        Negotiation,
        Survival,
        Caretaking,
        Craftsmanship,
        StreetKnowledge
    }

    public sealed class ChoiceExperienceEvent
    {
        public string EventId { get; set; } = string.Empty;
        public string CharacterId { get; set; } = string.Empty;
        public long LogicalTick { get; set; }
        public string ChoiceId { get; set; } = string.Empty;
        public ExperienceSkill Skill { get; set; }
        public int ExperiencePoints { get; set; }
        public float CourageDelta { get; set; }
        public float CautionDelta { get; set; }
        public float EmpathyDelta { get; set; }
        public float DisciplineDelta { get; set; }
        public float ImpulsivityDelta { get; set; }

        public void Validate()
        {
            if (string.IsNullOrWhiteSpace(EventId) ||
                string.IsNullOrWhiteSpace(CharacterId) ||
                string.IsNullOrWhiteSpace(ChoiceId))
                throw new InvalidOperationException("Event, character, and choice IDs are required.");
            if (LogicalTick < 0)
                throw new InvalidOperationException("LogicalTick cannot be negative.");
            if (ExperiencePoints < 1 || ExperiencePoints > 1000)
                throw new InvalidOperationException("ExperiencePoints must be between 1 and 1000.");

            RequireFinite(CourageDelta, nameof(CourageDelta));
            RequireFinite(CautionDelta, nameof(CautionDelta));
            RequireFinite(EmpathyDelta, nameof(EmpathyDelta));
            RequireFinite(DisciplineDelta, nameof(DisciplineDelta));
            RequireFinite(ImpulsivityDelta, nameof(ImpulsivityDelta));
        }

        private static void RequireFinite(float value, string name)
        {
            if (float.IsNaN(value) || float.IsInfinity(value))
                throw new InvalidOperationException(name + " must be finite.");
        }
    }

    [Serializable]
    public sealed class SkillExperience
    {
        public ExperienceSkill Skill { get; set; }
        public int TotalExperience { get; set; }
        public int Level => 1 + (TotalExperience / 100);
    }

    [Serializable]
    public sealed class CharacterExperience
    {
        private readonly List<ChoiceExperienceEvent> _history = new List<ChoiceExperienceEvent>();
        private readonly List<SkillExperience> _skills = new List<SkillExperience>();

        public string CharacterId { get; set; } = string.Empty;
        public float Courage { get; private set; } = 50f;
        public float Caution { get; private set; } = 50f;
        public float Empathy { get; private set; } = 50f;
        public float Discipline { get; private set; } = 50f;
        public float Impulsivity { get; private set; } = 50f;
        public IReadOnlyList<ChoiceExperienceEvent> History => _history.AsReadOnly();
        public IReadOnlyList<SkillExperience> Skills => _skills.AsReadOnly();

        // Call only after the authoritative consequence gate accepts the choice.
        // Duplicate event IDs are ignored, making replay idempotent.
        public bool ApplyCommitted(ChoiceExperienceEvent experienceEvent)
        {
            if (experienceEvent == null) throw new ArgumentNullException(nameof(experienceEvent));
            experienceEvent.Validate();

            if (!string.Equals(CharacterId, experienceEvent.CharacterId, StringComparison.Ordinal))
                throw new InvalidOperationException("Experience event belongs to a different character.");

            foreach (var existing in _history)
                if (string.Equals(existing.EventId, experienceEvent.EventId, StringComparison.Ordinal))
                    return false;

            var skill = FindOrCreateSkill(experienceEvent.Skill);
            if (skill.TotalExperience > int.MaxValue - experienceEvent.ExperiencePoints)
                throw new InvalidOperationException("Skill experience overflow.");

            skill.TotalExperience += experienceEvent.ExperiencePoints;
            Courage = Clamp(Courage + experienceEvent.CourageDelta);
            Caution = Clamp(Caution + experienceEvent.CautionDelta);
            Empathy = Clamp(Empathy + experienceEvent.EmpathyDelta);
            Discipline = Clamp(Discipline + experienceEvent.DisciplineDelta);
            Impulsivity = Clamp(Impulsivity + experienceEvent.ImpulsivityDelta);
            _history.Add(experienceEvent);
            return true;
        }

        public int GetExperience(ExperienceSkill skill)
        {
            var progress = FindSkill(skill);
            return progress == null ? 0 : progress.TotalExperience;
        }

        private SkillExperience FindOrCreateSkill(ExperienceSkill skill)
        {
            var existing = FindSkill(skill);
            if (existing != null) return existing;
            var created = new SkillExperience { Skill = skill };
            _skills.Add(created);
            return created;
        }

        private SkillExperience FindSkill(ExperienceSkill skill)
        {
            foreach (var progress in _skills)
                if (progress.Skill == skill) return progress;
            return null;
        }

        private static float Clamp(float value) => Math.Max(0f, Math.Min(100f, value));
    }
}
