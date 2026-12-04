#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "TrenchesCityGameMode.generated.h"

class APlayerController;
class ATrenchesPlayerCharacter;

UCLASS()
class TRENCHESCITY_API ATrenchesCityGameMode : public AGameModeBase
{
    GENERATED_BODY()

public:
    ATrenchesCityGameMode();

    virtual void BeginPlay() override;
    virtual void PostLogin(APlayerController* NewPlayer) override;

private:
    UPROPERTY()
    TSubclassOf<ATrenchesPlayerCharacter> PlayerCharacterClass;

    void BuildLittleVillageBlockout();
    void SpawnBlock(const FVector& Location, const FVector& Scale);
    void SpawnLandmark(const FVector& Location, const FText& Name);
};
