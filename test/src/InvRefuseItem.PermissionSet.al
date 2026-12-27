namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;

/// <summary>Test caller for #343 who reads Item and no other table of the read types.</summary>
permissionset 97918 "Inv Refuse Item"
{
    Assignable = true;
    Caption = 'Inventory refusal item read', MaxLength = 30;
    Permissions =
        tabledata "Item" = R;
}
