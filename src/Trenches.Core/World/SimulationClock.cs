using System;

namespace Trenches.Core.World
{
    // Logical time is advanced explicitly by the simulation host.
    // It is intentionally independent of DateTime.UtcNow and Unity Time.deltaTime.
    public sealed class SimulationClock
    {
        public long Tick { get; private set; }

        public SimulationClock(long initialTick = 0)
        {
            if (initialTick < 0)
                throw new ArgumentOutOfRangeException(nameof(initialTick));
            Tick = initialTick;
        }

        public long Advance(int tickCount)
        {
            if (tickCount < 0)
                throw new ArgumentOutOfRangeException(nameof(tickCount));
            Tick = checked(Tick + tickCount);
            return Tick;
        }
    }
}
