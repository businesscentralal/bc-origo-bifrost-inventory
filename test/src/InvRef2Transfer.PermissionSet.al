namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Transfer;

/// <summary>Test caller rights for #351: read transfer header.</summary>
permissionset 97945 "Inv Ref2 Transfer"
{
    Assignable = true;
    Caption = 'Inventory read transfer header', MaxLength = 30;
    Permissions =
        tabledata "Transfer Header" = R;
}
