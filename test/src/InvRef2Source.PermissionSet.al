namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Tracking;
using Microsoft.Inventory.Transfer;
using Microsoft.Purchases.Document;
using Microsoft.Sales.Document;

/// <summary>Test caller rights for #351: no source line write.</summary>
permissionset 97926 "Inv Ref2 Source"
{
    Assignable = true;
    Caption = 'Inventory no source line write', MaxLength = 30;
    Permissions =
        tabledata "Reservation Entry" = RIMD,
        tabledata "Sales Line" = R,
        tabledata "Purchase Line" = R,
        tabledata "Transfer Line" = R,
        tabledata "Assembly Header" = R,
        tabledata "Assembly Line" = R,
        tabledata "Item Journal Line" = R;
}
