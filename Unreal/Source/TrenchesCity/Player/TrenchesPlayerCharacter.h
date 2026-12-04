#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "TrenchesPlayerCharacter.generated.h"

class UCameraComponent;

UCLASS()
class TRENCHESCITY_API ATrenchesPlayerCharacter : public ACharacter
{
    GENERATED_BODY()

public:
    ATrenchesPlayerCharacter();

protected:
    virtual void BeginPlay() override;
    virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;

private:
    UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category="Camera", meta=(AllowPrivateAccess="true"))
    TObjectPtr<UCameraComponent> FirstPersonCamera;

    void MoveForward(float Value);
    void MoveRight(float Value);
    void Interact();
};
