using System;
using System.Collections.Generic;

namespace Trenches.Core.Domain
{
    public enum InventoryContainerKind
    {
        Person,
        VehicleTrunk,
        HomeStorage,
        BusinessStorage
    }

    [Serializable]
    public sealed class InventoryItem
    {
        public string ItemId { get; set; } = string.Empty;
        public string DefinitionId { get; set; } = string.Empty;
        public float WeightKg { get; set; }
        public int Quantity { get; set; } = 1;
        public float Condition { get; set; } = 100f;

        public void Validate()
        {
            if (string.IsNullOrWhiteSpace(ItemId) || string.IsNullOrWhiteSpace(DefinitionId))
                throw new InvalidOperationException("Inventory item IDs are required.");
            if (WeightKg < 0f || float.IsNaN(WeightKg) || float.IsInfinity(WeightKg))
                throw new InvalidOperationException("WeightKg must be finite and non-negative.");
            if (Quantity < 1)
                throw new InvalidOperationException("Quantity must be at least one.");
            if (Condition < 0f || Condition > 100f || float.IsNaN(Condition))
                throw new InvalidOperationException("Condition must be between 0 and 100.");
        }
    }

    [Serializable]
    public sealed class InventoryContainer
    {
        public string ContainerId { get; set; } = string.Empty;
        public InventoryContainerKind Kind { get; set; }
        public float CapacityKg { get; set; }
        public List<InventoryItem> Items { get; set; } = new List<InventoryItem>();

        public float CurrentWeightKg
        {
            get
            {
                float total = 0f;
                foreach (InventoryItem item in Items)
                    total += item.WeightKg * item.Quantity;
                return total;
            }
        }

        public void Validate()
        {
            if (string.IsNullOrWhiteSpace(ContainerId))
                throw new InvalidOperationException("ContainerId is required.");
            if (CapacityKg < 0f || float.IsNaN(CapacityKg) || float.IsInfinity(CapacityKg))
                throw new InvalidOperationException("CapacityKg must be finite and non-negative.");
            if (Items == null)
                throw new InvalidOperationException("Items cannot be null.");

            var ids = new HashSet<string>(StringComparer.Ordinal);
            foreach (InventoryItem item in Items)
            {
                if (item == null)
                    throw new InvalidOperationException("Inventory cannot contain null items.");
                item.Validate();
                if (!ids.Add(item.ItemId))
                    throw new InvalidOperationException("Duplicate ItemId in container: " + item.ItemId);
            }

            if (CurrentWeightKg > CapacityKg)
                throw new InvalidOperationException("Inventory exceeds container capacity.");
        }
    }

    [Serializable]
    public sealed class VehicleState
    {
        public string VehicleId { get; set; } = string.Empty;
        public string OwnerCharacterId { get; set; } = string.Empty;
        public string ModelId { get; set; } = string.Empty;
        public float FuelPercent { get; set; } = 100f;
        public float EngineCondition { get; set; } = 100f;
        public float BodyCondition { get; set; } = 100f;
        public string TrunkContainerId { get; set; } = string.Empty;
        public bool IsImpounded { get; set; }

        public void Validate()
        {
            if (string.IsNullOrWhiteSpace(VehicleId) || string.IsNullOrWhiteSpace(ModelId))
                throw new InvalidOperationException("VehicleId and ModelId are required.");
            ValidatePercent(FuelPercent, nameof(FuelPercent));
            ValidatePercent(EngineCondition, nameof(EngineCondition));
            ValidatePercent(BodyCondition, nameof(BodyCondition));
        }

        private static void ValidatePercent(float value, string name)
        {
            if (float.IsNaN(value) || float.IsInfinity(value) || value < 0f || value > 100f)
                throw new InvalidOperationException(name + " must be between 0 and 100.");
        }
    }
}
