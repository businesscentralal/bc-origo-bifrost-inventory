namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Catalog;
using Microsoft.Inventory.Setup;

/// <summary>Test caller for #343 with every right that Inventory.NonstockItem.Create checks, except write on Nonstock Item.</summary>
permissionset 97916 "Inv Refuse Nonstock"
{
    Assignable = true;
    Caption = 'Inventory refusal catalog item', MaxLength = 30;
    Permissions =
        tabledata "Item" = RIMD,
        tabledata "Item Unit of Measure" = RIMD,
        tabledata "Item Templ." = R,
        tabledata "Nonstock Item" = R,
        tabledata "Nonstock Item Setup" = R;
}
