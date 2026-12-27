namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;

/// <summary>Test caller for #343 who reads variants, locations and item ledger entries, but not Item.</summary>
permissionset 97919 "Inv Refuse No Item"
{
    Assignable = true;
    Caption = 'Inventory refusal no item read', MaxLength = 30;
    Permissions =
        tabledata "Item Ledger Entry" = R,
        tabledata "Item Variant" = R,
        tabledata "Location" = R;
}
