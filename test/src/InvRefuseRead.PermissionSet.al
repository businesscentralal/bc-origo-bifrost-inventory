namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Catalog;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Setup;

/// <summary>Test caller for #343 who reads the tables that the write types check, but cannot change them.</summary>
permissionset 97914 "Inv Refuse Read"
{
    Assignable = true;
    Caption = 'Inventory refusal read only', MaxLength = 30;
    Permissions =
        tabledata "Assembly Header" = R,
        tabledata "Inventory Period" = R,
        tabledata "Item" = R,
        tabledata "Item Journal Line" = R,
        tabledata "Item Ledger Entry" = R,
        tabledata "Item Reference" = R,
        tabledata "Item Unit of Measure" = R,
        tabledata "Item Variant" = R;
}
