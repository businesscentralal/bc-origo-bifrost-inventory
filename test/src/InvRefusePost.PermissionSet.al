namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Assembly.History;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Origo.Bifrost.Inventory;

/// <summary>Test caller for #343 with every document and journal right of the posting types, and only read on the inventory posting token.</summary>
permissionset 97915 "Inv Refuse Post"
{
    Assignable = true;
    Caption = 'Inventory refusal no posting', MaxLength = 30;
    Permissions =
        tabledata "Assembly Header" = RIMD,
        tabledata "Posted Assembly Header" = RIMD,
        tabledata "Item" = RIMD,
        tabledata "Item Journal Line" = RIMD,
        tabledata "Inv. Posting ori" = R;
}
