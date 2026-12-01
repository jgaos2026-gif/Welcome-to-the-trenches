using System;

namespace Trenches.Core.Domain
{
    [Serializable]
    public sealed class BodyState
    {
        public float MuscleMass { get; set; }
        public float BodyFat { get; set; }
        public float Stamina { get; set; } = 100f;
        public float Fatigue { get; set; }
        public float Calories { get; set; }
        public float Hydration { get; set; } = 100f;
        public float SleepDebt { get; set; }

        public void Validate()
        {
            RequireUnit(MuscleMass, nameof(MuscleMass));
            RequireUnit(BodyFat, nameof(BodyFat));
            RequirePercent(Stamina, nameof(Stamina));
            RequirePercent(Fatigue, nameof(Fatigue));
            RequirePercent(Hydration, nameof(Hydration));
            if (Calories < 0f || float.IsNaN(Calories) || float.IsInfinity(Calories))
                throw new InvalidOperationException("Calories must be finite and non-negative.");
            if (SleepDebt < 0f || float.IsNaN(SleepDebt) || float.IsInfinity(SleepDebt))
                throw new InvalidOperationException("SleepDebt must be finite and non-negative.");
        }

        private static void RequireUnit(float value, string name)
        {
            if (float.IsNaN(value) || float.IsInfinity(value) || value < 0f || value > 1f)
                throw new InvalidOperationException(name + " must be between 0 and 1.");
        }

        private static void RequirePercent(float value, string name)
        {
            if (float.IsNaN(value) || float.IsInfinity(value) || value < 0f || value > 100f)
                throw new InvalidOperationException(name + " must be between 0 and 100.");
        }
    }

    [Serializable]
    public sealed class PlayerStanding
    {
        public float Reputation { get; set; }
        public float Fear { get; set; }

        public void Validate()
        {
            ValidateGauge(Reputation, nameof(Reputation));
            ValidateGauge(Fear, nameof(Fear));
        }

        private static void ValidateGauge(float value, string name)
        {
            if (float.IsNaN(value) || float.IsInfinity(value) || value < 0f || value > 100f)
                throw new InvalidOperationException(name + " must be between 0 and 100.");
        }

        public void Apply(float reputationDelta, float fearDelta)
        {
            Validate();
            if (float.IsNaN(reputationDelta) || float.IsInfinity(reputationDelta) ||
                float.IsNaN(fearDelta) || float.IsInfinity(fearDelta))
                throw new ArgumentOutOfRangeException(nameof(reputationDelta), "Gauge deltas must be finite.");

            Reputation = Clamp(Reputation + reputationDelta);
            Fear = Clamp(Fear + fearDelta);
        }

        private static float Clamp(float value) => Math.Max(0f, Math.Min(100f, value));
    }

    [Serializable]
    public sealed class FinanceState
    {
        public long PocketCash { get; set; }
        public long BankBalance { get; set; }
        public long Debt { get; set; }
        public string HouseholdId { get; set; } = string.Empty;

        public void Validate()
        {
            if (PocketCash < 0 || BankBalance < 0 || Debt < 0)
                throw new InvalidOperationException("Cash, bank balance, and debt cannot be negative.");
        }
    }

    [Serializable]
    public sealed class WorldLocation
    {
        public string NeighborhoodId { get; set; } = string.Empty;
        public string BuildingId { get; set; } = string.Empty;
        public float X { get; set; }
        public float Y { get; set; }
        public float Z { get; set; }
        public float YawDegrees { get; set; }
    }

    [Serializable]
    public sealed class CharacterWorldState
    {
        public int SchemaVersion { get; set; } = 1;
        public string CharacterId { get; set; } = string.Empty;
        public string DisplayName { get; set; } = string.Empty;
        public string CareerId { get; set; } = string.Empty;
        public BodyState Body { get; set; } = new BodyState();
        public PlayerStanding Standing { get; set; } = new PlayerStanding();
        public FinanceState Finances { get; set; } = new FinanceState();
        public WorldLocation Location { get; set; } = new WorldLocation();
        public long StateRevision { get; set; }

        public void Validate()
        {
            if (SchemaVersion != 1)
                throw new InvalidOperationException("Unsupported CharacterWorldState schema version.");
            if (string.IsNullOrWhiteSpace(CharacterId))
                throw new InvalidOperationException("CharacterId is required.");
            if (Body == null || Standing == null || Finances == null || Location == null)
                throw new InvalidOperationException("Character state sections cannot be null.");
            if (StateRevision < 0)
                throw new InvalidOperationException("StateRevision cannot be negative.");

            Body.Validate();
            Standing.Validate();
            Finances.Validate();
        }
    }
}
