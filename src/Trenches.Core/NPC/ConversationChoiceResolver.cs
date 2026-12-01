namespace Trenches.Core.NPC
{
    public enum ConversationInput
    {
        DPadLeft,
        DPadRight,
        DPadUp,
        DPadDown
    }

    public enum ConversationIntent
    {
        RespectfulHelpful,
        AggressiveForceful,
        ContextualAction,
        Exit,
        NoAction
    }

    public sealed class ConversationContext
    {
        public bool HasContextualAction { get; set; }
        public string ContextualActionId { get; set; } = string.Empty;
    }

    // These are proposed effects only. The consequence gate must accept them before state changes.
    public sealed class ConversationOutcomeCandidate
    {
        public ConversationIntent Intent { get; set; }
        public float ReputationDelta { get; set; }
        public float FearDelta { get; set; }
        public string ContextualActionId { get; set; } = string.Empty;
        public bool EndsConversation { get; set; }
    }

    public static class ConversationChoiceResolver
    {
        public static ConversationOutcomeCandidate Resolve(
            ConversationInput input,
            ConversationContext context)
        {
            context = context ?? new ConversationContext();

            switch (input)
            {
                case ConversationInput.DPadLeft:
                    return new ConversationOutcomeCandidate
                    {
                        Intent = ConversationIntent.RespectfulHelpful,
                        ReputationDelta = 2f
                    };

                case ConversationInput.DPadRight:
                    return new ConversationOutcomeCandidate
                    {
                        Intent = ConversationIntent.AggressiveForceful,
                        FearDelta = 2f
                    };

                case ConversationInput.DPadUp:
                    return context.HasContextualAction
                        ? new ConversationOutcomeCandidate
                        {
                            Intent = ConversationIntent.ContextualAction,
                            ContextualActionId = context.ContextualActionId
                        }
                        : new ConversationOutcomeCandidate { Intent = ConversationIntent.NoAction };

                case ConversationInput.DPadDown:
                    return new ConversationOutcomeCandidate
                    {
                        Intent = ConversationIntent.Exit,
                        EndsConversation = true
                    };

                default:
                    return new ConversationOutcomeCandidate { Intent = ConversationIntent.NoAction };
            }
        }
    }
}
