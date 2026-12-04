#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "TrenchesInteractable.generated.h"

class UStaticMeshComponent;

UCLASS()
class TRENCHESCITY_API ATrenchesInteractable : public AActor
{
    GENERATED_BODY()

public:
    ATrenchesInteractable();

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category="Interaction")
    FText DisplayName;

    UFUNCTION(BlueprintNativeEvent, Category="Interaction")
    void Interact(AActor* InteractingActor);
    virtual void Interact_Implementation(AActor* InteractingActor);

private:
    UPROPERTY(VisibleAnywhere, Category="Components")
    TObjectPtr<UStaticMeshComponent> Mesh;
};
