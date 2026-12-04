#include "TrenchesInteractable.h"
#include "Components/StaticMeshComponent.h"
#include "UObject/ConstructorHelpers.h"
#include "Engine/Engine.h"

ATrenchesInteractable::ATrenchesInteractable()
{
    PrimaryActorTick.bCanEverTick = false;
    Mesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Mesh"));
    RootComponent = Mesh;
    static ConstructorHelpers::FObjectFinder<UStaticMesh> CubeMesh(TEXT("/Engine/BasicShapes/Cube.Cube"));
    if (CubeMesh.Succeeded())
    {
        Mesh->SetStaticMesh(CubeMesh.Object);
    }
    Mesh->SetCollisionProfileName(TEXT("BlockAll"));
    DisplayName = FText::FromString(TEXT("Neighborhood landmark"));
}

void ATrenchesInteractable::Interact_Implementation(AActor* InteractingActor)
{
    const FString Message = FString::Printf(TEXT("You interacted with: %s"), *DisplayName.ToString());
    if (GEngine)
    {
        GEngine->AddOnScreenDebugMessage(-1, 3.0f, FColor::Yellow, Message);
    }
    UE_LOG(LogTemp, Log, TEXT("%s"), *Message);
}
