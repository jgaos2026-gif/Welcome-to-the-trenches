namespace Trenches.Core.World
{
    public enum MemoryTier
    {
        Hot,
        Warm,
        Cold,
        Vault
    }

    public enum MemoryRetentionClass
    {
        Ephemeral,
        Session,
        Durable,
        Protected
    }

    public sealed class MemoryRecord
    {
        public string RecordId { get; set; } = string.Empty;
        public string OwnerId { get; set; } = string.Empty;
        public long LogicalTick { get; set; }
        public MemoryTier Tier { get; set; }
        public MemoryRetentionClass Retention { get; set; }
        public string ContentHash { get; set; } = string.Empty;
        public string ContentReference { get; set; } = string.Empty;
    }

    // Contract only: durable implementation must be supplied by a platform adapter.
    public interface IMemoryRepository
    {
        bool TryRead(string recordId, out MemoryRecord? record);
        void WriteDurable(MemoryRecord record);
        bool TryEvictCacheCopy(string recordId);
    }
}
