namespace Origo.Bifrost.Inventory.Test;

using Origo.Bifrost.Inventory;

/// <summary>Test caller rights for #351: refusal 2 execute.</summary>
permissionset 97940 "Inv Ref2 Exec"
{
    Assignable = true;
    Caption = 'Inventory refusal 2 execute', MaxLength = 30;
    Permissions =
        codeunit "Reservation Get Impl ori" = X,
        codeunit "Tracking Assign Impl ori" = X,
        codeunit "Tracking Delete Impl ori" = X,
        codeunit "Plan Wksh Calc Impl ori" = X,
        codeunit "Plan Wksh Carry Impl ori" = X,
        codeunit "Req. Worksheet Engine ori" = X;
}
