#include "TrenchesCityGameMode.h"
#include "../Player/TrenchesPlayerCharacter.h"
#include "TrenchesInteractable.h"
#include "Engine/StaticMeshActor.h"
#include "Engine/StaticMesh.h"
#include "Components/StaticMeshComponent.h"
#include "GameFramework/PlayerController.h"
#include "Engine/World.h"
#include "UObject/UObjectGlobals.h"

ATrenchesCityGameMode::ATrenchesCityGameMode()
{
    PlayerCharacterClass = ATrenchesPlayerCharacter::StaticClass();
    DefaultPawnClass = nullptr;
}

void ATrenchesCityGameMode::BeginPlay()
{
    Super::BeginPlay();
    BuildLittleVillageBlockout();
}

void ATrenchesCityGameMode::PostLogin(APlayerController* NewPlayer)
{
    Super::PostLogin(NewPlayer);
    if (!NewPlayer || !PlayerCharacterClass || !GetWorld()) return;

    const FVector StartLocation(0.0f, -250.0f, 100.0f);
    ATrenchesPlayerCharacter* Player = GetWorld()->SpawnActor<ATrenchesPlayerCharacter>(
        PlayerCharacterClass, StartLocation, FRotator::ZeroRotator);
    if (Player)
    {
        NewPlayer->Possess(Player);
    }
}

void ATrenchesCityGameMode::SpawnBlock(const FVector& Location, const FVector& Scale)
{
    if (!GetWorld()) return;
    UStaticMesh* Cube = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
    if (!Cube) return;

    AStaticMeshActor* Block = GetWorld()->SpawnActor<AStaticMeshActor>(Location, FRotator::ZeroRotator);
    if (!Block) return;

    UStaticMeshComponent* Mesh = Block->GetStaticMeshComponent();
    Mesh->SetMobility(EComponentMobility::Movable);
    Mesh->SetStaticMesh(Cube);
    Block->SetActorScale3D(Scale);
}

void ATrenchesCityGameMode::SpawnLandmark(const FVector& Location, const FText& Name)
{
    if (!GetWorld()) return;
    ATrenchesInteractable* Landmark = GetWorld()->SpawnActor<ATrenchesInteractable>(
        Location, FRotator::ZeroRotator);
    if (Landmark)
    {
        Landmark->DisplayName = Name;
        Landmark->SetActorScale3D(FVector(0.65f, 0.65f, 2.0f));
    }
}

void ATrenchesCityGameMode::BuildLittleVillageBlockout()
{
    // Runtime greybox: dimensions are in centimetres. This is a playable test block,
    // not a surveyed or art-final reconstruction of Chicago.
    SpawnBlock(FVector(0.0f, 0.0f, -12.0f), FVector(150.0f, 100.0f, 0.2f)); // ground
    SpawnBlock(FVector(0.0f, 0.0f, 2.0f), FVector(150.0f, 5.5f, 0.12f));   // 26th Street
    SpawnBlock(FVector(0.0f, -690.0f, 12.0f), FVector(150.0f, 1.8f, 0.12f));
    SpawnBlock(FVector(0.0f, 690.0f, 12.0f), FVector(150.0f, 1.8f, 0.12f));

    const float BuildingXs[] = {-6000.0f, -3000.0f, 0.0f, 3000.0f, 6000.0f};
    for (int32 Index = 0; Index < UE_ARRAY_COUNT(BuildingXs); ++Index)
    {
        const float X = BuildingXs[Index];
        SpawnBlock(FVector(X, -1900.0f, 420.0f), FVector(12.0f, 9.0f, 8.0f));
        SpawnBlock(FVector(X + 900.0f, 1900.0f, 330.0f), FVector(9.0f, 8.0f, 6.0f));
    }

    SpawnLandmark(FVector(650.0f, -250.0f, 100.0f), FText::FromString(TEXT("26th Street Payphone")));
    SpawnLandmark(FVector(1600.0f, -250.0f, 100.0f), FText::FromString(TEXT("Neighborhood Taqueria")));
    SpawnLandmark(FVector(-900.0f, 850.0f, 100.0f), FText::FromString(TEXT("Corner Store")));
    SpawnLandmark(FVector(-2300.0f, -850.0f, 100.0f), FText::FromString(TEXT("Community Center")));
}
