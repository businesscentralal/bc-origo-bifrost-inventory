namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Setup;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;

/// <summary>Test caller for #338: reads ledger and application entries, not table Item.</summary>
permissionset 97921 "Inv Appl No Item"
{
    Assignable = true;
    Caption = 'Item application without Item', MaxLength = 30;
    Permissions =
        tabledata "Item Ledger Entry" = R,
        tabledata "Item Application Entry" = R,
        tabledata "Inventory Setup" = R,
        tabledata "Inventory Setup ori" = R,
        table "Inventory Setup ori" = X,
        table "Inv. Posting ori" = X,
        tabledata "Message Argument ori" = RIMD;
}
