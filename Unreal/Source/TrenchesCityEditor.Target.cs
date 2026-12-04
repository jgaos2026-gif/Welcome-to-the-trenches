using UnrealBuildTool;
using System.Collections.Generic;

public class TrenchesCityEditorTarget : TargetRules
{
    public TrenchesCityEditorTarget(TargetInfo Target) : base(Target)
    {
        Type = TargetType.Editor;
        DefaultBuildSettings = BuildSettingsVersion.V5;
        ExtraModuleNames.Add("TrenchesCity");
    }
}
