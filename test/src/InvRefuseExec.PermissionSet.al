namespace Origo.Bifrost.Inventory.Test;

using Origo.Bifrost.Inventory;

/// <summary>Execute rights for #343 that the lowered Bifrost role does not have. It grants no table data, so a refusal comes from the missing table right.</summary>
permissionset 97917 "Inv Refuse Exec"
{
    Assignable = true;
    Caption = 'Inventory refusal execute', MaxLength = 30;
    Permissions =
        codeunit "Item Attribute Create Impl ori" = X,
        codeunit "Item Attribute Update Impl ori" = X,
        codeunit "Item AttrDef Create Impl ori" = X,
        codeunit "Period Close Impl ori" = X,
        codeunit "Period Get Impl ori" = X,
        codeunit "Period Reopen Impl ori" = X,
        codeunit "Phys. Inv. Preview Impl ori" = X;
}
