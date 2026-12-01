using System;

namespace Trenches.Core.NPC
{
    public enum NpcBehavior
    {
        ContinueRoutine,
        Greet,
        OfferHelp,
        Assist,
        Disengage,
        Retreat,
        SeekHelp,
        WarnOthers,
        Challenge
    }

    public sealed class NpcRelationship
    {
        public float Trust { get; set; }
        public float Grudge { get; set; }
        public float Loyalty { get; set; }
        public float Suspicion { get; set; }

        public void Validate()
        {
            ValidateGauge(Trust, nameof(Trust));
            ValidateGauge(Grudge, nameof(Grudge));
            ValidateGauge(Loyalty, nameof(Loyalty));
            ValidateGauge(Suspicion, nameof(Suspicion));
        }

        private static void ValidateGauge(float value, string name)
        {
            if (float.IsNaN(value) || float.IsInfinity(value) || value < 0f || value > 100f)
                throw new InvalidOperationException(name + " must be between 0 and 100.");
        }
    }

    public sealed class NpcPerception
    {
        public bool SeesPlayer { get; set; }
        public bool SeesWeapon { get; set; }
        public bool SeesUniform { get; set; }
        public bool HearsDistressCall { get; set; }
        public bool HearsSirens { get; set; }
        public bool IsNight { get; set; }
    }

    public sealed class NpcCognitionContext
    {
        public NpcPerception Perception { get; set; } = new NpcPerception();
        public NpcRelationship Relationship { get; set; } = new NpcRelationship();
        public bool IsOnDuty { get; set; }
        public bool IsAuthorizedResponder { get; set; }
        public bool KnowsPlayer { get; set; }
    }

    public static class AvaLiteCognition
    {
        // Pure deterministic ABC decision function. No Unity objects, I/O, or random calls.
        public static NpcBehavior Evaluate(NpcCognitionContext context)
        {
            if (context == null)
                throw new ArgumentNullException(nameof(context));
            if (context.Perception == null || context.Relationship == null)
                throw new ArgumentException("Perception and Relationship are required.", nameof(context));

            context.Relationship.Validate();

            NpcPerception p = context.Perception;
            NpcRelationship r = context.Relationship;

            // A responder can react to a distress call without seeing the player.
            if (p.HearsDistressCall && context.IsAuthorizedResponder)
                return NpcBehavior.Assist;

            if (!p.SeesPlayer)
                return NpcBehavior.ContinueRoutine;

            if (p.SeesWeapon)
                return context.IsOnDuty || r.Suspicion >= 65f
                    ? NpcBehavior.SeekHelp
                    : NpcBehavior.Retreat;

            if (p.SeesUniform && context.KnowsPlayer && r.Trust >= 40f)
                return NpcBehavior.Greet;

            if (r.Grudge >= 70f && r.Loyalty < 30f)
                return NpcBehavior.Challenge;

            if (r.Loyalty >= 70f && r.Trust >= 50f)
                return NpcBehavior.OfferHelp;

            if (p.HearsSirens && p.IsNight && r.Suspicion >= 50f)
                return NpcBehavior.WarnOthers;

            if (r.Trust < 15f || r.Suspicion >= 80f)
                return NpcBehavior.Disengage;

            return NpcBehavior.ContinueRoutine;
        }
    }
}
